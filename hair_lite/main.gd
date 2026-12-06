extends Node
## Lighter Hair (modChad): other mods' ponies. The base game's hair is replaced file by file by this
## pack; this script lightens the hair and worn pieces (pendants and the like) that OTHER mods give
## their ponies (Dazzlings Ponified, Apogee and Delta Vee, and any future one), with no list to keep.
##
## When a model from res://mods/... enters the tree under a pony (node with an `identity`), each heavy
## mesh in it is swapped for a reduced copy before the pony builds tail anchors from it:
##   hair (name has Mane/Tail): over 30k tris -> a quarter, over 6k -> half (as the Mane 6 / background)
##   anything else (pendants, hats...): over 4k tris -> half
## Tails keep every vertex (tail contacts index them); the rest drop unused ones. Same simplifier as
## tools/reduce_hair.gd (meshoptimizer via ImporterMesh.generate_lods, nearest step).
## The first time costs a short hitch per model; results are cached in the mod's data folder
## (keyed by source path, mesh and its size), so later loads are a file read.

const VERSION := 1
const SKIP := ["res://mods/hair_lite/", "res://mods/anonfilly_patch/"]   # already reduced
const HAIR_BIG := 30000
const HAIR_MIN := 6000
const OTHER_MIN := 4000

var _done := {}      # source mesh instance id -> reduced Mesh (or the source when left alone)
var _cache_dir := ""


func _ready() -> void:
	var mods := get_node_or_null("/root/Mods")
	_cache_dir = mods.data_folder("hair_lite").path_join("cache") if mods != null else "user://hair_lite_cache"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_cache_dir))
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added): get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var path := node.scene_file_path
	if path.is_empty() or not path.begins_with("res://mods/"): return
	for s: String in SKIP:
		if path.begins_with(s): return
	if not node is Node3D or not _under_pony(node): return
	for mi: Node in [node] + node.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D and (mi as MeshInstance3D).mesh is ArrayMesh: _swap(mi, path)


func _under_pony(node: Node) -> bool:
	var n := node.get_parent()
	while n != null:
		if "identity" in n and n.get("identity") is Resource: return true
		n = n.get_parent()
	return false


func _swap(mi: MeshInstance3D, path: String) -> void:
	var src := mi.mesh as ArrayMesh
	var id := src.get_instance_id()
	if not _done.has(id): _done[id] = _reduced(src, path, String(mi.name))
	if _done[id] != src: mi.mesh = _done[id]


## The reduced copy of `src` (from the cache, or made now), or `src` itself when it's light enough.
func _reduced(src: ArrayMesh, path: String, mesh_name: String) -> Mesh:
	if src.get_blend_shape_count() > 0: return src
	var tris := 0; var verts := 0
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		if a[Mesh.ARRAY_INDEX] == null: return src
		tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		verts += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var hair := "mane" in mesh_name.to_lower() or "tail" in mesh_name.to_lower()
	var ratio := 0.0
	if hair: ratio = 0.25 if tris > HAIR_BIG else (0.5 if tris > HAIR_MIN else 0.0)
	elif tris > OTHER_MIN: ratio = 0.5
	if ratio == 0.0: return src
	var tail := "tail" in mesh_name.to_lower()
	var key := ("%d|%s|%s|%d|%d|%.2f" % [VERSION, path, mesh_name, tris, verts, ratio]).md5_text()
	var file := _cache_dir.path_join(key + ".res")
	if ResourceLoader.exists(file):
		var cached := ResourceLoader.load(file, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if cached != null and cached.get_surface_count() == src.get_surface_count(): return cached
	var t0 := Time.get_ticks_msec()
	var out := _reduce(src, ratio, not tail)
	if out == null: return src
	ResourceSaver.save(out, file, ResourceSaver.FLAG_COMPRESS)
	print("[hair_lite] %s %s: %d -> %d tris (%d ms, cached)" % [path.get_file(), mesh_name, tris, int(out.get_meta("hair_lite_tris", 0)), Time.get_ticks_msec() - t0])
	return out


## A new ArrayMesh at about `ratio` of src's triangles (closest simplifier step), coarser steps as LODs.
## `compact` drops vertices no longer used. Null when nothing could be cut.
static func _reduce(src: ArrayMesh, ratio: float, compact: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	var before := 0; var after := 0
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var flags := src.surface_get_format(s) & (((1 << 22) - 1) << 13)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var want := int(idx.size() * ratio)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", flags)
		im.generate_lods(25.0, 60.0, [])
		var base := im.get_surface_arrays(0)
		var best := -1; var bd := 1 << 30
		for l in im.get_surface_lod_count(0):
			var n := im.get_surface_lod_indices(0, l).size()
			if n < idx.size() * 0.9 and absi(n - want) < bd: bd = absi(n - want); best = l
		var main_idx: PackedInt32Array = idx if best < 0 else im.get_surface_lod_indices(0, best)
		var lods := {}
		if best >= 0:
			for l in range(best + 1, im.get_surface_lod_count(0)): lods[im.get_surface_lod_size(0, l)] = im.get_surface_lod_indices(0, l)
		var vcount := (base[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if compact and best >= 0:
			var remap := PackedInt32Array(); remap.resize(vcount); remap.fill(-1)
			var order := PackedInt32Array()
			for list: PackedInt32Array in [main_idx] + lods.values():
				for v in list:
					if remap[v] < 0: remap[v] = order.size(); order.append(v)
			for slot in base.size():
				var a: Variant = base[slot]
				if a == null or slot == Mesh.ARRAY_INDEX or a.size() == 0 or a.size() % vcount != 0: continue
				var per: int = a.size() / vcount
				var o: Variant = a.duplicate(); o.resize(order.size() * per)
				for i in order.size():
					for c in per: o[i * per + c] = a[order[i] * per + c]
				base[slot] = o
			var fix := func(list: PackedInt32Array) -> PackedInt32Array:
				var rr := PackedInt32Array(); rr.resize(list.size())
				for i in list.size(): rr[i] = remap[list[i]]
				return rr
			main_idx = fix.call(main_idx)
			for k: Variant in lods.keys(): lods[k] = fix.call(lods[k])
		base[Mesh.ARRAY_INDEX] = main_idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, [], lods, flags)
		out.surface_set_material(s, src.surface_get_material(s))
		out.surface_set_name(s, src.surface_get_name(s))
		before += idx.size() / 3; after += main_idx.size() / 3
	if after >= before: return null
	out.resource_name = src.resource_name
	out.set_meta("hair_lite_tris", after)
	return out
