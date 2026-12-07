extends Node
## Optimare: VRAM report (modChad). Ctrl+Alt+V in a world prints where video memory goes and writes
## user://vram_report.txt. Read-only: it changes nothing in the game.
## - Totals: the renderer's own counters (video, texture, buffer memory).
## - Textures: every texture used by a material in the scene tree (material overrides, surface
##   materials, next passes, shader parameters), each counted once, grouped by folder, plus the 30
##   biggest. Sizes are ESTIMATES from width x height x the format's bytes per pixel (+1/3 for
##   mipmaps): Godot 4.5 gives scripts no per-texture byte count. UI and terrain textures aren't
##   in this list; the gap to the renderer's texture total shows how much isn't.
## - Meshes: every mesh in the scene tree (each mesh counted once), grouped by where it sits in
##   the tree (zone / building). Sizes are ESTIMATES from vertex and index counts (32 bytes a
##   vertex + 4 an index): Godot gives no per-mesh byte count.
## - Terrain: resident Terrain3D regions x the per-region cost world_terrain.gd states (12 MB,
##   3 MB at half resolution).

const OUT := "user://vram_report.txt"
const MB := 1048576.0


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo: return
	if key.physical_keycode == KEY_V and key.ctrl_pressed and key.alt_pressed:
		report()
		get_viewport().set_input_as_handled()


func report() -> void:
	var lines := PackedStringArray()
	lines.append("VRAM report  %s  game %s  card %s" % [Time.get_datetime_string_from_system(), ProjectSettings.get_setting("application/config/version", ""), RenderingServer.get_video_adapter_name()])
	var quality := get_node_or_null("/root/Quality")
	if quality != null and quality.has_method("preset_name"): lines.append("Preset: %s" % str(quality.call("preset_name")))
	var video := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / MB
	var tex := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / MB
	var buf := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / MB
	lines.append("Totals (renderer): video %.0f MB = textures %.0f MB + buffers %.0f MB + other %.0f MB" % [video, tex, buf, maxf(0.0, video - tex - buf)])
	lines.append("")
	_terrain(lines)
	lines.append("")
	_textures(lines)
	lines.append("")
	_meshes(lines)
	var text := "\n".join(lines)
	print(text)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(text); f.close()
	var path := ProjectSettings.globalize_path(OUT)
	if has_node("/root/Settings"): get_node("/root/Settings").set("message", "VRAM report written to " + path)
	print("[optimare] written to ", path)


func _terrain(lines: PackedStringArray) -> void:
	var script: Script = load("res://world/terrain/world_terrain.gd")
	var world: Variant = script.get("instance") if script != null else null
	if world == null or not is_instance_valid(world):
		lines.append("Terrain: not loaded"); return
	var t3d: Variant = world.get("terrain")
	var data: Variant = t3d.get("data") if t3d != null else null
	var regions: int = int(data.call("get_region_count")) if data != null and data.has_method("get_region_count") else -1
	var half := bool(world.get("half_res"))
	var each := 3.0 if half else 12.0
	lines.append("Terrain: %d regions resident x %.0f MB = ~%.0f MB (window %s m%s; figure per region from world_terrain.gd)" % [regions, each, regions * each, str(world.get("window_m")), ", half-res" if half else ""])


## Bytes per pixel by Image.Format (block formats averaged per pixel).
const BPP := {Image.FORMAT_L8: 1.0, Image.FORMAT_LA8: 2.0, Image.FORMAT_R8: 1.0, Image.FORMAT_RG8: 2.0,
	Image.FORMAT_RGB8: 4.0, Image.FORMAT_RGBA8: 4.0, Image.FORMAT_RGBA4444: 2.0, Image.FORMAT_RGB565: 2.0,
	Image.FORMAT_RF: 4.0, Image.FORMAT_RGF: 8.0, Image.FORMAT_RGBF: 16.0, Image.FORMAT_RGBAF: 16.0,
	Image.FORMAT_RH: 2.0, Image.FORMAT_RGH: 4.0, Image.FORMAT_RGBH: 8.0, Image.FORMAT_RGBAH: 8.0,
	Image.FORMAT_RGBE9995: 4.0, Image.FORMAT_DXT1: 0.5, Image.FORMAT_DXT3: 1.0, Image.FORMAT_DXT5: 1.0,
	Image.FORMAT_RGTC_R: 0.5, Image.FORMAT_RGTC_RG: 1.0, Image.FORMAT_BPTC_RGBA: 1.0, Image.FORMAT_BPTC_RGBF: 1.0,
	Image.FORMAT_BPTC_RGBFU: 1.0, Image.FORMAT_ETC: 0.5, Image.FORMAT_ETC2_R11: 0.5, Image.FORMAT_ETC2_R11S: 0.5,
	Image.FORMAT_ETC2_RG11: 1.0, Image.FORMAT_ETC2_RG11S: 1.0, Image.FORMAT_ETC2_RGB8: 0.5, Image.FORMAT_ETC2_RGBA8: 1.0,
	Image.FORMAT_ETC2_RGB8A1: 0.5, Image.FORMAT_ASTC_4x4: 1.0, Image.FORMAT_ASTC_8x8: 0.25}


