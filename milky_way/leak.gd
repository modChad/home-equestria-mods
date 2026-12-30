extends Node3D
## Milky Way leaking when she's full (milking.gd leak_level): white drops fall from her nipples
## and leave small milk spots where they land, fading over SPOT_LIFE, so walking leaves a short
## dotted trail. "steady" (sore): about a drop a second per teat, faster as she moves and the
## teats bounce. "drip" (evening, not yet drained): now and then.
## Cheap: a few small meshes, pooled; nothing runs while she isn't leaking or nopony is near.

const STEADY_EVERY := 1.0      # seconds between drops per teat when sore, standing still
const DRIP_EVERY := 6.0        # ... in the evening drip
const SPEED_BOOST := 1.6       # moving: rate × (1 + speed m/s × this)
const SPOT_LIFE := 40.0
const MAX_SPOTS := 60
const MAX_DROPS := 12
const NEAR := 25.0             # nopony to see it beyond this (× her size)
const GRAVITY := 9.8

var host: Node                 # main.gd
var milking: Node
var _timers := [0.0, 0.0]
var _drops: Array = []         # [MeshInstance3D, velocity: Vector3, alive]
var _spots: Array = []         # [MeshInstance3D, age]
var _drop_mesh: SphereMesh
var _spot_mesh: CylinderMesh
var _milk: StandardMaterial3D
var _last_pos := Vector3.INF
var _check := 0.0
var _level := ""


func _ready() -> void:
	top_level = true
	_milk = StandardMaterial3D.new()
	_milk.albedo_color = Color(0.97, 0.97, 0.94)
	_milk.roughness = 0.25
	_milk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_mesh = SphereMesh.new(); _drop_mesh.radius = 0.006; _drop_mesh.height = 0.016
	_drop_mesh.radial_segments = 8; _drop_mesh.rings = 4; _drop_mesh.material = _milk
	_spot_mesh = CylinderMesh.new(); _spot_mesh.top_radius = 1.0; _spot_mesh.bottom_radius = 1.0
	_spot_mesh.height = 0.002; _spot_mesh.radial_segments = 12; _spot_mesh.rings = 1


func _physics_process(delta: float) -> void:
	_move_drops(delta)
	_age_spots(delta)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		_level = milking.leak_level() if milking != null else ""
	if _level.is_empty(): return
	var her: Node3D = host.her() if host != null else null
	var teats: Node = host.teats_for(her) if her != null else null
	if teats == null or not _seen(her): return
	var at := her.global_position
	var speed := 0.0
	if _last_pos.is_finite(): speed = Vector2(at.x - _last_pos.x, at.z - _last_pos.z).length() / delta
	_last_pos = at
	var every := STEADY_EVERY if _level == "steady" else DRIP_EVERY
	every /= 1.0 + minf(speed, 4.0) * SPEED_BOOST
	for i in 2:
		_timers[i] -= delta
		if _timers[i] > 0.0: continue
		_timers[i] = every * randf_range(0.7, 1.3)
		var tip: Vector3 = teats.nipple_global(i)
		if tip.is_finite(): _drop(tip, her)


## Near the camera (a trail nopony sees costs nothing).
func _seen(her: Node3D) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return true
	var size: Variant = her.get("body_scale")
	return her.global_position.distance_to(camera.global_position) < NEAR * (float(size) if size != null else 1.0)


func _drop(at: Vector3, her: Node3D) -> void:
	var mesh: MeshInstance3D
	if _drops.size() >= MAX_DROPS:
		var oldest: Array = _drops.pop_front(); mesh = oldest[0]
	else:
		mesh = MeshInstance3D.new(); mesh.mesh = _drop_mesh
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
	var size: Variant = her.get("body_scale")
	mesh.scale = Vector3.ONE * (float(size) if size != null else 1.0)
	mesh.global_position = at
	mesh.visible = true
	# Leaves her moving with her body, a little scatter.
	var v := Vector3(randf_range(-0.05, 0.05), -0.2, randf_range(-0.05, 0.05))
	if "velocity" in her: v += (her.get("velocity") as Vector3) * 0.9
	_drops.append([mesh, v, her.get_rid() if her is CollisionObject3D else RID()])


func _move_drops(delta: float) -> void:
	if _drops.is_empty(): return
	var space := get_world_3d().direct_space_state
	var keep: Array = []
	for d: Array in _drops:
		var mesh: MeshInstance3D = d[0]
		var v: Vector3 = d[1]
		v.y -= GRAVITY * delta
		var from := mesh.global_position
		var to := from + v * delta
		var query := PhysicsRayQueryParameters3D.create(from, to + Vector3.DOWN * 0.01, 1)
		if (d[2] as RID).is_valid(): query.exclude = [d[2]]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			_spot(hit.position, hit.normal, mesh.scale.x)
			mesh.visible = false
			continue
		if v.y < -12.0 or from.y - to.y > 50.0:
			mesh.visible = false; continue
		mesh.global_position = to
		d[1] = v
		keep.append(d)
	# Hidden drops go back into the pool (re-used by _drop).
	for d: Array in _drops:
		if not (d[0] as MeshInstance3D).visible: (d[0] as MeshInstance3D).queue_free()
	_drops = keep


func _spot(at: Vector3, normal: Vector3, size: float) -> void:
	var mesh: MeshInstance3D
	if _spots.size() >= MAX_SPOTS:
		var oldest: Array = _spots.pop_front(); mesh = oldest[0]
	else:
		mesh = MeshInstance3D.new(); mesh.mesh = _spot_mesh
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := _milk.duplicate() as StandardMaterial3D
		mesh.material_override = mat
		add_child(mesh)
	var r := randf_range(0.012, 0.028) * size
	var up := normal.normalized() if normal.length() > 0.1 else Vector3.UP
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up, side.cross(up)).orthonormalized().scaled(Vector3(r, 1.0, r * randf_range(0.8, 1.3)))
	mesh.global_transform = Transform3D(basis, at + up * 0.003)
	(mesh.material_override as StandardMaterial3D).albedo_color.a = 0.9
	mesh.visible = true
	_spots.append([mesh, 0.0])


func _age_spots(delta: float) -> void:
	for s: Array in _spots:
		s[1] = float(s[1]) + delta
		var left := 1.0 - float(s[1]) / SPOT_LIFE
		var mesh: MeshInstance3D = s[0]
		if left <= 0.0:
			mesh.visible = false
		else:
			(mesh.material_override as StandardMaterial3D).albedo_color.a = 0.9 * minf(left * 3.0, 1.0)
	while not _spots.is_empty() and not (_spots[0][0] as MeshInstance3D).visible and float(_spots[0][1]) >= SPOT_LIFE:
		(_spots.pop_front()[0] as MeshInstance3D).queue_free()
