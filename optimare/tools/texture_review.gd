extends SceneTree
## Optimare 1.5.0 review (modChad): side-by-side images of the game's original texture (left) and
## Optimare's compressed copy (right). Top: whole texture scaled to 512 px; bottom: a 512 px crop
## from the middle at full size. Writes build/optimare/review/*.png.
##   godot --headless --xr-mode off --path . --script res://mods/optimare/tools/texture_review.gd -- <game>/HomeEquestria.pck [count]
const OUT := "res://build/optimare/review/"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if not ProjectSettings.load_resource_pack(a[0], true): printerr("cannot mount ", a[0]); quit(1); return
	var count := int(a[1]) if a.size() > 1 else 30
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://mods/optimare/game_tex/manifest.json"))
	list.sort_custom(func(x, y) -> bool: return int(x.w) * int(x.h) > int(y.w) * int(y.h))
	var normals := list.filter(func(e) -> bool: return int(e.fmt_out) == Image.FORMAT_RGTC_RG).slice(0, 5)
	var pick := list.filter(func(e) -> bool: return int(e.fmt_out) != Image.FORMAT_RGTC_RG).slice(0, count - normals.size()) + normals
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var n := 0
	for e: Dictionary in pick:
		var orig := _original(e)
		var copy := (load(e.res) as Texture2D).get_image()
		if orig == null or copy == null: print("skip ", e.path); continue
		for img: Image in [orig, copy]:
			if img.is_compressed(): img.decompress()
			if img.has_mipmaps(): img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
		if int(e.fmt_out) == Image.FORMAT_RGTC_RG:
			_show_normal(orig); _show_normal(copy)
		var sheet := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
		for side in 2:
			var src: Image = [orig, copy][side]
			var small := src.duplicate() as Image
			var s := 512.0 / maxf(src.get_width(), src.get_height())
			small.resize(maxi(1, int(src.get_width() * s)), maxi(1, int(src.get_height() * s)), Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i(side * 512, 0))
			var c := Vector2i(maxi(0, src.get_width() / 2 - 256), maxi(0, src.get_height() / 2 - 256))
			sheet.blit_rect(src, Rect2i(c, Vector2i(mini(512, src.get_width()), mini(512, src.get_height()))), Vector2i(side * 512, 512))
		n += 1
		var name := "%02d_%s_%s.png" % [n, ["", "DXT1", "", "DXT5", "", "BC5"][[0, Image.FORMAT_DXT1, 0, Image.FORMAT_DXT5, 0, Image.FORMAT_RGTC_RG].find(int(e.fmt_out))], e.path.get_file().replace("::", "_").get_basename()]
		sheet.save_png(OUT + name)
		print("wrote ", name)
	print("Review images: ", ProjectSettings.globalize_path(OUT))
	quit()

func _original(e: Dictionary) -> Image:
	if e.kind == "file":
		var t := ResourceLoader.load(e.path, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		return t.get_image() if t != null else null
	var res := ResourceLoader.load(e.owner, "", ResourceLoader.CACHE_MODE_REUSE)
	var stack: Array = [res]; var seen := {}
	while not stack.is_empty():
		var v: Variant = stack.pop_back()
		if v is Array: stack.append_array(v); continue
		if v is Dictionary: stack.append_array((v as Dictionary).values()); continue
		if not v is Resource or seen.has((v as Object).get_instance_id()): continue
		seen[(v as Object).get_instance_id()] = true
		if v is Texture2D:
			if (v as Resource).resource_path == e.path: return (v as Texture2D).get_image()
			continue
		for p in (v as Object).get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]: stack.append((v as Object).get(p.name))
	return null

## BC5 keeps only red and green (Godot rebuilds blue); show both as normal maps would look.
static func _show_normal(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var nx := c.r * 2.0 - 1.0; var ny := c.g * 2.0 - 1.0
			img.set_pixel(x, y, Color(c.r, c.g, sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny)) * 0.5 + 0.5))
