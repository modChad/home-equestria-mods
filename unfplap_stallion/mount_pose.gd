extends SkeletonModifier3D
## His mounting pose (mount.gd): the last modifier on his body's skeleton, after the game's own, rotations of the rig
## only, as the game's supported rear (world/relationships/affection_pose.gd): the skeleton's root turned about the line
## through his two flanks by `rear` (front up) and moved by `offset`; each hind leg solved back to the hoof planted
## before the turn (a two-bone solve of femur and lower leg, the hock and hoof keeping their turn from before it); the
## forelegs folded round her barrel toward `clasp_l` and `clasp_r`, the cannons laid back along her (`fold_dir`); his
## neck turned back down by the rear and `nod` more, so his head comes over her neck. Blended in and out by `weight`;
## once faded out (fade_out) it frees itself. Little is allocated per frame here; bed_pose.gd's lean solve allocates more.

const NECK := [&"pony_neck1", &"pony_neck2", &"pony_head"]
const NECK_SHARE := [0.4, 0.35, 0.25]
## The lean (nod) shared down the neck when nod_shares does not hold all six: carried mostly at the neck's base, the head
## riding on the neck with no turn of its own (pivoting from the base of the neck; tilting the head on its joint would
## fold it into his neck).
const NOD_SHARE := [0.8, 0.2, 0.0]
## The lean (nod) shared over his spine and neck the way unfplap lowers her neck in its standing act (his neck comes
## down from its base above the shoulders, as hers does): spine1, spine2, spine3, neck1, neck2 and the head, each turned
## this share of the lean (below 0: lifted, the head's chin). From unfplap 0.7.2's standing recipe
## (poses/standing_recipe.gd: its bow at 2.4 on the spine and neck, neck down 30 degrees over neck1 and neck2, the head's
## chin up 30), each angle over the 50.8 degrees her neck line drops with them: a lean of 50.8 turns his bones as hers.
## Her whole spine bow (spine1 to 3) is taken at his withers (spine3) alone: the same neck line and face, with less of
## his chest pressed into her back. The spine's share comes before his forelegs reach round her, so they follow his
## chest.
var nod_shares := PackedFloat32Array([0.0, 0.0, 0.408, 0.512, 0.458, -0.482])

var mount: Node
## The game's joint limits for his limbs (pony_joint_limits.gd: legs only), applied after each limb turn.
var limits: Object
## His head leaning in (the kiss or the nuzzle): the muzzle (mouth_local, in his head bone's frame) brought toward
## reach_target (world), blended by reach_weight.
var reach_target := Vector3.INF
## The reach turns his head alone about its joint, his neck as the game holds it; false: his head, upper and lower neck
## in turn.
var reach_head_only := true
var mouth_local := Vector3.INF
var reach_weight := 0.0
## His head lowered over her neck (mount.gd HEAD_LOW): after the neck's bend, his upper and lower neck turned about his
## lateral axis only so the muzzle (mouth_local) comes toward head_goal (world; INF: none, the reach above instead), and
## his head turned about the same axis so his face (eye_local to mouth_local, both in his head bone's frame) is pitched
## face_pitch (radians; below level when negative). LOWER_ROUNDS rounds, each neck turn at most LOWER_STEP.
var head_goal := Vector3.INF
var eye_local := Vector3.INF
var face_pitch := -1.40
## His face held at this pitch (radians above level; negative = below) after the neck's bend and nod, his head alone
## turned about his lateral axis (eye_local and mouth_local, both in his head bone's frame, give the face's line); NAN:
## the face as the bend leaves it (the nod then takes the face down with the neck).
var face_keep := NAN
const LOWER_ROUNDS := 4
const LOWER_STEP := 0.35
## The nuzzle (mount.gd): her neck is beside him then, so his neck first turns about his up axis toward the goal's
## bearing (at most HEAD_YAW_MAX, 55% at the lower neck and 45% above), and the rounds then work in the turned plane.
var head_yaw := false
const HEAD_YAW_MAX := 0.7
var rear := 0.0
var offset := Vector3.ZERO
var clasp_l := Vector3.INF
var clasp_r := Vector3.INF
var fold_dir := Vector3.DOWN
var nod := 0.0
var weight := 0.0
## The planted hind hoof tips (world), taken before the first turn after each placement.
var plants := PackedVector3Array()
## His hind hooves planted this much further out each side than where he stood (m, times his size): his legs clear hers.
const STANCE_OUT := 0.07
## And this much more each side (m, world), the mount's share for a mare broader in the hips than he is.
var stance_extra := 0.0
var _fading := false
var _fade_rate := 1.0
var _found := false
var _root := -1
var _flank := PackedInt32Array()
var _femur := PackedInt32Array()
var _lower := PackedInt32Array()
var _tarsal := PackedInt32Array()
var _hoof := PackedInt32Array()
var _arm := PackedInt32Array()
var _fore := PackedInt32Array()
var _wrist := PackedInt32Array()
var _finger := PackedInt32Array()
var _neck := PackedInt32Array()
var _lean_spine := PackedInt32Array()
var _hips := -1
## The drawn pose as this (last) modifier left it, skeleton space: read by the mount, since bone poses read outside the
## skeleton's update are the ones before the modifiers. INF origin until the first pass.
var posed_head := Transform3D(Basis.IDENTITY, Vector3.INF)
var posed_neck := Vector3.INF
var posed_hips := Vector3.INF
## His hoof tips as this pass left them (skeleton space; fore L, R then hind L, R), for tests and debugging.
var posed_hooves := PackedVector3Array([Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF])
var plant_error := 0.0


