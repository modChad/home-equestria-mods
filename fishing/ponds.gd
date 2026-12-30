extends Node
## Fishing: digging the garden pond. The kit is a briefcase item (sold by stand.gd); held on your own
## plot, a click on flat clear ground digs it there. One pond; its place and fish are in the mod's
## state, and E on the empty pond packs it into the briefcase again.
const ID := "food:garden-pond"
const FURNISHING := preload("res://world/housing/home_furnishing.gd")
const POND := preload("res://mods/fishing/pond.gd")
const PLOT := 22.0              # metres from the house
const HALF := Vector2(1.3, .97) # the pond with its stones
var host: Node
var pond: Node3D
var _offer: Dictionary = {}
var _ghost: MeshInstance3D
var _trigger := true
var _in := 0.0

func _ready() -> void: add_to_group("interaction_hint_sources")

func _physics_process(delta: float) -> void:
	var inv: Node = host.tanks.inventory()
	if inv == null:
		if is_instance_valid(pond): pond.queue_free(); pond = null
		return
	_in -= delta
	if _in <= 0.0:
		_in = 1.0
		if not is_instance_valid(pond) and host.state().get("pond") is Dictionary: _put()
	var side := held_side(inv); _offer = {}
	if side != "": _offer = plan(inv, side)
	_show_ghost()
	if side != "" and side != "desktop":   # VR, untested: point down at the ground, trigger
		var down := float(inv.hand_sample(side).get("trigger", 0.0)) > .6
		if down and not _trigger: dig(inv, side)
		_trigger = down

func held_side(inv: Node) -> String:
	for s: String in inv.held: if is_instance_valid(inv.held[s]) and str(inv.held[s].get_meta("item_id", "")) == ID: return s
	return ""

func plan(inv: Node, side: String) -> Dictionary:
	var cam: Camera3D = inv.camera
	var from := cam.global_position; var way := -cam.global_basis.z
	if side != "desktop": from = inv.held[side].global_position; way = Vector3.DOWN + Vector3(way.x, 0, way.z) * .9
	var skip: Array[RID] = []
	if inv.get("player_body") is CollisionObject3D: skip.append(inv.player_body.get_rid())
	for it: Variant in inv.held.values(): if is_instance_valid(it) and it is CollisionObject3D: skip.append(it.get_rid())
	var space := cam.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way.normalized() * 5.0, 1, skip))
	if hit.is_empty(): return {}
	var at: Vector3 = hit.position; var turn := Basis(Vector3.UP, cam.global_basis.get_euler().y); var why := ""
	var house: Node3D = FURNISHING.nearest_home(get_tree(), at)
	if is_instance_valid(pond): why = "You already have a pond"
	elif house == null or Vector2(house.global_position.x - at.x, house.global_position.z - at.z).length() > PLOT: why = "Dig it on your own plot"
	elif house.has_method("contains") and house.contains(at + Vector3.UP * .1): why = "Not in the house"
	elif house.has_method("outside") and Vector2(house.outside().x - at.x, house.outside().z - at.z).length() < 2.6: why = "Leave the doorway clear"
	var low := INF; var high := -INF
	if why == "":
		for i in 13:
			var r := 0.0 if i == 12 else 1.0; var a := TAU * i / 12.0
			var p := at + turn * Vector3(cos(a) * HALF.x * r, 0, sin(a) * HALF.y * r)
			var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * .8, p + Vector3.DOWN * .8, 1, skip))
			if g.is_empty(): high = INF; break
			low = minf(low, g.position.y); high = maxf(high, g.position.y)
		if not is_finite(high) or high - low > .16: why = "The ground is too uneven"
	if why == "":
		var q := PhysicsShapeQueryParameters3D.new(); var box := BoxShape3D.new(); box.size = Vector3(HALF.x * 2.0, 1.2, HALF.y * 2.0); q.shape = box
		q.transform = Transform3D(turn, Vector3(at.x, high + .8, at.z)); q.collision_mask = 1 | (1 << 15); q.exclude = skip
		if not space.intersect_shape(q, 1).is_empty(): why = "Something is in the way"
	return {"ok": why == "", "why": why, "pose": Transform3D(turn, Vector3(at.x, high if is_finite(high) else at.y, at.z)), "point": at}

func dig(inv: Node, side: String) -> bool:
	if _offer.is_empty() or not _offer.ok: return false
	var item: Node3D = inv.held[side]; var token := str(item.get_meta("token", "")); var pose: Transform3D = _offer.pose
	if not inv.inventory.consume(token): return false
	inv.held.erase(side); inv.loose.erase(token); inv._track.erase(side); inv._claim(side, false); item.queue_free()
	if inv.has_method("_refresh_holding"): inv._refresh_holding()
	host.state()["pond"] = {"x": pose.origin.x, "y": pose.origin.y, "z": pose.origin.z, "yaw": pose.basis.get_euler().y}
	Mods.save_changed(); _put()
	preload("res://mods/fishing/sounds.gd").play_at(host, "plop", pose.origin, -4.0, .7)
	return true

func _put() -> void:
	var p: Dictionary = host.state().pond
	pond = POND.new(); pond.name = "GardenPond"; pond.top_level = true; add_child(pond)
	pond.global_transform = Transform3D(Basis(Vector3.UP, float(p.yaw)), Vector3(p.x, p.y, p.z)); pond.pack = pack
	pond.setup_pond(host.tanks.inventory(), host.state)
	get_tree().call_group("grass_footprints", "add_exclusion", "fishing_pond", pond.global_transform, HALF)

func pack() -> bool:
	var inv: Node = host.tanks.inventory()
	if inv == null or not is_instance_valid(pond) or not pond.fish().is_empty() or int(inv.inventory.grant(ID)) < 0: return false
	host.state().erase("pond"); pond.queue_free(); pond = null; Mods.save_changed()
	get_tree().call_group("grass_footprints", "remove_exclusion", "fishing_pond")
	return true

## Left click with the kit in hand (main.gd).
func on_input(event: InputEvent) -> bool:
	var inv: Node = host.tanks.inventory()
	if inv == null or not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT or held_side(inv) != "desktop": return false
	return event.pressed and not _offer.is_empty() and dig(inv, "desktop")

func _show_ghost() -> void:
	if _offer.is_empty():
		if is_instance_valid(_ghost): _ghost.visible = false
		return
	if not is_instance_valid(_ghost):
		_ghost = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 1.0; c.bottom_radius = 1.0; c.height = .04; c.radial_segments = 32; _ghost.mesh = c; _ghost.top_level = true
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _ghost.material_override = m; add_child(_ghost)
	_ghost.visible = true; _ghost.global_transform = _offer.pose * Transform3D(Basis.from_scale(Vector3(HALF.x, 1, HALF.y)), Vector3.UP * .05)
	(_ghost.material_override as StandardMaterial3D).albedo_color = Color(.35, .9, .45, .4) if _offer.ok else Color(.95, .35, .3, .4)

func interaction_hint() -> Dictionary:
	var inv: Node = host.tanks.inventory()
	if inv == null or _offer.is_empty(): return {}
	var side := held_side(inv)
	if side == "": return {}
	return {"target": inv.held[side], "text": ("Click · Dig the pond here" if side == "desktop" else "Trigger · Dig the pond here") if _offer.ok else str(_offer.why), "point": _offer.point, "outline": null, "visible_pick": true}
