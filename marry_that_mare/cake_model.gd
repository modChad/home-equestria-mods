extends RefCounted
## Marry that Mare: the wedding cake and the cake slice, built in code (approved in Blender,
## assets/wedding_cake.blend, 2026-12-08; renders mtm_cake_v4 / mtm_cake_cuts_v1 / mtm_cake_slice_v1).
## Three tiers of white icing with grey stripes, a ring of low-poly peach roses round the foot of
## each tier, a pink heart topper with a white rim, on a silver board. The tiers are cut into 16
## pieces (top 3, middle 5, bottom 8; each tier's first piece faces the front, +Z) so slices can
## come off one at a time. Godot axes: Y up, the cake's front is +Z (Blender -Y).

const TIERS := [[0.22, 0.16, 8], [0.17, 0.15, 5], [0.12, 0.14, 3]]   ## [radius, height, pieces], bottom up
const BOARD_R := 0.25
const BOARD_H := 0.02
const STRIPE := 0.035                  ## one light + one grey band of icing, metres
const BANDS := [0.0, 0.3, 0.36, 0.64, 0.7, 1.0]   ## sponge / filling / sponge / filling / sponge
const TOPPER_Y := 0.61                 ## heart centre (top of the top tier 0.47 + 0.14)
const PIECES := 16

static var _mats: Dictionary = {}
static var _rose: ArrayMesh

## --- materials ------------------------------------------------------------------------------------
static func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	match key:
		"icing":
			var img := Image.create(1, 16, false, Image.FORMAT_RGB8)
			for y in 16: img.set_pixel(0, y, Color(0.97, 0.95, 0.88) if y < 8 else Color(0.80, 0.79, 0.74))
			m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.55
		"sponge": m.albedo_color = Color(0.95, 0.82, 0.55); m.roughness = 0.85
		"filling": m.albedo_color = Color(0.96, 0.62, 0.62); m.roughness = 0.5
		"rose": m.albedo_color = Color(1.0, 0.72, 0.55); m.roughness = 0.6
		"rose_dark": m.albedo_color = Color(0.9, 0.52, 0.38); m.roughness = 0.6
		"heart": m.albedo_color = Color(0.95, 0.70, 0.62); m.roughness = 0.4
		"rim": m.albedo_color = Color(0.98, 0.96, 0.94); m.roughness = 0.5
		"board": m.albedo_color = Color(0.75, 0.76, 0.80); m.roughness = 0.25; m.metallic = 0.6
		"plate": m.albedo_color = Color(0.97, 0.97, 0.98); m.roughness = 0.2
	_mats[key] = m
	return m

## Blender (x, y, z) -> Godot (x, z, -y).
static func _g(x: float, y: float, z: float) -> Vector3: return Vector3(x, z, -y)

## --- the rose (12 petals in 3 rings, 102 triangles) -----------------------------------------------
static func rose_mesh() -> ArrayMesh:
	if _rose != null: return _rose
	var light := SurfaceTool.new(); light.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := SurfaceTool.new(); dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3: _petal(dark, k * 2.094, 0.002, deg_to_rad(-8.0), 0.020, 0.020, 0.004, 0.0, 3, 1)
	for k in 4: _petal(light, k * 1.571 + 0.4, 0.006, deg_to_rad(12.0), 0.026, 0.021, 0.006, -0.002, 3, 1)
	for k in 5: _petal(light, k * 1.257 + 0.9, 0.010, deg_to_rad(30.0), 0.032, 0.021, 0.008, 0.004, 3, 2)
	_rose = ArrayMesh.new()
	for pair: Array in [[light, "rose"], [dark, "rose_dark"]]:
		var st: SurfaceTool = pair[0]
		st.index(); st.generate_normals()
		st.set_material(mat(pair[1]))
		st.commit(_rose)
	return _rose