func blend_toward(to: float, step: float) -> void:
	if not _fading:
		weight = move_toward(weight, to, step)


func reach_toward(to: float, step: float) -> void:
	reach_weight = move_toward(reach_weight, to, step)


func fade_out(seconds: float) -> void:
	_fading = true
	_fade_rate = 1.0 / maxf(seconds, 0.05)


func reset_plants() -> void:
	plants.clear()


func _find(sk: Skeleton3D) -> bool:
	if _found:
		return _root >= 0
	_found = true
	var hips := sk.find_bone("pony_hips")
	if hips < 0:
		return false
	_root = hips
	_hips = hips
	while sk.get_bone_parent(_root) >= 0:
		_root = sk.get_bone_parent(_root)
	for side: String in ["L", "R"]:
		_flank.append(sk.find_bone("pony_flank_" + side))
		_femur.append(sk.find_bone("pony_femur_" + side))
		_lower.append(sk.find_bone("pony_legLower_" + side))
		_tarsal.append(sk.find_bone("pony_tarsal_" + side))
		_hoof.append(sk.find_bone("pony_hoof_%s_end" % side))
		_arm.append(sk.find_bone("pony_upperArm_" + side))
		_fore.append(sk.find_bone("pony_lowerArm_" + side))
		var wrist := sk.find_bone("pony_wrist_" + side)
		_wrist.append(wrist if wrist >= 0 else sk.find_bone("pony_hand_" + side))
		_finger.append(sk.find_bone("pony_finger_%s_end" % side))
	for name: StringName in NECK:
		_neck.append(sk.find_bone(name))
	for name: String in ["pony_spine1", "pony_spine2", "pony_spine3"]:
		_lean_spine.append(sk.find_bone(name))
	for k in 2:
		if _flank[k] < 0 or _femur[k] < 0 or _lower[k] < 0 or _tarsal[k] < 0 or _hoof[k] < 0:
			_root = -1
	return _root >= 0


func _process_modification_with_delta(delta: float) -> void:
	var timed := mount != null and bool(mount.get("timing"))
	var t0 := Time.get_ticks_usec() if timed else 0
	_modify(delta)
	if timed and mount != null:
		mount.set("spent_us", int(mount.get("spent_us")) + Time.get_ticks_usec() - t0)


