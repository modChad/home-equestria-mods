extends SkeletonModifier3D
## Her squat in the stallion mount (mount.gd): she lowers herself, as a mare braces, which helps his reach and spares his
## neck a sharp bend. The last modifier on her skeleton while the mount holds her. Her body turned about the line through
## her shoulder joints so her croup comes down `drop` (m, times her size) and her withers stay; her neck turned back by as
## much, shared down it (NECK_SHARE, by the room the act's pose leaves each bone under the game's 30 degree limit: turned
## back at the base alone, her lower neck would bend 44 degrees), so her head looks as it did; each leg brought back to
## where the act left it (its upper two bones turned so the joint above the cannon returns there, that joint keeping its
## own turn), so her hooves stay planted and her hind legs bend at the stifle and hock. Blended by `weight` (eased); once
## faded out it frees itself.

## Her croup's drop at full weight (m, times her size) and her facing (world, level; the mount sets it each frame).
var drop := 0.09
var forward := Vector3.FORWARD
var weight := 0.0
## "bend" (the above; each hind leg's bend shared evenly by its stifle and hock, so it curves rather than zigzags from
## below) or "spread" (all four legs spread straight out from under her, each turned at its top joint `spread` radians,
## out to its side and a little forward or back, her knees and hocks at their standing angles and her hooves turned back
## flat; her whole body down level by as much as her hind legs' spread takes off).
var mode := "bend"
var spread := 0.4363
const SPREAD_ALONG := 0.3
## "blend" (the spread and the bend together): her drop for this pair, `total_drop` (m, world, at full weight; the mount
## works it out from where his member sits against her opening), taken first by the spread, as far as `spread_max`
## (radians at each leg) takes her down, and the rest by the bend at her croup.
var total_drop := 0.0
var spread_max := 0.6109
## For tests and debugging (blend): the spread's angle and drop and the bend's drop this pass (radians, m world).
var spread_now := 0.0
var spread_drop_now := 0.0
var bend_drop_now := 0.0
## Her head: "" as the game leaves it; "share": its turn from her facing shared down her neck (HEAD_SHARE over neck1,
## neck2 and head, each within the game's limits); "forward": her look held forward, her head lifted HEAD_LIFT (radians).
var head_mode := ""
var limits: Object
const HEAD_SHARE := [0.40, 0.35, 0.25]
const HEAD_LIFT := 0.12
## Her head turned partway toward him (the nuzzle: the mount eases `turn_amount` 0 to 1 while he is still short of her,
## and sets `turn_side`, 1 her right, -1 her left, the side his muzzle is on): TURN_MAX times the amount added to her
## head's turn before it is shared down her neck ("share" only). He is behind her, so she turns toward his side, never
## round to face him.
var turn_side := 0.0
var turn_amount := 0.0
const TURN_MAX := 0.6
## For tests and debugging: her withers (base of her neck) and her hips brought down this pass (m, world), and her
## head's turn from her facing before and after this pass (degrees).
var drop_front := 0.0
var drop_rear := 0.0
var head_yaw_before := 0.0
var head_yaw_after := 0.0
## For tests and debugging, what the last pass did: her hips bone brought down (m, world) and the largest move of a hoof
## from where the act left it (m, world).
var croup_drop := 0.0
var hoof_moved := 0.0

var _fading := false
var _fade_rate := 1.0
var _found := false
var _root := -1
var _hips := -1
var _neck := PackedInt32Array()
const NECK_SHARE := [0.2, 0.35, 0.45]
## Per leg (fore L, fore R, hind L, hind R): the upper bone, the middle bone, the joint above the cannon, the hoof's tip.
var _upper := PackedInt32Array()
var _middle := PackedInt32Array()
var _lower := PackedInt32Array()
var _tip := PackedInt32Array()
var _hoof := PackedInt32Array()
var _tibia := PackedInt32Array()
var _face_local := Vector3.ZERO
var _lower_before: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D(), Transform3D()]
var _tip_before := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])


func fade_out(seconds: float) -> void:
	_fading = true
	_fade_rate = 1.0 / maxf(seconds, 0.05)


