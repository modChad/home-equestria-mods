extends "res://world/navigation/rest_placement.gd"
## Hayburger Fixes (modChad): the Hayburger's doorway and the street in front of it count as an
## entrance, so ponies don't choose to rest, sit or stop there on their own (wandering, day plans,
## seats). Customers' walks are unchanged (they are not decided here). The rest of passage() is
## the game's own (copied: a static function cannot call its parent's).

## Room-local (before the room's 0.87 depth scale): the door wall stands at z 5.0, the street
## outside runs towards +z.
const HF_ZONE_X := 2.8
const HF_ZONE_Z := Vector2(3.0, 10.5)

static func passage(tree: SceneTree, at: Vector3, radius: float) -> bool:
	if not at.is_finite(): return true
	if _hf_hayburger_door(tree, at, radius): return true
	for home: Node3D in tree.get_nodes_in_group("house_interiors"):
		if at.distance_squared_to(home.global_position) > FAR_HOUSE * FAR_HOUSE: continue
		var outside: Vector3 = home.outside()
		var doorway: Vector3 = home.to_global(Vector3(home.doorway.x, home.floor_y, home.doorway.z))
		var inside: Vector3 = home.inside()
		inside = doorway.move_toward(inside, 1.5)
		var width := maxf(.6, float(home.door_width) * home.global_basis.x.length() * .5) + radius
		if _on_segment(at, outside, doorway, width) or _on_segment(at, doorway, inside, width): return true
	for door: Node3D in tree.get_nodes_in_group("house_doors"):
		if at.distance_squared_to(door.global_position) > FAR_DOOR * FAR_DOOR: continue
		var box: AABB = door.navigation_box
		if not box.has_volume(): continue
		var frame := door.get_parent_node_3d().global_transform * Transform3D(Basis.from_scale(door.scale), door.position)
		var local := frame.affine_inverse() * at
		var x_margin := radius / frame.basis.x.length()
		var z_margin := radius / frame.basis.z.length()
		if local.x < box.position.x - x_margin or local.x > box.end.x + x_margin: continue
		if local.z < box.position.z - z_margin or local.z > box.end.z + z_margin: continue
		if local.y >= box.position.y - .45 / frame.basis.y.length() and local.y <= box.end.y: return true
	return false

static func _hf_hayburger_door(tree: SceneTree, at: Vector3, radius: float) -> bool:
	if tree == null: return false
	var customers: Node = tree.get_first_node_in_group("hayburger_customers")
	if customers == null: return false
	var room: Variant = customers.get("_restaurant")
	if not room is Node3D or not is_instance_valid(room) or not (room as Node3D).is_inside_tree(): return false
	if at.distance_squared_to((room as Node3D).global_position) > 400.0: return false
	var local: Vector3 = (room as Node3D).to_local(at)
	return absf(local.x) < HF_ZONE_X + radius and local.z > HF_ZONE_Z.x and local.z < HF_ZONE_Z.y + radius and absf(local.y) < 1.5
