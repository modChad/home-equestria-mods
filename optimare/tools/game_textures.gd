extends SceneTree
## Optimare: compressed copies of the game's uncompressed material textures (modChad).
## Reads the game's own HomeEquestria.pck (mounted over this project) so the copies match the game
## players have. game_pck_index.py lists its scenes and the texture names its scripts mention.
## Walks every scene/resource under the game's folders (not mods/), collects textures used in
## material slots that are stored uncompressed (RGB8 / RGBA8), and (unless --dry) writes S3TC
## copies with mipmaps to mods/optimare/game_tex/ plus manifest.json for main.gd.
## Skipped: masks (name has "mask"), textures named in any game .gd (scripts may read their pixels),
## runtime-made textures, anything under 256x256, and anything that fails to compress.
## Runs in chunks (a 2-CPU VM can't do it in one go):
##   python3 mods/optimare/tools/game_pck_index.py <game>/HomeEquestria.pck .
##   ... --script res://mods/optimare/tools/game_textures.gd -- <game>/HomeEquestria.pck scan <start> <count>
##   ... -- <pck> compress 0 99999      (repeat until it stops saying COMPRESS_STOPPED_AT)
##   ... -- <pck> manifest
const ROOTS := ["res://world/", "res://player/", "res://assets/"]
const EXTS := ["scn", "tscn", "res", "tres", "glb", "gltf"]
const OUT := "res://mods/optimare/game_tex/"
const WORK := "res://build/optimare/gtex/"
const MIN_AREA := 256 * 256
const STD_NORMAL := ["normal_texture", "detail_normal"]

var dry := false
var gd_names := {}        # png file names that game scripts mention
var found := {}           # texture resource_path -> {tex, roles: {}, owner}
var seen_objs := {}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	dry = a.has("--dry")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WORK))
	if not ProjectSettings.load_resource_pack(a[0], true): printerr("TEX_FAILED cannot mount ", a[0]); quit(1); return
	a = a.slice(1)
	match a[0]:
		"scan": _scan(int(a[1]), int(a[2]))
		"compress": _compress(int(a[1]), int(a[2]))
		"manifest": _manifest()
	quit()


func _scan(start: int, count: int) -> void:
	_index_scripts("res://")
	for n: String in JSON.parse_string(FileAccess.get_file_as_string(WORK + "script_names.json")): gd_names[n] = true
	var files: Array = Array(FileAccess.get_file_as_string(WORK + "files.txt").split("\n", false))
	var stop := mini(start + count, files.size())
	print("SCAN ", start, "..", stop, " of ", files.size())
	for i in range(start, stop):
		var res := ResourceLoader.load(files[i], "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
		if res == null: continue
		seen_objs.clear()
		_walk(res, "", files[i])
	var out := {}
	for path: String in found:
		out[path] = {"owner": found[path].owner, "roles": found[path].roles.keys()}
	var f := FileAccess.open(WORK + "scan_%05d.json" % start, FileAccess.WRITE)
	f.store_string(JSON.stringify(out)); f.close()
	print("SCAN_DONE ", stop, " ", files.size(), " found ", out.size())


func _merged_scan() -> Dictionary:
	var all := {}
	for n in DirAccess.get_files_at(WORK):
		if not n.begins_with("scan_"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORK + n))
		for path: String in d:
			if not all.has(path): all[path] = {"owner": d[path].owner, "roles": {}}
			for r: String in d[path].roles: all[path].roles[r] = true
	return all


func _load_tex(path: String, owner: String) -> Texture2D:
	if not path.contains("::"): return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
	var file := path.get_slice("::", 0)
	if not _owner_tex.has(file):
		var res := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REUSE)
		if res == null: res = ResourceLoader.load(owner, "", ResourceLoader.CACHE_MODE_REUSE)
		var all := {}
		_find_tex(res, "", {}, all)
		_owner_tex[file] = all
	return _owner_tex[file].get(path)


var _owner_tex := {}   # owner file -> {texture path: texture}

func _find_tex(v: Variant, path: String, seen: Dictionary, all: Dictionary) -> void:
	if v is Array:
		for x in v: _find_tex(x, path, seen, all)
		return
	if v is Dictionary:
		for k in v: _find_tex(v[k], path, seen, all)
		return
	if not (v is Resource): return
	var id: int = (v as Object).get_instance_id()
	if seen.has(id): return
	seen[id] = true
	if v is Texture2D:
		all[(v as Resource).resource_path] = v
		return
	for p in (v as Object).get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE) or not (p.type in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]): continue
		_find_tex((v as Object).get(p.name), path, seen, all)