func _find(sk: Skeleton3D) -> bool:
	if _found:
		return _root >= 0
	_found = true
	_hips = sk.find_bone("pony_hips")
	for name: String in ["pony_neck1", "pony_neck2", "pony_head"]:
		_neck.append(sk.find_bone(name))
	for side: String in ["L", "R"]:
		_upper.append(sk.find_bone("pony_upperArm_" + side))
		_middle.append(sk.find_bone("pony_lowerArm_" + side))
		var wrist := sk.find_bone("pony_wrist_" + side)
		_lower.append(wrist if wrist >= 0 else sk.find_bone("pony_hand_" + side))
		_tip.append(sk.find_bone("pony_finger_%s_end" % side))
	for side: String in ["L", "R"]:
		_upper.append(sk.find_bone("pony_femur_" + side))
		_middle.append(sk.find_bone("pony_legLower_" + side))
		_lower.append(sk.find_bone("pony_tarsal_" + side))
		_tip.append(sk.find_bone("pony_hoof_%s_end" % side))
	if _hips < 0 or _neck.has(-1) or _upper.has(-1) or _middle.has(-1) or _lower.has(-1):
		return false
	for k in 4:
		_hoof.append(sk.get_bone_parent(_tip[k]) if _tip[k] >= 0 else -1)
	for side: String in ["L", "R"]:
		_tibia.append(sk.find_bone("pony_tibia_" + side))
	_face_local = (sk.get_bone_global_rest(_neck[2]).basis.inverse() * Vector3(0.0, -0.4, -1.0)).normalized()
	_root = _hips
	while sk.get_bone_parent(_root) >= 0:
		_root = sk.get_bone_parent(_root)
	return true