static func _petal(st: SurfaceTool, ang: float, rad: float, tilt: float, w: float, h: float, cup: float, curl: float, cols: int, rows: int) -> void:
	var grid: Array = []
	for j in rows + 1:
		var v := float(j) / rows
		var row: Array = []
		for i in cols + 1:
			var u := -1.0 + 2.0 * i / cols
			var x := u * w / 2.0 * (0.75 + 0.25 * sin(v * PI * 0.8))
			var y := cup * (1.0 - u * u) * (0.5 + 0.5 * v) + curl * v * v
			var z := v * h + (1.0 - u * u) * 0.004 * v
			# lean out (about X), out to its ring, round the bud (about Z): the Blender maths
			var y2 := y * cos(tilt) + z * sin(tilt) + rad
			var z2 := -y * sin(tilt) + z * cos(tilt)
			row.append(_g(x * cos(ang) - y2 * sin(ang), x * sin(ang) + y2 * cos(ang), z2))
		grid.append(row)
	for j in rows:
		for i in cols:
			var a: Vector3 = grid[j][i]; var b: Vector3 = grid[j][i + 1]; var c: Vector3 = grid[j + 1][i + 1]; var d: Vector3 = grid[j + 1][i]
			for p: Vector3 in [a, b, c, a, c, d]: st.add_vertex(p)

## --- the whole cake -----------------------------------------------------------------------------
## Node "WeddingCake": Board, Topper, and Piece_T<tier>_<k> (tier 1 = bottom) each with its roses.
## cut_order() lists the pieces in the order they come off (top tier first, front first).
static func build_cake() -> Node3D:
	var root := Node3D.new(); root.name = "WeddingCake"
	var board := MeshInstance3D.new(); board.name = "Board"; board.mesh = _cylinder(BOARD_R, BOARD_H, 40, mat("board"))
	board.position.y = BOARD_H * 0.5; root.add_child(board)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var y := BOARD_H
	for t in TIERS.size():
		var r: float = TIERS[t][0]; var h: float = TIERS[t][1]; var n: int = TIERS[t][2]
		var step := TAU / n
		var roses := maxi(9, int(TAU * r / 0.05))
		for k in n:
			var a0 := -PI * 0.5 - step * 0.5 + k * step   # Blender angle; -90 deg is the front
			var piece := MeshInstance3D.new(); piece.name = "Piece_T%d_%02d" % [t + 1, k]
			piece.mesh = _wedge(r, h, a0, step, maxi(3, roundi(40.0 / n)), y)
			piece.position.y = y; root.add_child(piece)
			for q in roses:
				var a := TAU * q / roses
				if fposmod(a - a0, TAU) >= step: continue
				var rose := MeshInstance3D.new(); rose.mesh = rose_mesh()
				var at := _g(cos(a) * (r + 0.012), sin(a) * (r + 0.012), 0.010)
				rose.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.15, 0.95, 1.15)), at)
				piece.add_child(rose)
		y += h
	root.add_child(_topper(y))
	return root

static func cut_order() -> Array:
	var out: Array = []
	for t in range(TIERS.size() - 1, -1, -1):
		for k in int(TIERS[t][2]): out.append("Piece_T%d_%02d" % [t + 1, k])
	return out

## Shows the cake with `cut` pieces gone (and the topper off once any are cut).
static func show_cut(cake: Node3D, cut: int) -> void:
	if not is_instance_valid(cake): return
	var order := cut_order()
	for i in order.size():
		var p := cake.get_node_or_null(NodePath(order[i]))
		if p != null: (p as Node3D).visible = i >= cut
	var top := cake.get_node_or_null("Topper")
	if top != null: (top as Node3D).visible = cut <= 0

## One wedge of a tier: icing outside (striped) and on top, sponge underneath, and both cut faces
## in sponge and filling bands. `base` (the tier's height on the cake) keeps the stripes lined up.
static func _wedge(r: float, h: float, a0: float, span: float, seg: int, base: float) -> ArrayMesh:
	var icing := SurfaceTool.new(); icing.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sponge := SurfaceTool.new(); sponge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fill := SurfaceTool.new(); fill.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in seg + 1:
		var a := a0 + span * i / seg
		pts.append(_g(r * cos(a), r * sin(a), 0.0))
	var up := Vector3.UP * h
	for i in seg:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[i + 1]
		var n0 := p0.normalized(); var n1 := p1.normalized()
		var v0 := base / STRIPE; var v1 := (base + h) / STRIPE
		_tri(icing, [p0, p1, p1 + up], [n0, n1, n1], [Vector2(0, v0), Vector2(0, v0), Vector2(0, v1)])
		_tri(icing, [p0, p1 + up, p0 + up], [n0, n1, n0], [Vector2(0, v0), Vector2(0, v1), Vector2(0, v1)])
		var light := Vector2(0, 0.25)   # the top: plain light icing
		_tri(icing, [up, p0 + up, p1 + up], [Vector3.UP, Vector3.UP, Vector3.UP], [light, light, light])
		_tri(sponge, [Vector3.ZERO, p1, p0], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], [])
	for side in 2:
		var edge: Vector3 = pts[0] if side == 0 else pts[seg]
		var nrm := edge.cross(Vector3.UP).normalized() * (1.0 if side == 0 else -1.0)
		for b in BANDS.size() - 1:
			var y0: float = BANDS[b] * h; var y1: float = BANDS[b + 1] * h
			var st := sponge if b % 2 == 0 else fill
			var c0 := Vector3(0, y0, 0); var c1 := Vector3(0, y1, 0); var e0 := edge + Vector3(0, y0, 0); var e1 := edge + Vector3(0, y1, 0)
			_tri(st, [c0, e0, e1], [nrm, nrm, nrm], []); _tri(st, [c0, e1, c1], [nrm, nrm, nrm], [])
	var mesh := ArrayMesh.new()
	for pair: Array in [[icing, "icing"], [sponge, "sponge"], [fill, "filling"]]:
		(pair[0] as SurfaceTool).set_material(mat(pair[1])); (pair[0] as SurfaceTool).commit(mesh)
	return mesh

