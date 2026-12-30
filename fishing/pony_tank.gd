extends "res://mods/fishing/tank.gd"
## Fishing: a tank standing in a pony's own house (home_tanks.gd). To look at only: her fish are hers.
var owner_id := ""
func setup_pony(id: String, inv: Node, source: Callable) -> void:
	owner_id = id; inventory = inv; state_source = source; water_h = WATER_TOP
	add_child((load("res://mods/fishing/models/aquarium.scn") as PackedScene).instantiate())
	add_to_group("interaction_hint_sources")
	_list = Label3D.new(); _list.visible = false; add_child(_list)
	refresh()
func fish() -> Array: return (state_source.call().get("pony_tanks", {}) as Dictionary).get(owner_id, [])
func placed() -> bool: return true
func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d(); var near := cam != null and cam.global_position.distance_to(global_position) < 25.0
	for s in _swimmers:
		s.node.visible = near
		if not near: continue
		s.phase = fposmod(s.phase + s.speed * s.turn * delta, TAU)
		var at := _swim(s, sin(_t * 5.0 + s.level * 40.0) * .07)
		s.node.basis = at.basis.scaled_local(Vector3.ONE * float(s.size)); s.node.position = at.origin + at.basis * (s.centre as Vector3)
func interaction_hint() -> Dictionary:
	if not is_instance_valid(inventory) or not bool(inventory.get("_desktop")): return {}
	var cam: Camera3D = inventory.get("camera")
	if not is_instance_valid(cam) or cam.global_position.distance_to(global_position) > 3.0: return {}
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 2.6, 1)
	if inventory.get("player_body") is CollisionObject3D: q.exclude = [(inventory.player_body as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider != get_node_or_null("Solid"): return {}
	var names: PackedStringArray = []
	for f: Dictionary in fish(): names.append(_name(f.id))
	return {"target": self, "text": "%s's fish: %s" % [owner_id.replace("_", " ").capitalize(), ", ".join(names)], "point": hit.position, "outline": null}
func desktop_use() -> bool: return false
func grab_offer(_s: String, _d: Dictionary) -> Dictionary: return {}