func _process_modification_with_delta(delta: float) -> void:
	if _fading:
		weight = move_toward(weight, 0.0, delta * _fade_rate)
		if weight <= 0.0:
			queue_free()
			return
	var sk := get_skeleton()
	if sk == null or weight <= 0.0001 or not _find(sk):
		croup_drop = 0.0
		hoof_moved = 0.0
		return
	var w := clampf(weight, 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var to_sk := sk.global_transform.affine_inverse()
	var s := sk.global_transform.basis.get_scale().x
	var up := (to_sk.basis * Vector3.UP).normalized()
	var right := (to_sk.basis * forward.cross(Vector3.UP)).normalized()
	if right.length_squared() < 1e-6:
		return
	# Where the act left her legs and her neck's turn.
	for k in 4:
		_lower_before[k] = sk.get_bone_global_pose(_lower[k])
		_tip_before[k] = sk.get_bone_global_pose(_tip[k]).origin if _tip[k] >= 0 else _lower_before[k].origin
	var hips_before := sk.get_bone_global_pose(_hips).origin
	var withers_before := sk.get_bone_global_pose(_neck[0]).origin
	var fwd := up.cross(right).normalized()
	head_yaw_before = _head_yaw(sk, up, fwd)
	if mode == "spread":
		_spread_pass(sk, w, up, right, fwd, s)
		_after(sk, up, fwd, s, hips_before, withers_before)
		return
	var bend_drop := drop
	if mode == "blend":
		# The spread first: the angle that takes her down the drop (its most at SPREAD_MAX), from her hind legs' height.
		var height := 0.0
		for k in [2, 3]:
			var tip := _tip_before[k]
			height += maxf((sk.get_bone_global_pose(_upper[k]).origin - tip).dot(up), 0.05) * s
		height *= 0.5
		var spread_drop := minf(total_drop, height * (1.0 - cos(spread_max)))
		spread_now = acos(clampf(1.0 - spread_drop / maxf(height, 0.05), -1.0, 1.0)) if spread_drop > 0.0005 else 0.0
		spread_drop_now = spread_drop * w
		bend_drop = maxf(total_drop - spread_drop, 0.0)
		bend_drop_now = bend_drop * w
		if spread_now > 0.0:
			var keep := spread
			spread = spread_now
			_spread_pass(sk, w, up, right, fwd, s)
			spread = keep
			# The bend then works from where the spread put her legs.
			for k in 4:
				_lower_before[k] = sk.get_bone_global_pose(_lower[k])
		if bend_drop < 0.0005:
			_after(sk, up, fwd, s, hips_before, withers_before)
			return
	# The turn about her shoulders that brings her hips down by `drop` (a positive turn about her right lowers what is
	# behind the pivot).
	var pivot := (sk.get_bone_global_pose(_upper[0]).origin + sk.get_bone_global_pose(_upper[1]).origin) * 0.5
	var lever := hips_before - pivot
	lever -= up * lever.dot(up)
	lever -= right * lever.dot(right)
	if lever.length() < 0.05:
		return
	var theta := asin(clampf(bend_drop * w / (s * lever.length()), 0.0, 0.5))
	var turn := Basis(right, theta)
	var root_pose := sk.get_bone_global_pose(_root)
	root_pose.origin = pivot + turn * (root_pose.origin - pivot)
	root_pose.basis = turn * root_pose.basis
	sk.set_bone_global_pose(_root, root_pose)
	# Her neck turned back by as much, shared down it: her head keeps its look.
	for k in _neck.size():
		var neck_pose := sk.get_bone_global_pose(_neck[k])
		neck_pose.basis = Basis(right, -theta * float(NECK_SHARE[k])) * neck_pose.basis
		sk.set_bone_global_pose(_neck[k], neck_pose)
	# Each leg back where the act left it: the joint above the cannon returned and its turn kept. The hind legs bend
	# evenly at the stifle and hock (a two-bone turn would bend them at one joint: a zigzag seen from below).
	for k in 4:
		if k >= 2 and _tibia[k - 2] >= 0:
			_share_bend(sk, _upper[k], _tibia[k - 2], _middle[k], _lower[k], _lower_before[k].origin)
		else:
			_two_bone(sk, _upper[k], _middle[k], _lower[k], _lower_before[k].origin)
		var lower_pose := sk.get_bone_global_pose(_lower[k])
		lower_pose.basis = _lower_before[k].basis
		sk.set_bone_global_pose(_lower[k], lower_pose)
	_after(sk, up, fwd, s, hips_before, withers_before)


## Her head, and the values kept for tests and debugging, after either squat.
func _after(sk: Skeleton3D, up: Vector3, fwd: Vector3, s: float, hips_before: Vector3, withers_before: Vector3) -> void:
	_head(sk, up, fwd)
	head_yaw_after = _head_yaw(sk, up, fwd)
	drop_rear = (hips_before - sk.get_bone_global_pose(_hips).origin).dot(up) * s
	drop_front = (withers_before - sk.get_bone_global_pose(_neck[0]).origin).dot(up) * s
	croup_drop = drop_rear
	# The spread moves her hooves out by design: its own pass measured how far each tip left the height it stood at.
	if mode == "spread":
		return
	if mode == "blend":
		hoof_moved = 0.0
		for k in 4:
			if _tip[k] >= 0:
				hoof_moved = maxf(hoof_moved, absf((sk.get_bone_global_pose(_tip[k]).origin - _tip_before[k]).dot(up)) * s)
		return
	hoof_moved = 0.0
	for k in 4:
		if _tip[k] >= 0:
			hoof_moved = maxf(hoof_moved, sk.get_bone_global_pose(_tip[k]).origin.distance_to(_tip_before[k]) * s)


## The spread: her body down level, each leg turned at its top joint out (and a little forward or back) by the angle
## that sets its hoof tip back at the height it stood at, its hoof turned back flat.
func _spread_pass(sk: Skeleton3D, w: float, up: Vector3, right: Vector3, fwd: Vector3, s: float) -> void:
	var tops := PackedVector3Array()
	var tips := PackedVector3Array()
	var hoof_basis: Array[Basis] = []
	var height := PackedFloat32Array()
	for k in 4:
		var top := sk.get_bone_global_pose(_upper[k]).origin
		var tip := sk.get_bone_global_pose(_tip[k]).origin if _tip[k] >= 0 else sk.get_bone_global_pose(_lower[k]).origin
		tops.append(top)
		tips.append(tip)
		hoof_basis.append(sk.get_bone_global_pose(_hoof[k]).basis if _hoof[k] >= 0 else Basis())
		height.append(maxf((top - tip).dot(up), 0.05))
	var lowered := 0.5 * (height[2] + height[3]) * (1.0 - cos(spread * w))
	var root_pose := sk.get_bone_global_pose(_root)
	root_pose.origin -= up * lowered
	sk.set_bone_global_pose(_root, root_pose)
	for k in 4:
		var top := sk.get_bone_global_pose(_upper[k]).origin
		var tip := sk.get_bone_global_pose(_tip[k]).origin if _tip[k] >= 0 else sk.get_bone_global_pose(_lower[k]).origin
		var leg := tip - top
		var outward := right * (-1.0 if k % 2 == 0 else 1.0)
		var along := fwd * (1.0 if k < 2 else -1.0)
		var side_dir := (outward * cos(SPREAD_ALONG) + along * sin(SPREAD_ALONG)).normalized()
		var axis := leg.cross(side_dir)
		if axis.length_squared() < 1e-10:
			continue
		axis = axis.normalized()
		# The angle that sets the tip at the height it stood at (it rises as the leg turns out).
		var want_up := tips[k].dot(up)
		var lo := 0.0
		var hi := 1.2
		for i in 20:
			var mid := 0.5 * (lo + hi)
			if (top + Basis(axis, mid) * leg).dot(up) < want_up:
				lo = mid
			else:
				hi = mid
		var upper_pose := sk.get_bone_global_pose(_upper[k])
		upper_pose.basis = Basis(axis, lo) * upper_pose.basis
		sk.set_bone_global_pose(_upper[k], upper_pose)
		if _hoof[k] >= 0:
			var hoof_pose := sk.get_bone_global_pose(_hoof[k])
			hoof_pose.basis = hoof_basis[k]
			sk.set_bone_global_pose(_hoof[k], hoof_pose)
	hoof_moved = 0.0
	for k in 4:
		if _tip[k] >= 0:
			hoof_moved = maxf(hoof_moved, absf((sk.get_bone_global_pose(_tip[k]).origin - tips[k]).dot(up)) * s)


## Her head's turn from her facing (radians: her face's level direction against her forward, about up).
func _head_yaw(sk: Skeleton3D, up: Vector3, fwd: Vector3) -> float:
	var face := sk.get_bone_global_pose(_neck[2]).basis * _face_local
	face -= up * face.dot(up)
	return fwd.signed_angle_to(face, up) if face.length_squared() > 1e-8 else 0.0


## Her head as head_mode asks: its turn from her facing shared down her neck, or held forward and lifted.
func _head(sk: Skeleton3D, up: Vector3, fwd: Vector3) -> void:
	if head_mode.is_empty():
		return
	var yaw := _head_yaw(sk, up, fwd)
	var head_pose := sk.get_bone_global_pose(_neck[2])
	head_pose.basis = Basis(up, -yaw) * head_pose.basis
	sk.set_bone_global_pose(_neck[2], head_pose)
	if head_mode == "forward":
		var lateral := fwd.cross(up).normalized()
		head_pose = sk.get_bone_global_pose(_neck[2])
		head_pose.basis = Basis(lateral, HEAD_LIFT) * head_pose.basis
		sk.set_bone_global_pose(_neck[2], head_pose)
		return
	# Toward his side, partway (a turn about up by a positive angle takes her face to her left).
	if turn_amount > 0.001 and turn_side != 0.0:
		yaw += -signf(turn_side) * TURN_MAX * clampf(turn_amount, 0.0, 1.0)
	for k in 3:
		var bone_pose := sk.get_bone_global_pose(_neck[k])
		bone_pose.basis = Basis(up, yaw * float(HEAD_SHARE[k])) * bone_pose.basis
		sk.set_bone_global_pose(_neck[k], bone_pose)
		if limits != null and limits.has_method("constrain"):
			var held: Basis = limits.call("constrain", _neck[k], Basis(sk.get_bone_pose_rotation(_neck[k])))
			sk.set_bone_pose_rotation(_neck[k], held.get_rotation_quaternion())


## A hind leg bent evenly: the stifle and hock each bent a further angle (found by halving) so the hip-to-hock reach
## equals the way to `goal`, then the whole leg turned at the hip so the hock lands on it. Skeleton space.
func _share_bend(sk: Skeleton3D, femur: int, tibia: int, lower: int, end: int, goal: Vector3) -> void:
	var a := sk.get_bone_global_pose(femur).origin
	var b := sk.get_bone_global_pose(tibia).origin
	var c := sk.get_bone_global_pose(lower).origin
	var d := sk.get_bone_global_pose(end).origin
	var normal := (b - a).cross(d - a)
	if normal.length_squared() < 1e-10:
		normal = (c - a).cross(d - a)
	if normal.length_squared() < 1e-10:
		_two_bone(sk, femur, lower, end, goal)
		return
	normal = normal.normalized()
	# Each joint bends further in the sense it bends now.
	var sb := signf(normal.dot((b - a).cross(c - b)))
	var sc := signf(normal.dot((c - b).cross(d - c)))
	if sb == 0.0:
		sb = 1.0
	if sc == 0.0:
		sc = sb
	var want := a.distance_to(goal)
	var reach := func(bend: float) -> float:
		var c2 := b + Basis(normal, sb * bend) * (c - b)
		var d2 := c2 + Basis(normal, sb * bend + sc * bend) * (d - c)
		return a.distance_to(d2)
	var lo := 0.0
	var hi := 1.2
	if float(reach.call(0.0)) > want:
		for i in 20:
			var mid := 0.5 * (lo + hi)
			if float(reach.call(mid)) > want:
				lo = mid
			else:
				hi = mid
	var bend := lo
	var tibia_pose := sk.get_bone_global_pose(tibia)
	tibia_pose.basis = Basis(normal, sb * bend) * tibia_pose.basis
	sk.set_bone_global_pose(tibia, tibia_pose)
	var lower_pose := sk.get_bone_global_pose(lower)
	lower_pose.basis = Basis(normal, sc * bend) * lower_pose.basis
	sk.set_bone_global_pose(lower, lower_pose)
	var d_now := sk.get_bone_global_pose(end).origin
	if (d_now - a).length_squared() > 1e-10 and (goal - a).length_squared() > 1e-10:
		_turn_global(sk, femur, (d_now - a).normalized(), (goal - a).normalized())


## Two bones (upper, middle) turned so the end joint reaches `goal` (or as near as their lengths allow), the middle joint
## staying on the side it bends to now. Skeleton space.
func _two_bone(sk: Skeleton3D, upper: int, middle: int, end: int, goal: Vector3) -> void:
	var a := sk.get_bone_global_pose(upper).origin
	var b := sk.get_bone_global_pose(middle).origin
	var c := sk.get_bone_global_pose(end).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var to_goal := goal - a
	if l1 < 1e-5 or l2 < 1e-5 or to_goal.length_squared() < 1e-10:
		return
	var u := to_goal.normalized()
	var d := clampf(to_goal.length(), absf(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
	var bend := (b - a) - u * (b - a).dot(u)
	if bend.length_squared() < 1e-10:
		bend = (c - b) - u * (c - b).dot(u)
	if bend.length_squared() < 1e-10:
		return
	bend = bend.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + (u * cos_a + bend * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))) * l1
	_turn_global(sk, upper, (b - a).normalized(), (knee - a).normalized())
	var b2 := sk.get_bone_global_pose(middle).origin
	var c2 := sk.get_bone_global_pose(end).origin
	if (c2 - b2).length_squared() > 1e-10:
		_turn_global(sk, middle, (c2 - b2).normalized(), (a + u * d - b2).normalized())


func _turn_global(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.dot(to) > 0.999999 or from.dot(to) < -0.999:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from, to)) * pose.basis
	sk.set_bone_global_pose(bone, pose)
