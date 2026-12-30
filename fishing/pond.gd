extends "res://mods/fishing/bucket.gd"
## Fishing: a garden pond on your plot (ponds.gd puts it there). Works like the pail: E with a fish
## in hand lets it in, E with an empty hand takes the newest out; an empty pond packs up again.
const SIZE := Vector2(1.05, .72)     # half length and half width of the water
const POND_CAPACITY := 8
const PROPS := preload("res://mods/fishing/props.gd")
var pack: Callable                   # -> bool, puts the pond back in the briefcase

func setup_pond(inv: Node, source: Callable) -> void:
	inventory = inv; state_source = source; water_h = .125; radius = SIZE.x
	add_to_group("interaction_hint_sources"); add_to_group("grab_providers")
	add_child(PROPS.pond())
	var body := StaticBody3D.new(); body.name = "Solid"; var cs := CollisionShape3D.new(); var hull := ConvexPolygonShape3D.new(); var pts := PackedVector3Array()
	for i in 14: for y: float in [-.1, .17]: pts.append(Vector3(cos(TAU * i / 14) * (SIZE.x + .15), y, sin(TAU * i / 14) * (SIZE.y + .15)))
	hull.points = pts; cs.shape = hull; body.add_child(cs); add_child(body)
	_list = Label3D.new(); _list.font = FONT; _list.font_size = 44; _list.pixel_size = .0012; _list.modulate = Color("fff3d6"); _list.outline_modulate = Color("3a2616"); _list.outline_size = 12
	_list.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _list.position.y = .75; _list.visible = false; add_child(_list)
	refresh()
func fish() -> Array:
	var st: Dictionary = state_source.call()
	if not st.get("pond_fish") is Array: st["pond_fish"] = []
	return st.pond_fish
func full() -> bool: return fish().size() >= POND_CAPACITY
## Lanes: ovals inside one another, two fish on each, half a lap apart, so none ever meet.
func refresh() -> void:
	for s in _swimmers: if is_instance_valid(s.node): s.node.queue_free()
	_swimmers.clear()
	var all := fish()
	for i in mini(all.size(), POND_CAPACITY):
		var spec: Dictionary = (MODEL as Script).get_script_constant_map().get(str(all[i].id).to_upper(), MODEL.TROUT)
		var view: Node3D = MODEL.build(spec); add_child(view)
		var box: AABB = preload("res://mods/fishing/tank.gd")._box_of(view)
		var want := lerpf(.16, .26, inverse_lerp(.1, .95, clampf(float(all[i].length), .1, .95)))
		var k := minf(want / box.size.z, minf(.085 / box.size.y, .10 / box.size.x)); view.scale = Vector3.ONE * k
		var lane := i % 4
		_swimmers.append({"node": view, "phase": lane * 1.3 + (PI if i >= 4 else 0.0), "speed": .30 - lane * .02, "lane": 1.0 - .2 * lane, "size": k, "centre": -box.get_center() * k})
func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d(); var near := cam != null and cam.global_position.distance_to(global_position) < 40.0
	for s in _swimmers:
		s.node.visible = near
		if not near: continue
		s.phase = fposmod(s.phase + s.speed * delta, TAU)
		var r := Vector2(SIZE.x - .22, SIZE.y - .17) * float(s.lane)
		var way := Vector3(-sin(s.phase) * r.x, 0, cos(s.phase) * r.y)
		var turn := Basis(Vector3.UP, atan2(-way.x, -way.z) + sin(_t * 5.0 + s.lane * 9.0) * .06)
		s.node.basis = turn.scaled_local(Vector3.ONE * float(s.size)); s.node.position = Vector3(cos(s.phase) * r.x, .068, sin(s.phase) * r.y) + turn * (s.centre as Vector3)
	if _looked: _look_until = _t + .35
	_looked = false; _list.visible = _t < _look_until
	_scan_in -= delta
	if _scan_in <= 0.0: _scan_in = .4; _absorb_loose()
func _list_text() -> String:
	if fish().is_empty(): return "Garden pond (empty)"
	var lines: PackedStringArray = ["Garden pond  %d/%d" % [fish().size(), POND_CAPACITY]]; var newest := fish().duplicate(); newest.reverse()
	for f: Dictionary in newest: lines.append("%s  %d cm" % [_name(f.id), roundi(float(f.length) * 100.0)])
	return "\n".join(lines)
func _look_hit() -> Dictionary:
	var cam: Camera3D = inventory.get("camera") if is_instance_valid(inventory) else null
	if not is_instance_valid(cam) or cam.global_position.distance_to(global_position) > 5.0: return {}
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 3.0, 1)
	if inventory.get("player_body") is CollisionObject3D: q.exclude = [(inventory.player_body as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit if not hit.is_empty() and hit.collider == get_node("Solid") else {}
func interaction_hint() -> Dictionary:
	if not is_instance_valid(inventory) or not bool(inventory.get("_desktop")): return {}
	var hit := _look_hit()
	if hit.is_empty(): return {}
	_looked = true; _list.text = _list_text()
	var text := ""
	if _held_fish("desktop") != null: text = "[E] Let it into the pond" if not full() else "The pond's full"
	elif inventory.hand_busy("desktop"): return {}
	else: text = "[E] Pack up the pond" if fish().is_empty() else "[E] Take a fish out"
	return {"target": hit.collider, "text": text, "point": hit.position, "outline": null}
func desktop_use() -> bool:
	if _look_hit().is_empty(): return false
	if _held_fish("desktop") != null: return true if full() else deposit("desktop")
	if inventory.hand_busy("desktop"): return false
	if fish().is_empty(): return bool(pack.call())
	return _take("desktop", inventory.camera.global_transform)
func _over(at: Vector3, grow: float) -> bool:
	var p := to_local(at)
	return Vector2(p.x / (SIZE.x + grow), p.z / (SIZE.y + grow)).length() < 1.0 and p.y > -.1 and p.y < .45
func _absorb_loose() -> void:
	if not is_instance_valid(inventory) or full(): return
	var loose: Dictionary = inventory.get("loose")
	for token in loose.keys():
		var item: Variant = loose[token]
		if not is_instance_valid(item) or item in inventory.held.values(): continue
		var id := str((item as Node).get_meta("item_id", ""))
		if not id.begins_with("food:fish-") or not _over((item as Node3D).global_position, .05) or not inventory.inventory.consume(str(token)): continue
		loose.erase(token); var length := _length_of(item, id.trim_prefix("food:fish-")); (item as Node).queue_free(); add(id.trim_prefix("food:fish-"), length)
		if full(): return
func grab_offer(hand_side: String, sample: Dictionary) -> Dictionary:
	if fish().is_empty() or inventory.hand_busy(hand_side) or not _over(sample.get("grip_position", (sample.get("pose", Transform3D.IDENTITY) as Transform3D).origin), 0.0): return {}
	return {"target": self, "point": global_position + Vector3.UP * water_h, "text": hand_side.capitalize() + " grip · Take a fish"}
