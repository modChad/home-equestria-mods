extends "res://mods/fishing/bucket.gd"
## Fishing: the water in one aquarium (child of its inventory item, made by tanks.gd). Works like
## the pier's pail (bucket.gd): E with a fish in hand puts it in, E with an empty hand takes the
## newest out, looking at the glass lists them. Only the glass answers: E on the cabinet, or on a
## tank with no fish, is the game's own pick-up. Rocks and plants fill the back third of the tank
## (tools/_fish_lab/tank.blend), so the fish keep to the clear water in front of them.
const TANK_CAPACITY := 6
## The model's own frame (metres; floor at 0, doors toward +Z).
const GLASS_LOW := .62            # top of the cabinet
const GLASS_TOP := 1.06
const HALF := Vector2(.4125, .1625)   # inside of the glass, half width and half depth
const WATER_TOP := .993
const LANE_BACK := -.034          # nothing decorative stands in front of this
const LEVELS := [.915, .835, .755]    # two fish each, always on opposite sides of their loop
const LEVEL_ROOM := .074          # the tallest a fish may be, so the levels never touch
const LONGEST := .135
const LOOP := Vector2(.28, .044)  # half width and half depth of the loop they swim
var item: RigidBody3D
var token := ""
var _near := true
var _near_in := 0.0

func setup_tank(body: RigidBody3D, inv: Node, source: Callable) -> void:
	item = body; inventory = inv; state_source = source; token = str(body.get_meta("token", ""))
	water_h = WATER_TOP
	add_to_group("interaction_hint_sources"); add_to_group("grab_providers")
	# The game centres an item's model on its body: this node stands where the model's floor is.
	var visual: Variant = body.get_meta("food_visual", null)
	if visual is Node3D and is_instance_valid((visual as Node3D).get("_model")): position = (visual.get("_model") as Node3D).position
	_list = Label3D.new(); _list.font = FONT; _list.font_size = 44; _list.pixel_size = .0008; _list.modulate = Color("fff3d6")
	_list.outline_modulate = Color("3a2616"); _list.outline_size = 12; _list.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_list.position.y = GLASS_TOP + .2; _list.visible = false; add_child(_list)
	refresh()

func fish() -> Array:
	var st: Dictionary = state_source.call()
	if not st.get("tanks") is Dictionary: st["tanks"] = {}
	if not st.tanks.get(token) is Array: st.tanks[token] = []
	return st.tanks[token]

func full() -> bool: return fish().size() >= TANK_CAPACITY

## Standing where it was put (at home), not in a hand or lying about.
func placed() -> bool:
	return is_instance_valid(item) and is_instance_valid(inventory) and not item in inventory.held.values() \
		and (inventory.inventory.loans.get(token, {}) as Dictionary).has("furnishing_home")

func refresh() -> void:
	for s in _swimmers: if is_instance_valid(s.node): s.node.queue_free()
	_swimmers.clear()
	var all = fish()
	for i in mini(all.size(), TANK_CAPACITY):
		var f: Dictionary = all[i]
		var spec: Dictionary = (MODEL as Script).get_script_constant_map().get(str(f.id).to_upper(), MODEL.TROUT)
		var view: Node3D = MODEL.build(spec)
		add_child(view)
		# Big ones stay bigger than small ones, but every fish fits its level and can turn round.
		var length: float = lerpf(.09, LONGEST, inverse_lerp(.1, .95, clampf(float(f.length), .1, .95)))
		var box := _box_of(view)
		var k: float = minf(length / maxf(box.size.z, .01), LEVEL_ROOM / maxf(box.size.y, .01))
		view.scale = Vector3.ONE * k
		var level: int = i % LEVELS.size()
		# The two on a level share speed and direction, half a loop apart, so they never meet.
		_swimmers.append({"node": view, "phase": level * 1.7 + (PI if i >= LEVELS.size() else 0.0), "turn": 1.0 if level % 2 == 0 else -1.0,
			"speed": .34 + .05 * level, "level": float(LEVELS[level]), "size": k, "centre": -box.get_center() * k})

static func _box_of(view: Node3D) -> AABB:
	var box := AABB(); var first := true
	for mi: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var at := mi.transform; var up := mi.get_parent()
		while up is Node3D and up != view: at = (up as Node3D).transform * at; up = up.get_parent()
		var b: AABB = at * mi.mesh.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

## Where a swimmer is, in this node's frame.
func _swim(s: Dictionary, wiggle: float) -> Transform3D:
	var mid := (HALF.y + LANE_BACK) * .5
	var tangent := Vector3(-sin(s.phase) * LOOP.x, 0, cos(s.phase) * LOOP.y) * float(s.turn)
	var basis_ := Basis(Vector3.UP, atan2(-tangent.x, -tangent.z) + wiggle)
	return Transform3D(basis_, Vector3(cos(s.phase) * LOOP.x, s.level, mid + sin(s.phase) * LOOP.y))