func _index_scripts(dir: String) -> void:
	if dir.begins_with("res://mods/") or dir.begins_with("res://.godot/") or dir.begins_with("res://build/"): return
	for sub in DirAccess.get_directories_at(dir): _index_scripts(dir + sub + "/")
	for n in DirAccess.get_files_at(dir):
		if not n.ends_with(".gd"): continue
		var text := FileAccess.get_file_as_string(dir + n)
		for m in RegEx.create_from_string("[\\w\\-]+\\.(png|jpg|jpeg|webp|tga|res)").search_all(text):
			gd_names[m.get_string().to_lower()] = true

func _collect(dir: String, files: Array) -> void:
	for sub in DirAccess.get_directories_at(dir): _collect(dir + sub + "/", files)
	for n in DirAccess.get_files_at(dir):
		if n.get_extension().to_lower() in EXTS: files.append(dir + n)

func _walk(v: Variant, slot: String, owner: String) -> void:
	if v is Array:
		for x in v: _walk(x, slot, owner)
		return
	if v is Dictionary:
		for k in v: _walk(v[k], str(k) if v[k] is Object else slot, owner)
		return
	if not (v is Resource): return
	var id: int = (v as Object).get_instance_id()
	if seen_objs.has(id): return
	seen_objs[id] = true
	if v is Texture2D:
		if v is ImageTexture or v is CompressedTexture2D or v is PortableCompressedTexture2D:
			_texture(v, slot, owner)
		return
	if v is Material: slot = ""
	for p in (v as Object).get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE): continue
		var t: int = p.type
		if t != TYPE_OBJECT and t != TYPE_ARRAY and t != TYPE_DICTIONARY: continue
		var val: Variant = (v as Object).get(p.name)
		if val == null: continue
		var s: String = slot
		if v is Material: s = ("std:" if v is BaseMaterial3D else "sh:") + String(p.name).trim_prefix("shader_parameter/")
		_walk(val, s, owner)

func _texture(tex: Texture2D, slot: String, owner: String) -> void:
	if slot.is_empty() or not (slot.begins_with("std:") or slot.begins_with("sh:")): return   # only material slots
	var path := tex.resource_path
	if path.is_empty() or path.begins_with("res://mods/") or path.begins_with("res://addons/"): return
	if path.get_file().to_lower().contains("mask") or slot.to_lower().contains("mask"): return
	var base := path.get_slice("::", 0).get_file().to_lower()
	if not path.contains("::") and gd_names.has(base): return
	if tex.get_width() * tex.get_height() < MIN_AREA: return
	if not found.has(path): found[path] = {"roles": {}, "owner": owner}
	found[path].roles[slot] = true