static func _tri(st: SurfaceTool, p: Array, n: Array, uv: Array) -> void:
	for i in 3:
		st.set_normal(n[i])
		if not uv.is_empty(): st.set_uv(uv[i])
		st.add_vertex(p[i])

static func _cylinder(r: float, h: float, seg: int, m: Material) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = seg; c.rings = 1
	c.material = m
	return c

## The heart topper: a pink heart tube with a slightly fatter white rim behind it, on a little post.
static func _topper(top: float) -> Node3D:
	var node := Node3D.new(); node.name = "Topper"
	var post := MeshInstance3D.new(); post.mesh = _cylinder(0.008, 0.07, 12, mat("rim")); post.position.y = top + 0.035; node.add_child(post)
	for pair: Array in [[0.013, 0.0, "heart"], [0.017, -0.006, "rim"]]:
		var mi := MeshInstance3D.new(); mi.mesh = _heart_tube(float(pair[0]), mat(pair[2]))
		mi.position = Vector3(0, top + 0.14, float(pair[1])); node.add_child(mi)
	return node

static func _heart_tube(radius: float, m: Material) -> ArrayMesh:
	var path: Array = []
	var n := 48
	for i in n:
		var t := TAU * i / n
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		path.append(Vector3(x * 0.005, (y - 2.0) * 0.005, 0))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var rings: Array = []
	for i in n:
		var p: Vector3 = path[i]
		var tan: Vector3 = ((path[(i + 1) % n] as Vector3) - (path[(i - 1 + n) % n] as Vector3)).normalized()
		var side := tan.cross(Vector3.BACK).normalized()
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			ring.append(p + (side * cos(a) + Vector3.BACK * sin(a)) * radius)
		rings.append(ring)
	for i in n:
		var r0: Array = rings[i]; var r1: Array = rings[(i + 1) % n]
		for s in sides:
			var s1 := (s + 1) % sides
			for v: Vector3 in [r0[s], r1[s], r1[s1], r0[s], r1[s1], r0[s1]]: st.add_vertex(v)
	st.index(); st.generate_normals()
	st.set_material(m)
	return st.commit()

## --- the slice item (on a little white plate) ------------------------------------------------------
static func build_slice() -> Node3D:
	var root := Node3D.new(); root.name = "cake_slice"
	var plate := MeshInstance3D.new(); plate.name = "Plate"
	var cone := CylinderMesh.new(); cone.top_radius = 0.09; cone.bottom_radius = 0.075; cone.height = 0.012; cone.radial_segments = 24; cone.rings = 1
	cone.material = mat("plate"); plate.mesh = cone; plate.position.y = 0.006; root.add_child(plate)
	var slice := MeshInstance3D.new(); slice.name = "Slice"
	slice.mesh = _wedge(0.11, 0.10, -deg_to_rad(17.5), deg_to_rad(35.0), 6, 0.0)
	slice.position = Vector3(-0.05, 0.012, 0); root.add_child(slice)
	var rose := MeshInstance3D.new(); rose.name = "Rose"; rose.mesh = rose_mesh()
	rose.transform = Transform3D(Basis().scaled(Vector3(1.0, 0.9, 1.0)), Vector3(0.035, 0.112, 0)); root.add_child(rose)
	return root