func _process(delta: float) -> void:
	_t += delta
	_near_in -= delta
	if _near_in <= 0.0:
		_near_in = .5
		var cam := get_viewport().get_camera_3d()
		_near = cam != null and cam.global_position.distance_to(global_position) < 25.0
	var show_fish: bool = _near and is_instance_valid(item) and is_instance_valid(inventory) and not item in inventory.held.values()
	for s in _swimmers:
		var n: Node3D = s.node
		if not is_instance_valid(n): continue
		n.visible = show_fish
		if not show_fish: continue
		s.phase = fposmod(s.phase + s.speed * s.turn * delta, TAU)
		var at := _swim(s, sin(_t * 5.0 + s.level * 40.0) * .07)
		n.basis = at.basis.scaled_local(Vector3.ONE * float(s.size))
		n.position = at.origin + at.basis * (s.centre as Vector3)
	if _looked: _look_until = _t + .35
	_looked = false
	_list.visible = _t < _look_until
	_scan_in -= delta
	if _scan_in <= 0.0:
		_scan_in = .4
		if _near and placed(): _absorb_loose()

func _list_text() -> String:
	var all = fish()
	if all.is_empty(): return "Fish tank (empty)"
	var lines: PackedStringArray = ["Fish tank  %d/%d" % [all.size(), TANK_CAPACITY]]
	var newest = all.duplicate(); newest.reverse()
	for f: Dictionary in newest: lines.append("%s  %d cm" % [_name(f.id), roundi(float(f.length) * 100.0)])
	return "\n".join(lines)

func interaction_hint() -> Dictionary:
	if not placed() or not bool(inventory.get("_desktop")): return {}
	var hit = _look_hit()
	if hit.is_empty(): return {}
	_looked = true; _list.text = _list_text()
	var text = ""
	if _held_fish("desktop") != null: text = "[E] Put in the tank" if not full() else "The tank's full"
	elif fish().is_empty() or inventory.hand_busy("desktop"): return {}
	else: text = "[E] Take a fish out"
	return {"target": item, "text": text, "point": hit.position, "collider": item}

## The glass under the crosshair, or {} (the cabinet below it is the game's to pick up).
func _look_hit() -> Dictionary:
	if not placed(): return {}
	var cam: Camera3D = inventory.get("camera")
	if not is_instance_valid(cam) or cam.global_position.distance_to(global_position) > 5.0: return {}
	var q = PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 2.6, 1 | (1 << 17))
	var skip: Array[RID] = []
	var body: Variant = inventory.get("player_body")
	if body is CollisionObject3D: skip.append((body as CollisionObject3D).get_rid())
	for held: Variant in inventory.held.values():
		if is_instance_valid(held) and held is CollisionObject3D: skip.append((held as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit = cam.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider != item: return {}
	return hit if to_local(hit.position).y >= GLASS_LOW else {}

## Desktop E. False leaves the key to the game.
func desktop_use() -> bool:
	if _look_hit().is_empty(): return false
	if _held_fish("desktop") != null:
		if full(): print("[fishing] tank: full"); return true
		return deposit("desktop")
	if fish().is_empty() or inventory.hand_busy("desktop"): return false
	return _take("desktop", inventory.camera.global_transform)

func _inside(point: Vector3, grow: float) -> bool:
	var local := to_local(point)
	return absf(local.x) < HALF.x + grow and absf(local.z) < HALF.y + grow and local.y > GLASS_LOW and local.y < GLASS_TOP + .1

## A loose fish let go in the tank or on top of it swims (VR's way in, untested).
func _absorb_loose() -> void:
	if full(): return
	var loose: Dictionary = inventory.get("loose")
	for key in loose.keys():
		var other: Variant = loose[key]
		if not is_instance_valid(other) or other == item or other in inventory.held.values(): continue
		var id = str((other as Node).get_meta("item_id", ""))
		if not id.begins_with("food:fish-") or not _inside((other as Node3D).global_position, .06): continue
		if not inventory.inventory.consume(str(key)): continue
		loose.erase(key)
		var length := _length_of(other, id.trim_prefix("food:fish-"))
		(other as Node).queue_free()
		add(id.trim_prefix("food:fish-"), length)
		if full(): return

## VR (untested): a free hand gripping at the glass takes the newest fish.
func grab_offer(hand_side: String, sample: Dictionary) -> Dictionary:
	if not placed() or fish().is_empty() or inventory.hand_busy(hand_side): return {}
	var pose: Transform3D = sample.get("pose", Transform3D.IDENTITY)
	if not _inside(sample.get("grip_position", pose.origin), .05): return {}
	return {"target": self, "point": global_position + global_basis.y * WATER_TOP, "text": hand_side.capitalize() + " grip · Take a fish"}