func _modify(delta: float) -> void:
	if _fading:
		weight = move_toward(weight, 0.0, delta * _fade_rate)
		if weight <= 0.0:
			queue_free()
			return
	var sk := get_skeleton()
	if sk == null or weight <= 0.0001 or mount == null or not _find(sk):
		return
	var w := clampf(weight, 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var body := mount.get("avatar") as Node3D
	if not is_instance_valid(body):
		return
	var to_sk := sk.global_transform.affine_inverse()
	var forward := -body.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 1e-6 else Vector3.FORWARD
	var axis := (to_sk.basis * forward.cross(Vector3.UP)).normalized()
	# The hind hooves and the hocks' turn, before anything moves.
	if plants.size() != 2:
		plants.clear()
		# His hind hooves planted STANCE_OUT wider each side (planted where they stood, his right hind leg would pass 2 to
		# 3 cm into hers).
		var his_right := forward.cross(Vector3.UP).normalized()
		var stance := STANCE_OUT * sk.global_transform.basis.get_scale().x + stance_extra
		for k in 2:
			plants.append(sk.global_transform * sk.get_bone_global_pose(_hoof[k]).origin + his_right * (-1.0 if k == 0 else 1.0) * stance)
	var hock_l := sk.get_bone_global_pose(_tarsal[0])
	var hock_r := sk.get_bone_global_pose(_tarsal[1])
	var tip_l := sk.get_bone_global_pose(_hoof[0]).origin - hock_l.origin
	var tip_r := sk.get_bone_global_pose(_hoof[1]).origin - hock_r.origin
	# The rig's root turned about the flank line and moved.
	var hinge := (sk.get_bone_global_pose(_flank[0]).origin + sk.get_bone_global_pose(_flank[1]).origin) * 0.5
	var turn := Basis(axis, rear * w)
	var root_pose := sk.get_bone_global_pose(_root)
	# The offset: its part along his facing drives his pelvis (the strokes, below); the rest moves his body.
	var off := to_sk.basis * (offset * w)
	var fwd := (to_sk.basis * forward).normalized()
	var along := off.dot(fwd)
	root_pose.origin = hinge + turn * (root_pose.origin - hinge) + (off - fwd * along)
	root_pose.basis = turn * root_pose.basis
	sk.set_bone_global_pose(_root, root_pose)
	# The hind legs back to their hooves, the hocks keeping their turn.
	_thrust(sk, fwd * along, axis)
	_leg(sk, 0, to_sk * plants[0] - tip_l, hock_l.basis)
	_leg(sk, 1, to_sk * plants[1] - tip_r, hock_r.basis)
	# The lean's spine shares (his chest coming down at the base of his neck), before his forelegs reach round her.
	for k in _lean_spine.size():
		if _lean_spine[k] >= 0 and k < nod_shares.size():
			_turn_about(sk, _lean_spine[k], axis, -nod * nod_shares[k] * w)
	# The forelegs round her barrel.
	var fold := (to_sk.basis * fold_dir).normalized()
	if clasp_l.is_finite():
		_arm_to(sk, 0, to_sk * clasp_l, fold, w)
	if clasp_r.is_finite():
		_arm_to(sk, 1, to_sk * clasp_r, fold, w)
	# The neck turned back down: the rear undone (shared down the chain) and the lean (mostly at the neck's base).
	for k in _neck.size():
		if _neck[k] >= 0:
			_turn_about(sk, _neck[k], axis, -(rear * float(NECK_SHARE[k]) + nod * (nod_shares[3 + k] if nod_shares.size() == 6 else float(NOD_SHARE[k]))) * w)
	if not is_nan(face_keep) and mouth_local.is_finite() and eye_local.is_finite() and _neck[2] >= 0:
		_keep_face(sk, axis, (to_sk.basis * Vector3.UP).normalized(), w)
	if head_goal.is_finite() and mouth_local.is_finite() and eye_local.is_finite():
		_lower_head(sk, to_sk * head_goal, axis, (to_sk.basis * Vector3.UP).normalized(), w)
	elif reach_weight > 0.001 and reach_target.is_finite() and mouth_local.is_finite():
		_reach(sk, to_sk * reach_target, reach_weight * w)
	if _neck[2] >= 0:
		posed_head = sk.get_bone_global_pose(_neck[2])
	if _neck[0] >= 0:
		posed_neck = sk.get_bone_global_pose(_neck[0]).origin
	posed_hips = sk.get_bone_global_pose(_hips).origin
	for k in 2:
		if _finger[k] >= 0:
			posed_hooves[k] = sk.get_bone_global_pose(_finger[k]).origin
		posed_hooves[2 + k] = sk.get_bone_global_pose(_hoof[k]).origin
	plant_error = 0.0
	for k in 2:
		plant_error = maxf(plant_error, (sk.global_transform * sk.get_bone_global_pose(_hoof[k]).origin).distance_to(plants[k]))


## His face back to face_keep: his head turned about `axis` (his lateral axis: a positive turn lifts his face), twice for
## the face line's own swing, `amount` 0 to 1 of the way.
func _keep_face(sk: Skeleton3D, axis: Vector3, up: Vector3, amount: float) -> void:
	for round in 2:
		var head := sk.get_bone_global_pose(_neck[2])
		var face := head * mouth_local - head * eye_local
		if face.length_squared() < 1e-10:
			return
		var pitch_now := asin(clampf(face.normalized().dot(up), -1.0, 1.0))
		_turn_about(sk, _neck[2], axis, (face_keep - pitch_now) * amount)


## His head leaning in: a bounded turn of head, upper neck and lower neck in turn, bringing the muzzle toward `goal`
## (skeleton space), `amount` 0 to 1 of the way.
func _reach(sk: Skeleton3D, goal: Vector3, amount: float) -> void:
	for step in 5:
		for k in ([2] if reach_head_only else [2, 1, 0]):
			var bone: int = _neck[k]
			if bone < 0 or _neck[2] < 0:
				continue
			var at := sk.get_bone_global_pose(bone).origin
			var mouth := sk.get_bone_global_pose(_neck[2]) * mouth_local
			var from := mouth - at
			var to := goal - at
			if from.length_squared() < 1e-8 or to.length_squared() < 1e-8:
				continue
			var axis := from.cross(to)
			if axis.length_squared() < 1e-10:
				continue
			_turn_about(sk, bone, axis.normalized(), minf(from.angle_to(to), deg_to_rad(10.0)) * amount)


## His head lowered toward `goal` (skeleton space): rounds of his face set to face_pitch (the head about its own joint)
## and his upper then lower neck turned about `axis` (his lateral axis: a positive turn lifts his front, as the rear
## does) so the muzzle comes toward the goal in his midline plane; `amount` 0 to 1 of the way.
func _lower_head(sk: Skeleton3D, goal: Vector3, axis: Vector3, up: Vector3, amount: float) -> void:
	if _neck[0] < 0 or _neck[1] < 0 or _neck[2] < 0:
		return
	if head_yaw:
		var base := sk.get_bone_global_pose(_neck[0]).origin
		var now := sk.get_bone_global_pose(_neck[2]) * mouth_local - base
		var want := goal - base
		now -= up * now.dot(up)
		want -= up * want.dot(up)
		if now.length_squared() > 1e-8 and want.length_squared() > 1e-8:
			var yaw := clampf(now.signed_angle_to(want, up), -HEAD_YAW_MAX, HEAD_YAW_MAX) * amount
			_turn_about(sk, _neck[0], up, yaw * 0.55)
			_turn_about(sk, _neck[1], up, yaw * 0.45)
			axis = (Basis(up, yaw) * axis).normalized()
	for _r in LOWER_ROUNDS:
		_face_to(sk, axis, up, amount)
		for k in range(1, -1, -1):
			var bone: int = _neck[k]
			var at := sk.get_bone_global_pose(bone).origin
			var from := sk.get_bone_global_pose(_neck[2]) * mouth_local - at
			var to := goal - at
			from -= axis * from.dot(axis)
			to -= axis * to.dot(axis)
			if from.length_squared() < 1e-8 or to.length_squared() < 1e-8:
				continue
			_turn_about(sk, bone, axis, clampf(from.signed_angle_to(to, axis), -LOWER_STEP, LOWER_STEP) * amount)
	_face_to(sk, axis, up, amount)


## His head turned about `axis` so his face (eye to muzzle) is pitched face_pitch in his midline plane.
func _face_to(sk: Skeleton3D, axis: Vector3, up: Vector3, amount: float) -> void:
	var head := sk.get_bone_global_pose(_neck[2])
	var face := head * mouth_local - head * eye_local
	var ahead := up.cross(axis)
	var pitch := atan2(face.dot(up), face.dot(ahead))
	_turn_about(sk, _neck[2], axis, (face_pitch - pitch) * amount)


## One hind leg: femur and lower leg bring the hock to `hock_goal` (skeleton space), the knee kept on its side; the hock
## then keeps `hock_basis`, its turn from before the rear, so the hoof lands where it was planted.
func _leg(sk: Skeleton3D, k: int, hock_goal: Vector3, hock_basis: Basis) -> void:
	_two_bone(sk, _femur[k], _lower[k], _tarsal[k], hock_goal)
	var hock := sk.get_bone_global_pose(_tarsal[k])
	hock.basis = hock_basis
	sk.set_bone_global_pose(_tarsal[k], hock)


## One foreleg: upper and lower arm bring the wrist toward `goal` (blended by `w`), the cannon laid along `fold`.
func _arm_to(sk: Skeleton3D, k: int, goal: Vector3, fold: Vector3, w: float) -> void:
	if _arm[k] < 0 or _fore[k] < 0 or _wrist[k] < 0:
		return
	var wrist := sk.get_bone_global_pose(_wrist[k]).origin
	_two_bone(sk, _arm[k], _fore[k], _wrist[k], wrist.lerp(goal, w))
	if _finger[k] >= 0:
		var at := sk.get_bone_global_pose(_wrist[k]).origin
		var now := sk.get_bone_global_pose(_finger[k]).origin - at
		if now.length_squared() > 1e-8:
			_turn_global(sk, _wrist[k], now.normalized(), now.normalized().slerp(fold, w))


## Two bones (upper, lower) turned so the end joint reaches `goal` (or as near as their lengths allow), the middle joint
## staying on the side it bends to now. Skeleton space.
func _two_bone(sk: Skeleton3D, upper: int, lower: int, end: int, goal: Vector3) -> void:
	var a := sk.get_bone_global_pose(upper).origin
	var b := sk.get_bone_global_pose(lower).origin
	var c := sk.get_bone_global_pose(end).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var to_goal := goal - a
	if l1 < 1e-5 or l2 < 1e-5 or to_goal.length_squared() < 1e-10:
		return
	var u := to_goal.normalized()
	var d := clampf(to_goal.length(), absf(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
	var side := (b - a) - u * (b - a).dot(u)
	if side.length_squared() < 1e-10:
		side = (c - b) - u * (c - b).dot(u)
	if side.length_squared() < 1e-10:
		return
	side = side.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + (u * cos_a + side * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))) * l1
	_turn_global(sk, upper, (b - a).normalized(), (knee - a).normalized())
	var b2 := sk.get_bone_global_pose(lower).origin
	var c2 := sk.get_bone_global_pose(end).origin
	if (c2 - b2).length_squared() > 1e-10:
		_turn_global(sk, lower, (c2 - b2).normalized(), (a + u * d - b2).normalized())


## `bone` turned (skeleton space, about its own origin) so `from` points along `to`, then held in the game's limits.
func _turn_global(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.dot(to) > 0.999999 or from.dot(to) < -0.999:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from, to)) * pose.basis
	sk.set_bone_global_pose(bone, pose)
	_limit(sk, bone)


