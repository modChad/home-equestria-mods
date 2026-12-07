extends RefCounted
## Marry that Mare: the Town Hall's walk grid. The game's walk grid keeps only two floor spans per
## 25 cm column (WalkGrid.SPANS); over the hall the roof, the balcony ring and the upper walls fill
## them, so the room's floor and doorway are never sampled and ponies can't route in (wedding test
## 2026-12-06: every walker stalled at "Planning route" / "Waiting for the ground to be sampled").
## Same fix as modChad's Pathfinding Fix does for town houses (its house_ceilings.gd, approach
## copied here, that mod untouched) and Hayburger Fixes for its doorway: everything lying wholly
## more than ABOVE_FLOOR_M above the hall floor moves into one body tagged `navigation_ceiling`
## (high triangles of each static trimesh; whole small shapes that sit up there). Collision is
## unchanged; the grid then skips that body. Then the grid re-reads the hall.
const CEILING_NAME := "MTMHallCeiling"
const LAYER := 1
const FLOOR_M := 0.79          ## hall floor above the hall's origin (metres)
const ABOVE_FLOOR_M := 1.6

static func apply(hall: Node3D) -> AABB:
	var changed := AABB()
	if hall == null or not hall.is_inside_tree() or hall.has_node(CEILING_NAME): return changed
	var to_hall := hall.global_transform.affine_inverse()
	var scale_y := hall.global_basis.y.length()
	var limit := (FLOOR_M + ABOVE_FLOOR_M) / maxf(scale_y, 0.001)
	var ceiling := StaticBody3D.new()
	ceiling.name = CEILING_NAME; ceiling.collision_layer = LAYER; ceiling.collision_mask = 0
	ceiling.set_meta("navigation_ceiling", true)
	var bounds := AABB(); var moved := 0
	for body: StaticBody3D in hall.find_children("*", "StaticBody3D", true, false):
		if body.collision_layer != LAYER or body.physics_material_override != null or body.has_meta("navigation_ceiling"): continue
		for child: Node in body.get_children():
			var holder := child as CollisionShape3D
			if holder == null or holder.disabled or holder.shape == null: continue
			var rel: Transform3D = to_hall * holder.global_transform
			var high_box := AABB()
			if holder.shape is ConcavePolygonShape3D:
				var shape := holder.shape as ConcavePolygonShape3D
				var parts := _split(shape.get_faces(), rel, limit, shape.backface_collision)
				if parts[1] == null: continue
				_add(ceiling, parts[1], rel)
				if parts[0] == null: holder.disabled = true
				else: holder.shape = parts[0]
				high_box = rel * (parts[2] as AABB)
			else:
				var box := rel * _local_bounds(holder.shape)
				if box.position.y <= limit: continue
				_add(ceiling, holder.shape, rel); holder.disabled = true
				high_box = box
			bounds = high_box if moved == 0 else bounds.merge(high_box)
			moved += 1
	if moved == 0:
		ceiling.free(); print("[marry_that_mare] hall: nothing high to move"); return changed
	hall.add_child(ceiling)
	print("[marry_that_mare] hall: %d collision pieces above %.1f m now count as ceiling" % [moved, FLOOR_M + ABOVE_FLOOR_M])
	var world := hall.global_transform * bounds
	# the floor and the ramps below it are re-read too
	world = world.merge(AABB(hall.global_position - Vector3(12, 4, 12), Vector3(24, 8, 24)))
	for service: Node in hall.get_tree().get_nodes_in_group("pony_navigation"):
		if service.has_method("notify_geometry_changed"): service.notify_geometry_changed(world)
	return world

static func _add(ceiling: StaticBody3D, shape: Shape3D, rel: Transform3D) -> void:
	var node := CollisionShape3D.new(); node.shape = shape; node.transform = rel; ceiling.add_child(node)

static func _local_bounds(shape: Shape3D) -> AABB:
	if shape is BoxShape3D: return AABB(-(shape as BoxShape3D).size * .5, (shape as BoxShape3D).size)
	if shape is ConvexPolygonShape3D:
		var points := (shape as ConvexPolygonShape3D).points
		if points.is_empty(): return AABB()
		var box := AABB(points[0], Vector3.ZERO)
		for p in points: box = box.expand(p)
		return box
	return shape.get_debug_mesh().get_aabb()

static func _split(faces: PackedVector3Array, rel: Transform3D, limit: float, two_sided: bool) -> Array:
	var low := PackedVector3Array(); var high := PackedVector3Array(); var box := AABB()
	for i in range(0, faces.size() - 2, 3):
		var a := faces[i]; var b := faces[i + 1]; var c := faces[i + 2]
		if minf((rel * a).y, minf((rel * b).y, (rel * c).y)) > limit:
			if high.is_empty(): box = AABB(a, Vector3.ZERO)
			high.append(a); high.append(b); high.append(c)
			box = box.expand(a).expand(b).expand(c)
		else:
			low.append(a); low.append(b); low.append(c)
	return [_shape(low, two_sided), _shape(high, two_sided), box]

static func _shape(faces: PackedVector3Array, two_sided: bool) -> ConcavePolygonShape3D:
	if faces.is_empty(): return null
	var shape := ConcavePolygonShape3D.new(); shape.backface_collision = two_sided; shape.set_faces(faces)
	return shape
