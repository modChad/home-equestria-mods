extends SkeletonModifier3D
## Her head brought down to him in oral (mount.gd): the last modifier on her body skeleton while oral holds, after
## unfplap's own (its oral recipe swings her neck only a little, as for a human Anon's height; his member hangs under his
## belly, a good 30 cm below her mouth as she stands). ROUNDS rounds of: her neck turned about her up axis toward his tip
## (at most YAW_MAX in all, 55% at the lower neck, 45% above), then her head, upper and lower neck turned about her
## lateral axis so her mouth (mouth_local, in her head bone's frame) comes to `goal` (world), each turn at most STEP;
## blended by `weight`, eased by the mount; once faded out it frees itself. Nothing allocated per frame.

const NECK := [&"pony_neck1", &"pony_neck2", &"pony_head"]
const ROUNDS := 6
const STEP := 0.35
const YAW_MAX := 0.9

var goal := Vector3.INF
var mouth_local := Vector3.INF
## Her facing (world, level): the plane her neck pitches in.
var forward := Vector3.FORWARD
var weight := 0.0
## Her mouth to the goal as this pass left it (m), for tests and debugging; -1 before a pass.
var reached := -1.0
var _fading := false
var _fade_rate := 1.0
var _found := false
var _neck := PackedInt32Array()


func fade_out(seconds: float) -> void:
	_fading = true
	_fade_rate = 1.0 / maxf(seconds, 0.05)


func _find(sk: Skeleton3D) -> bool:
	if _found:
		return _neck.size() == 3
	_found = true
	for name: StringName in NECK:
		var bone := sk.find_bone(name)
		if bone < 0:
			_neck.clear()
			return false
		_neck.append(bone)
	return true


func _process_modification_with_delta(delta: float) -> void:
	if _fading:
		weight = move_toward(weight, 0.0, delta * _fade_rate)
		if weight <= 0.0:
			queue_free()
			return
	var sk := get_skeleton()
	if sk == null or weight <= 0.001 or not goal.is_finite() or not mouth_local.is_finite() or not _find(sk):
		return
	var w := clampf(weight, 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var to_sk := sk.global_transform.affine_inverse()
	var g := to_sk * goal
	var up := (to_sk.basis * Vector3.UP).normalized()
	var fwd := to_sk.basis * forward
	fwd -= up * fwd.dot(up)
	if fwd.length_squared() < 1e-8:
		return
	var axis := fwd.normalized().cross(up).normalized()
	# Rounds of: toward him about her up axis (the lower neck 55%, the upper 45%, YAW_MAX in all), then down to him
	# about her lateral axis (head, upper and lower neck in turn). The turn toward him is asked again each round, since
	# bringing her head down moves her mouth round the base of her neck.
	var yaw_total := 0.0
	for _r in ROUNDS:
		var base := sk.get_bone_global_pose(_neck[0]).origin
		var now := sk.get_bone_global_pose(_neck[2]) * mouth_local - base
		var want := g - base
		now -= up * now.dot(up)
		want -= up * want.dot(up)
		if now.length_squared() > 1e-8 and want.length_squared() > 1e-8:
			var yaw := clampf(now.signed_angle_to(want, up), -YAW_MAX - yaw_total, YAW_MAX - yaw_total) * w
			yaw_total += yaw
			_turn(sk, _neck[0], up, yaw * 0.55)
			_turn(sk, _neck[1], up, yaw * 0.45)
			axis = (Basis(up, yaw) * axis).normalized()
		for k in range(2, -1, -1):
			var at := sk.get_bone_global_pose(_neck[k]).origin
			var from := sk.get_bone_global_pose(_neck[2]) * mouth_local - at
			var to := g - at
			from -= axis * from.dot(axis)
			to -= axis * to.dot(axis)
			if from.length_squared() < 1e-8 or to.length_squared() < 1e-8:
				continue
			_turn(sk, _neck[k], axis, clampf(from.signed_angle_to(to, axis), -STEP, STEP) * w)
	_smooth(sk, delta)
	reached = (sk.get_bone_global_pose(_neck[2]) * mouth_local).distance_to(g) * sk.global_transform.basis.get_scale().x


## The pass's result lightly smoothed in time so her neck does not pop: each neck bone and her head turned at most
## SMOOTH_RATE (rad/s) from what was drawn the frame before.
const SMOOTH_RATE := 1.6
var _out: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]
var _out_ok := false


func _smooth(sk: Skeleton3D, delta: float) -> void:
	var most := SMOOTH_RATE * maxf(delta, 0.0)
	for i in 3:
		var now := sk.get_bone_pose_rotation(_neck[i]).normalized()
		if _out_ok:
			var turn := _out[i].angle_to(now)
			if turn > most and turn > 1e-6:
				now = _out[i].slerp(now, most / turn).normalized()
			sk.set_bone_pose_rotation(_neck[i], now)
		_out[i] = now
	_out_ok = true


func _turn(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 1e-5:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	sk.set_bone_global_pose(bone, pose)