func _compress(start: int, count: int) -> void:
	found = _merged_scan()
	var manifest := []
	var raw := 0.0; var packed := 0.0; var skipped := 0
	if not dry: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var keys := found.keys(); keys.sort()
	var stop := mini(start + count, keys.size())
	print("COMPRESS ", start, "..", stop, " of ", keys.size())
	var t0 := Time.get_ticks_msec()
	var idx := start - 1
	for path: String in keys.slice(start, stop):
		idx += 1
		if Time.get_ticks_msec() - t0 > 140000: print("COMPRESS_STOPPED_AT ", idx); break
		var ej := WORK + "e_%08x.json" % path.hash()
		if FileAccess.file_exists(ej) or FileAccess.file_exists(WORK + "x_%08x" % path.hash()): continue
		var e: Dictionary = found[path]
		var tex := _load_tex(path, e.owner)
		var img: Image = tex.get_image() if tex != null else null
		if img == null: skipped += 1; print("  SKIP load ", path); continue
		var fmt := img.get_format()
		if fmt != Image.FORMAT_RGB8 and fmt != Image.FORMAT_RGBA8:
			FileAccess.open(WORK + "x_%08x" % path.hash(), FileAccess.WRITE).store_string(str(fmt)); continue
		var normal := false; var other := false
		for r: String in e.roles:
			var name := r.get_slice(":", 1)
			if r.begins_with("std:") and name in STD_NORMAL: normal = true
			else: other = true
		var source := Image.COMPRESS_SOURCE_NORMAL if normal and not other else (Image.COMPRESS_SOURCE_SRGB if _srgb(e.roles) else Image.COMPRESS_SOURCE_GENERIC)
		var w := img.get_width(); var h := img.get_height()
		var before := float(img.get_data().size()) * (1.0 if img.has_mipmaps() else 4.0 / 3.0)
		if not img.has_mipmaps(): img.generate_mipmaps()
		if img.compress(Image.COMPRESS_S3TC, source) != OK: skipped += 1; print("  SKIP compress ", path); continue
		var after := float(img.get_data().size())
		raw += before; packed += after
		var entry := {"path": path, "w": w, "h": h, "fmt_out": img.get_format(), "res": OUT + "%08x.res" % path.hash()}
		if path.contains("::"):
			entry.kind = "sub"
			var owner := path.get_slice("::", 0)
			entry.owner = owner
			entry.src = _real_file(owner)
			entry.len = FileAccess.open(entry.src, FileAccess.READ).get_length() if FileAccess.file_exists(entry.src) else -1
		elif path.get_extension() == "res":
			entry.kind = "file"; entry.src = _real_file(path)
			entry.len = FileAccess.open(entry.src, FileAccess.READ).get_length()
		else:
			entry.kind = "file"
			entry.src = _ctex_of(path)
			if entry.src.is_empty(): skipped += 1; continue
			entry.len = FileAccess.open(entry.src, FileAccess.READ).get_length()
		if not dry:
			if ResourceSaver.save(ImageTexture.create_from_image(img), entry.res, ResourceSaver.FLAG_COMPRESS) != OK:
				skipped += 1; continue
		manifest.append(entry)
		entry.raw = before; entry.packed = after
		FileAccess.open(ej, FileAccess.WRITE).store_string(JSON.stringify(entry))
		print("  %6.1f -> %5.1f MB  %dx%d  %s  %s" % [before / 1048576.0, after / 1048576.0, w, h, ["DXT1","DXT5","BC5"][[Image.FORMAT_DXT1, Image.FORMAT_DXT5, Image.FORMAT_RGTC_RG].find(img.get_format())] if img.get_format() in [Image.FORMAT_DXT1, Image.FORMAT_DXT5, Image.FORMAT_RGTC_RG] else str(img.get_format()), path])
	var f := FileAccess.open(WORK + "part_%05d.json" % start, FileAccess.WRITE)
	f.store_string(JSON.stringify({"entries": manifest, "raw": raw, "packed": packed, "skipped": skipped})); f.close()
	print("COMPRESS_DONE ", stop, " ", keys.size())
	print("GAME_TEX %d textures, video memory %.0f MB -> %.0f MB (saves %.0f MB), skipped %d, script-named excluded list %d%s" % [manifest.size(), raw / 1048576.0, packed / 1048576.0, (raw - packed) / 1048576.0, skipped, gd_names.size(), " (dry run)" if dry else ""])

static func _srgb(roles: Dictionary) -> bool:
	for r: String in roles:
		var n := r.to_lower()
		if n.contains("albedo") or n.contains("color") or n.contains("colour") or n.contains("diffuse") or n.contains("emission") or n.contains("base"): return true
	return false

static func _ctex_of(png: String) -> String:
	var imp := png + ".import"
	if not FileAccess.file_exists(imp): return ""
	for line in FileAccess.get_file_as_string(imp).split("\n"):
		if line.begins_with("path=\""): return line.trim_prefix("path=\"").trim_suffix("\"")
	return ""


func _manifest() -> void:
	var all := []; var raw := 0.0; var packed := 0.0
	var names := DirAccess.get_files_at(WORK); names.sort()
	for n in names:
		if not n.begins_with("e_"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORK + n))
		raw += d.raw; packed += d.packed
		d.erase("raw"); d.erase("packed")
		all.append(d)
	all.sort_custom(func(a, b) -> bool: return a.path < b.path)
	var f := FileAccess.open(OUT + "manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(all, "\t")); f.close()
	print("MANIFEST %d textures, video memory %.0f MB -> %.0f MB (saves %.0f MB)" % [all.size(), raw / 1048576.0, packed / 1048576.0, (raw - packed) / 1048576.0])


## The file the game really reads for a path: export remaps (.tscn/.tres -> converted .scn) and
## imported models (.glb -> .godot/imported/*.scn). main.gd resolves it the same way.
static func _real_file(path: String) -> String:
	for side in [".remap", ".import"]:
		if FileAccess.file_exists(path + side):
			for line in FileAccess.get_file_as_string(path + side).split("\n"):
				if line.begins_with("path=\"") or line.begins_with("path.s3tc=\""):
					return line.get_slice("\"", 1)
	return path