func _textures(lines: PackedStringArray) -> void:
	var found := {}   # texture RID id -> Texture
	var materials := {}
	for node: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		if gi.material_override != null: materials[gi.material_override.get_instance_id()] = gi.material_override
		if gi.material_overlay != null: materials[gi.material_overlay.get_instance_id()] = gi.material_overlay
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(i)
				if m != null: materials[m.get_instance_id()] = m
			if mi.mesh != null:
				for i in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(i)
					if m != null: materials[m.get_instance_id()] = m
	var queue: Array = materials.values()
	var done := {}
	while not queue.is_empty():
		var m: Material = queue.pop_back()
		if m == null or done.has(m.get_instance_id()): continue
		done[m.get_instance_id()] = true
		if m.next_pass != null: queue.append(m.next_pass)
		var values: Array = []
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
			for u: Dictionary in (m as ShaderMaterial).shader.get_shader_uniform_list(true):
				values.append((m as ShaderMaterial).get_shader_parameter(str(u.name)))
		else:
			for prop: Dictionary in m.get_property_list():
				if int(prop.get("type", 0)) == TYPE_OBJECT: values.append(m.get(str(prop.name)))
		for v: Variant in values:
			if v is Texture and is_instance_valid(v):
				var rid: RID = (v as Texture).get_rid()
				if rid.is_valid(): found[rid.get_id()] = v
	var groups := {}
	var rows: Array = []
	var total := 0.0
	for key: Variant in found:
		var t: Texture = found[key]
		var w := 0; var h := 0; var layers := 1
		if t is Texture2D: w = (t as Texture2D).get_width(); h = (t as Texture2D).get_height()
		elif t is TextureLayered: w = (t as TextureLayered).get_width(); h = (t as TextureLayered).get_height(); layers = (t as TextureLayered).get_layers()
		elif t is Texture3D: w = (t as Texture3D).get_width(); h = (t as Texture3D).get_height(); layers = (t as Texture3D).get_depth()
		var fmt := RenderingServer.texture_get_format(t.get_rid())
		var bytes := w * h * layers * float(BPP.get(fmt, 4.0)) * (4.0 / 3.0)
		total += bytes
		var path := t.resource_path
		var folder := _folder(path) if not path.is_empty() else "(made at runtime / no path)"
		if not groups.has(folder): groups[folder] = [0.0, 0]
		groups[folder][0] += bytes; groups[folder][1] += 1
		rows.append([bytes, path if not path.is_empty() else "(no path) " + t.get_class(), "%dx%d%s" % [w, h, (" x%d" % layers) if layers > 1 else ""], fmt])
	lines.append("TEXTURES in materials: %d, ~%.0f MB (estimate; see the renderer's texture total above for everything)" % [rows.size(), total / MB])
	lines.append("  By folder:")
	var keys := groups.keys(); keys.sort_custom(func(a, b) -> bool: return groups[a][0] > groups[b][0])
	for k: Variant in keys.slice(0, 30): lines.append("    %8.1f MB  %4d  %s" % [groups[k][0] / MB, groups[k][1], k])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	lines.append("  Biggest:")
	for r: Array in rows.slice(0, 30): lines.append("    %8.1f MB  %-14s fmt %-3d %s" % [r[0] / MB, r[2], r[3], r[1]])


func _meshes(lines: PackedStringArray) -> void:
	var seen := {}
	var groups := {}   # tree place -> [bytes, meshes, triangles]
	var total := 0.0
	for node: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if node is MeshInstance3D: mesh = (node as MeshInstance3D).mesh
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null: mesh = (node as MultiMeshInstance3D).multimesh.mesh
		if mesh == null or seen.has(mesh.get_instance_id()): continue
		seen[mesh.get_instance_id()] = true
		var bytes := 0.0; var tris := 0
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var verts := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if a[Mesh.ARRAY_VERTEX] != null else 0
			var idx: Variant = a[Mesh.ARRAY_INDEX]
			var n := (idx as PackedInt32Array).size() if idx != null else 0
			bytes += verts * 32.0 + n * 4.0
			tris += (n if n > 0 else verts) / 3
		total += bytes
		var place := _place(node)
		if not groups.has(place): groups[place] = [0.0, 0, 0]
		groups[place][0] += bytes; groups[place][1] += 1; groups[place][2] += tris
	lines.append("MESHES: %d unique, ~%.0f MB (estimate)" % [seen.size(), total / MB])
	var keys := groups.keys(); keys.sort_custom(func(a, b) -> bool: return groups[a][0] > groups[b][0])
	for k: Variant in keys.slice(0, 30): lines.append("    %8.1f MB  %5d meshes  %8d tris  %s" % [groups[k][0] / MB, groups[k][1], groups[k][2], k])


static func _folder(path: String) -> String:
	var p := path.trim_prefix("res://")
	if p.begins_with(".godot/imported/"): p = p.trim_prefix(".godot/imported/").get_slice("-", 0)
	var parts := p.split("/")
	return "/".join(parts.slice(0, mini(3, parts.size() - 1))) if parts.size() > 1 else p


## The node's place in the tree, two levels under the scene root's children (zone / building).
func _place(node: Node) -> String:
	var parts := str(node.get_path()).trim_prefix("/root/").split("/")
	return "/".join(parts.slice(0, mini(3, parts.size() - 1)))
