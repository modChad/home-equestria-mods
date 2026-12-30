extends Node
## Fishing: a pony who buys a fish from you keeps it: her house gets a tank with it in (up to six;
## a seventh sends the oldest back to the river). Known from the market's own "sold" facts.
const FURNISHING := preload("res://world/housing/home_furnishing.gd")
const TANK := preload("res://mods/fishing/pony_tank.gd")
const TABLE := preload("res://mods/fishing/catch_table.gd")
const BOX := AABB(Vector3(-.485, 0, -.235), Vector3(.97, 1.06, .47))
const MOST := 6
var host: Node
var _facts: Node
var _in := 0.0
var _failed: Dictionary = {}   # house instance id -> tries

func _physics_process(delta: float) -> void:
	_in -= delta
	if _in > 0.0: return
	_in = 2.0
	if not is_instance_valid(_facts):
		_facts = get_tree().get_first_node_in_group("mechanics_facts")
		if _facts != null and _facts.has_signal("fact_added"): _facts.connect("fact_added", _on_fact)
	place_all()

func _on_fact(row: Dictionary) -> void:
	if str(row.get("type", "")) != "sold" or str(row.get("actor", "")) != "player": return
	var item := str(row.get("item", "")); var who := str(row.get("target", ""))
	# The market keeper sells hers on.
	if item.begins_with("food:fish-") and who != "" and who != "golden_harvest": give(who, item.trim_prefix("food:fish-"))

func give(who: String, id: String) -> void:
	var st: Dictionary = host.state()
	if not st.get("pony_tanks") is Dictionary: st["pony_tanks"] = {}
	if not st.pony_tanks.get(who) is Array: st.pony_tanks[who] = []
	var size: Array = TABLE.row(id).get("size", [.2, .4])
	st.pony_tanks[who].append({"id": id, "length": snappedf(lerpf(float(size[0]), float(size[1]), .35), .001)})
	while st.pony_tanks[who].size() > MOST: st.pony_tanks[who].pop_front()
	Mods.save_changed()
	for t: Node in get_tree().get_nodes_in_group("fishing_pony_tanks"): if t.owner_id == who: t.refresh()

func place_all() -> void:
	var tanks: Dictionary = host.state().get("pony_tanks", {}) if host.state().get("pony_tanks") is Dictionary else {}
	var cam := get_viewport().get_camera_3d()
	if tanks.is_empty() or cam == null: return
	for house: Node in get_tree().get_nodes_in_group("house_interiors"):
		if not house is Node3D or house.get_node_or_null("PonyTank") != null or (house as Node3D).global_position.distance_to(cam.global_position) > 90.0: continue
		if not bool(house.get("furnish_done")) and bool(house.get("furnish")): continue
		var who := str(house.get_meta("reserved_for", ""))
		if not tanks.has(who) or int(_failed.get(house.get_instance_id(), 0)) >= 3: continue
		var at := spot(house)
		if not at.origin.is_finite():
			_failed[house.get_instance_id()] = int(_failed.get(house.get_instance_id(), 0)) + 1
			if _failed[house.get_instance_id()] == 3: print("[fishing] home tank: no room in ", who, "'s house")
			continue
		var tank: Node3D = TANK.new(); tank.name = "PonyTank"; tank.top_level = true; house.add_child(tank); tank.global_transform = at
		tank.add_to_group("fishing_pony_tanks"); tank.setup_pony(who, host.tanks.inventory(), host.state)
		var body := StaticBody3D.new(); body.name = "Solid"; var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = BOX.size; cs.shape = b; cs.position.y = BOX.size.y * .5; body.add_child(cs); tank.add_child(body)
		print("[fishing] home tank: in ", who, "'s house at ", at.origin.snapped(Vector3.ONE * .01))

## Back to a wall, inside the room, clear of the furniture and of the ways through the house.
func spot(house: Node3D) -> Transform3D:
	var space := house.get_world_3d().direct_space_state
	for rect: Rect2 in house.get("floors"):
		var y: float = house.get("floor_y")
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		var mid: Vector3 = house.to_global(Vector3(rect.get_center().x, y, rect.get_center().y))
		for i in 4:
			var a: Vector3 = house.to_global(Vector3(corners[i].x, y, corners[i].y)); var b: Vector3 = house.to_global(Vector3(corners[(i + 1) % 4].x, y, corners[(i + 1) % 4].y))
			var along := (b - a).normalized(); var inward := along.cross(Vector3.UP)
			if inward.dot(mid - a) < 0.0: inward = -inward
			var length := a.distance_to(b); var step := .65
			while step < length - .6:
				var pose := Transform3D(Basis(Vector3.UP.cross(inward), Vector3.UP, inward), a + along * step + inward * .30 + Vector3.UP * .01)
				step += .25
				if not FURNISHING.fits_home(house, pose, BOX): continue
				var q := PhysicsShapeQueryParameters3D.new(); var box := BoxShape3D.new(); box.size = BOX.size + Vector3(.06, -.1, .02); q.shape = box
				q.transform = pose * Transform3D(Basis.IDENTITY, Vector3(0, BOX.size.y * .5 + .04, .0)); q.collision_mask = 1 | (1 << 17)
				if not space.intersect_shape(q, 1).is_empty(): continue
				var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(pose.origin + Vector3.UP * .3, pose.origin + Vector3.DOWN * .15, 1))
				if under.is_empty(): continue
				pose.origin.y = under.position.y + .004
				return pose
	return Transform3D(Basis.IDENTITY, Vector3.INF)

func _exit_tree() -> void:
	for t: Node in get_tree().get_nodes_in_group("fishing_pony_tanks"): t.queue_free()
