extends Node3D
## Fishing: the record board on the bank by the pier. The longest of every fish, yours and the
## ponies'; on derby day the standings instead.
const TABLE := preload("res://mods/fishing/catch_table.gd")
const FONT := preload("res://world/ui/fonts/PonyvilleMedium.ttf")
## Places to stand it, in the pier's frame (+Z is the bank).
const SPOTS := [Vector2(-3.0, 5.6), Vector2(3.0, 5.6), Vector2(-3.2, 6.6), Vector2(3.2, 6.6), Vector2(-3.4, 7.6), Vector2(3.4, 7.6), Vector2(-3.0, 8.8), Vector2(3.0, 8.8), Vector2(-4.6, 7.0), Vector2(4.6, 7.0), Vector2(-3.2, 10.0), Vector2(3.2, 10.0)]
const SIZE := Vector2(1.6, 1.3)
const HEAD := .52            # bottom of the board above the ground
var host: Node
var _cols: Array[Label3D] = []
var _title: Label3D
var _in := 0.0
var _tries := 0
var _stands := false

func setup(dock: Node3D) -> void:
	top_level = true; visible = false; set_meta("dock", dock)
	_build()

func _build() -> void:
	var wood := _paint("b98a57"); var dark := _paint("8a5f3a"); var paper := _paint("f3e8cc")
	for x: float in [-1.0, 1.0]: _box(Vector3(.1, HEAD + SIZE.y + .56, .1), Vector3(x * (SIZE.x * .5 + .02), (HEAD + SIZE.y - .40) * .5, 0), dark)
	_box(Vector3(SIZE.x, SIZE.y, .05), Vector3(0, HEAD + SIZE.y * .5, 0), wood)
	_box(Vector3(SIZE.x - .12, SIZE.y - .12, .01), Vector3(0, HEAD + SIZE.y * .5, .031), paper)
	for side: float in [-1.0, 1.0]:
		var roof := _box(Vector3(SIZE.x * .5 + .22, .05, .3), Vector3(side * (SIZE.x * .25 + .05), HEAD + SIZE.y + .085, .03), dark); roof.rotation.z = -side * .22
	_title = _text(64, HORIZONTAL_ALIGNMENT_CENTER, Vector3(0, HEAD + SIZE.y - .13, .042))
	for row: Array in [[HORIZONTAL_ALIGNMENT_LEFT, -.70], [HORIZONTAL_ALIGNMENT_RIGHT, .06], [HORIZONTAL_ALIGNMENT_RIGHT, .70]]:
		var l := _text(41, row[0], Vector3(row[1], HEAD + SIZE.y - .21, .042)); l.vertical_alignment = VERTICAL_ALIGNMENT_TOP; _cols.append(l)
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(SIZE.x + .15, 2.1, .16); cs.shape = b; cs.position.y = 1.05
	body.add_child(cs); add_child(body); body.collision_layer = 0

func _paint(hex: String) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = Color(hex); m.roughness = .9; return m
func _box(size: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b; mi.material_override = m; mi.position = at; mi.visibility_range_end = 120.0; add_child(mi); return mi
func _text(size: int, align: int, at: Vector3) -> Label3D:
	var l := Label3D.new(); l.font = FONT; l.font_size = size; l.pixel_size = .0014; l.modulate = Color("4a2c18"); l.outline_size = 0; l.horizontal_alignment = align
	l.position = at; l.visibility_range_end = 30.0; l.double_sided = false; add_child(l); return l

func _physics_process(delta: float) -> void:
	_in -= delta
	if _in > 0.0: return
	_in = 2.0
	if not _stands:
		# Only with you near: the ground has nothing solid to find until then (0.8.1 gave up while
		# the world was still loading, so the board never appeared).
		var cam := get_viewport().get_camera_3d(); var pier: Variant = get_meta("dock")
		if cam != null and is_instance_valid(pier) and (pier as Node3D).is_inside_tree() and cam.global_position.distance_to((pier as Node3D).global_position) < 45.0:
			_tries += 1; _stand()
	if _stands: show_records()

## On the ground beside the ramp, clear of anything solid.
func _stand() -> void:
	var dock: Variant = get_meta("dock")
	if not is_instance_valid(dock) or not (dock as Node3D).is_inside_tree(): return
	var space := get_world_3d().direct_space_state; var why: PackedStringArray = []
	for spot: Vector2 in SPOTS:
		var top: Vector3 = dock.to_global(Vector3(spot.x, 2.5, spot.y)); var low := INF; var high := -INF
		for x: float in [-.7, 0.0, .7]:
			var from: Vector3 = top + dock.global_basis.x * x
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1))
			if hit.is_empty(): high = INF; break
			low = minf(low, hit.position.y); high = maxf(high, hit.position.y)
		if not is_finite(high): why.append("no ground"); continue
		if high - low > .45 or absf(high - dock.global_position.y) > 1.8: why.append("slope %.2f, %.2f from the deck" % [high - low, high - dock.global_position.y]); continue
		var wet := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(top.x, high + 2.0, top.z), Vector3(top.x, low - .1, top.z), 1 << 15))
		if not wet.is_empty(): why.append("water"); continue
		var q := PhysicsShapeQueryParameters3D.new(); var b := BoxShape3D.new(); b.size = Vector3(2.0, 1.8, .8); q.shape = b; q.collision_mask = 1
		var turn: Basis = dock.global_basis.orthonormalized(); q.transform = Transform3D(turn, Vector3(top.x, high + 1.2, top.z))
		var hits := space.intersect_shape(q, 1)
		if not hits.is_empty(): why.append("blocked by " + String((hits[0].collider as Node).name)); continue
		global_transform = Transform3D(turn, Vector3(top.x, low, top.z)); visible = true; _stands = true
		for c in get_children(): if c is StaticBody3D: c.collision_layer = 1
		print("[fishing] board: stands at ", global_position.snapped(Vector3.ONE * .01)); return
	if _tries == 5: print("[fishing] board: no place by the pier yet: ", ", ".join(why))

func show_records() -> void:
	var left: PackedStringArray = []; var mid: PackedStringArray = []; var right: PackedStringArray = []
	var derby: Node = host.derby
	if is_instance_valid(derby) and derby.running():
		_title.text = "Derby day!"; left.append("Angler"); mid.append(" "); right.append("Longest fish")
		for row: Array in derby.standings().slice(0, 8): left.append(derby.name_of(row[0])); mid.append(" "); right.append("%s  %d cm" % [TABLE.name_of(row[2]), roundi(row[1] * 100.0)])
		if left.size() == 1: left.append("Nopony yet!")
	else:
		_title.text = "Pier records"; left.append("Fish"); mid.append("Anon"); right.append("Ponies")
		var st: Dictionary = host.state(); var mine: Dictionary = st.get("best", {}); var theirs: Dictionary = st.get("pony_best", {})
		for id: String in TABLE.fish_ids():
			if (TABLE.legends().has(id) or TABLE.rare().has(id)) and not mine.has(id) and not theirs.has(id): continue
			left.append(TABLE.name_of(id)); mid.append("%d cm" % roundi(float(mine[id]) * 100.0) if mine.has(id) else "-")
			var p: Dictionary = theirs.get(id, {}); right.append("%s  %d cm" % [p.pony, roundi(float(p.length) * 100.0)] if not p.is_empty() else "-")
	for i in 3: _cols[i].text = "\n".join([left, mid, right][i])