## The game's joint limit for `bone` (its limbs; others pass), as its own poses keep them.
func _limit(sk: Skeleton3D, bone: int) -> void:
	if limits == null or not limits.has_method("constrain"):
		return
	var held: Basis = limits.call("constrain", bone, Basis(sk.get_bone_pose_rotation(bone)))
	sk.set_bone_pose_rotation(bone, held.get_rotation_quaternion())


## The stroke through his pelvis (after unfplap's human anon_hip_thrust.gd idea): the hips carried by `move` (skeleton
## space) and tucked a little with it, the spine above graded after them (SPINE_GRADES, nearest the hips first), and
## his forehand pinned where it was (the base of his neck and both shoulders, so his head, chest and forelegs stay over
## her back); the hind legs then flex to their hooves (_leg). The member rides his hips.
const SPINE_GRADES := [0.55, 0.25, 0.1]
## Hip tuck per metre of stroke (radians): forward tucks the pelvis under.
const TUCK := 1.2
var _spine := PackedInt32Array()
var _pins := PackedInt32Array()
var _pinned_poses: Array[Transform3D] = []
var _graded_poses: Array[Transform3D] = []


func _thrust(sk: Skeleton3D, move: Vector3, axis: Vector3) -> void:
	if move.length_squared() < 1e-10 or _hips < 0:
		return
	if _pins.is_empty():
		var bone := sk.get_bone_parent(_neck[0]) if _neck[0] >= 0 else -1
		var up_chain := PackedInt32Array()
		while bone >= 0 and bone != _hips:
			up_chain.append(bone)
			bone = sk.get_bone_parent(bone)
		up_chain.reverse()
		_spine = up_chain
		for side: String in ["L", "R"]:
			_pins.append(sk.find_bone("pony_shoulder_" + side))
		_pins.append(_neck[0])
		_pinned_poses.resize(_pins.size())
		_graded_poses.resize(_spine.size())
	for i in _pins.size():
		if _pins[i] >= 0:
			_pinned_poses[i] = sk.get_bone_global_pose(_pins[i])
	for i in _spine.size():
		_graded_poses[i] = sk.get_bone_global_pose(_spine[i])
	var hips := sk.get_bone_global_pose(_hips)
	hips.origin += move
	var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
	hips.basis = Basis(axis, move.dot(up.cross(axis).normalized()) * TUCK) * hips.basis
	sk.set_bone_global_pose(_hips, hips)
	for i in _spine.size():
		var pose := _graded_poses[i]
		pose.origin += move * (float(SPINE_GRADES[i]) if i < SPINE_GRADES.size() else 0.0)
		sk.set_bone_global_pose(_spine[i], pose)
	for i in _pins.size():
		if _pins[i] >= 0:
			sk.set_bone_global_pose(_pins[i], _pinned_poses[i])


func _turn_about(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 1e-5:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	sk.set_bone_global_pose(bone, pose)
