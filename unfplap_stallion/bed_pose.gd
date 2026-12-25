extends "res://mods/unfplap_stallion/mount_pose.gd"
## His pose on the bed (bed_mount_refined.gd), the last modifier on his body's skeleton: mount_pose.gd's rear, offset and
## strokes, forelegs and records, with these of the bed's own (mount_pose.gd itself, the standing act's, is unchanged):
## - Kneeling (`kneel`, switch C, which bed_mount_refined.gd keeps off): each hind leg's hock brought to its place on the
##   mattress (kneel_hocks, world) by the femur and lower leg, the stifle kept forward, free of the game's standing joint
##   limits (they stop the fold), and the cannon laid back along the mattress (kneel_back, world) so the hoof rests on it.
##   Off: the standing plants.
## - The lean (`nod`) from the root of his neck with mount_pose.gd's shares (nod_shares: spine3, neck1, neck2 and the head's
##   counter-turn); with `lean_goal` set (world) the lean is solved each pass so his muzzle (mouth_local) comes to it, the
##   neck yawed (at most YAW_MOST, as the standing nuzzle shares it: 55% at the lower neck) so the muzzle comes to it from
##   the side, and the head rolled `kiss_roll` about its face line so the two muzzles pass beside each other. The head
##   turns on its own joint only by its share of the lean (no fold at the poll), and with the kiss by `stretch` as well:
##   nose-up on its own joint (at most `stretch_most`), searched after the lean and the yaw, so his head reaches out
##   straighter only when they leave his muzzle short of her mouth (a taller mare's lies past his lean's reach). The solved
##   lean, yaw and stretch are eased in over SOLVE_TAU.
## - The offset along his facing split between his whole body and his pelvis (the strokes), see STROKE_TAU.

## His hind legs kneeling: the hocks' places (world) and the cannons' line back along the mattress (world, unit).
var kneel := false
var kneel_hocks := PackedVector3Array()
var kneel_back := Vector3.BACK
## The lean solved for this point (world; INF: `nod` as given), the head's roll (radians) and the readouts.
var lean_goal := Vector3.INF
var kiss_roll := 0.0
const LEAN_LEAST := -0.2
const LEAN_MOST := 1.3
## The lean's ceiling now (bed_mount_refined.gd lowers it while he rests).
var lean_most := LEAN_MOST
const YAW_MOST := 0.2
## The stroke through his pelvis goes no further than this along his facing (m, times his size); the rest of the offset's
## part along his facing moves his whole body, so a drift of his body never stretches his back.
const THRUST_MOST := 0.07
## The offset's part along his facing, split: its slow part (eased over STROKE_TAU, s) to his pelvis within THRUST_MOST
## (as above: the rest moves his whole body), the stroke (what is left) to his pelvis as well, within THRUST_MOST of its
## own. Clamped whole, a steady part near the clamp would send each stroke's far end into his whole body, his head with
## it, so his head would step once a stroke during the kiss.
const STROKE_TAU := 1.5
var _along_slow := NAN
## The pelvis's part and the whole body's part of the offset along his facing this pass (m, skeleton); the stroke's part
## alone (its slow part taken off, m, skeleton: her answering rock follows it, bed_mount_refined.gd).
var solved_along := 0.0
var body_along := 0.0
var stroke_now := 0.0
var solved_lean := 0.0
var solved_yaw := 0.0
## The kiss's stretch ceiling now (radians; bed_mount_refined.gd raises it with the kiss, none at rest) and the stretch
## solved.
var stretch_most := 0.0
var solved_stretch := 0.0
var lean_miss := -1.0
## For tests and debugging: the largest change of the lean, yaw or stretch from the pass before (radians).
var solve_step := 0.0
## The lean, yaw and stretch drawn are eased toward their solution over SOLVE_TAU (s), once a physics tick (a second pass
## in the same tick starts again from the same place): where a cap stops binding as the kiss eases in or out the solution
## turns a corner, and drawn raw his face would jerk for a frame (his lip moved 2.5 cm in one frame).
const SOLVE_TAU := 0.06
var _eased := Vector3(NAN, 0.0, 0.0)
var _eased_from := Vector3.ZERO
var _eased_tick := -1
## Where her hooves rest while he does not kiss her (world, bed_mount_refined.gd hands them on): on his shoulders as with
## the kiss (below), a little nearer the base of his neck. Beside the base of his neck itself, her near foreleg would lie
## across his jaw and cheek in the act camera (worst on a taller mare).
var posed_shoulders := PackedVector3Array([Vector3.INF, Vector3.INF])
const REST_TOWARD_NECK := 0.25
## Where her hooves rest while he kisses her (world): on his shoulders, between the shoulder blade's head and the shoulder
## joint, out on each side and a little up: off his jaw line and his throat, where her hooves would hide the kiss.
var posed_kiss_shoulders := PackedVector3Array([Vector3.INF, Vector3.INF])
## His barrel's line as drawn (world: hips to the base of the neck), for her hind legs.
var posed_barrel := PackedVector3Array([Vector3.INF, Vector3.INF])
## His hocks as drawn (world), for tests and debugging; his shoulder joints (the upper arms' heads, world), for his fore
## goals' reach.
var posed_hocks := PackedVector3Array([Vector3.INF, Vector3.INF])
var posed_arms := PackedVector3Array([Vector3.INF, Vector3.INF])
var _shoulder := PackedInt32Array()


func _modify(delta: float) -> void:
	if _fading:
		weight = move_toward(weight, 0.0, delta * _fade_rate)
		if weight <= 0.0:
			queue_free()
			return
	var sk := get_skeleton()
	if sk == null or weight <= 0.0001 or mount == null or not _find(sk):
		return
	if _shoulder.is_empty():
		for side: String in ["L", "R"]:
			_shoulder.append(sk.find_bone("pony_shoulder_" + side))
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
	var up_sk := (to_sk.basis * Vector3.UP).normalized()
	var kneeling := kneel and kneel_hocks.size() == 2
	if not kneeling and plants.size() != 2:
		plants.clear()
		var his_right := forward.cross(Vector3.UP).normalized()
		var stance := STANCE_OUT * sk.global_transform.basis.get_scale().x + stance_extra
		for k in 2:
			plants.append(sk.global_transform * sk.get_bone_global_pose(_hoof[k]).origin + his_right * (-1.0 if k == 0 else 1.0) * stance)
	var hock_l := sk.get_bone_global_pose(_tarsal[0])
	var hock_r := sk.get_bone_global_pose(_tarsal[1])
	var tip_l := sk.get_bone_global_pose(_hoof[0]).origin - hock_l.origin
	var tip_r := sk.get_bone_global_pose(_hoof[1]).origin - hock_r.origin
	# The rig's root turned about the flank line and moved; the offset's part along his facing drives his pelvis.
	var hinge := (sk.get_bone_global_pose(_flank[0]).origin + sk.get_bone_global_pose(_flank[1]).origin) * 0.5
	var turn := Basis(axis, rear * w)
	var root_pose := sk.get_bone_global_pose(_root)
	var off := to_sk.basis * (offset * w)
	var fwd := (to_sk.basis * forward).normalized()
	var along_all := off.dot(fwd)
	_along_slow = along_all if is_nan(_along_slow) else lerpf(_along_slow, along_all, 1.0 - exp(-delta / STROKE_TAU))
	stroke_now = clampf(along_all - _along_slow, -THRUST_MOST, THRUST_MOST)
	var along := clampf(_along_slow, -THRUST_MOST, THRUST_MOST) + stroke_now
	solved_along = along
	body_along = along_all - along
	root_pose.origin = hinge + turn * (root_pose.origin - hinge) + (off - fwd * along)
	root_pose.basis = turn * root_pose.basis
	sk.set_bone_global_pose(_root, root_pose)
	_thrust(sk, fwd * along, axis)
	if kneeling:
		var back := (to_sk.basis * kneel_back).normalized()
		for k in 2:
			_kneel_leg(sk, k, to_sk * kneel_hocks[k], back, fwd, w)
	else:
		# Kneel off: his hind hooves stay planted on the mattress under him, carried along with the steady part of his
		# body's offset along his facing (body_along: the strokes ride in his pelvis); planted where they first stood, the
		# steady part would slide his body off them and leave the legs stretched 19 cm short.
		var carry := fwd * body_along
		_leg(sk, 0, to_sk * plants[0] + carry - tip_l, hock_l.basis)
		_leg(sk, 1, to_sk * plants[1] + carry - tip_r, hock_r.basis)
	# The lean: solved for its goal when there is one.
	var lean := nod
	var yaw := 0.0
	var stretch := 0.0
	lean_miss = -1.0
	if lean_goal.is_finite() and mouth_local.is_finite() and _lean_spine.size() == 3 and _neck[0] >= 0 and _neck[1] >= 0 and _neck[2] >= 0:
		var solved := _solve_lean(sk, to_sk * lean_goal, axis, up_sk, w)
		lean = solved.x
		yaw = solved.y
		lean_miss = solved.z
		stretch = solved.w
	var raw := Vector3(lean, yaw, stretch)
	var tick := Engine.get_physics_frames() if Engine.is_in_physics_frame() else -2 - Engine.get_process_frames()
	if is_nan(_eased.x):
		_eased = raw
		_eased_from = raw
	else:
		if tick != _eased_tick:
			_eased_from = _eased
		_eased = _eased_from.lerp(raw, 1.0 - exp(-maxf(delta, 0.0) / SOLVE_TAU))
	_eased_tick = tick
	lean = _eased.x
	yaw = _eased.y
	stretch = _eased.z
	solve_step = maxf(maxf(absf(lean - solved_lean), absf(yaw - solved_yaw)), absf(stretch - solved_stretch))
	solved_lean = lean
	solved_yaw = yaw
	solved_stretch = stretch
	for k in _lean_spine.size():
		if _lean_spine[k] >= 0 and k < nod_shares.size():
			_turn_about(sk, _lean_spine[k], axis, -lean * nod_shares[k] * w)
	var fold := (to_sk.basis * fold_dir).normalized()
	if clasp_l.is_finite():
		_arm_to(sk, 0, to_sk * clasp_l, fold, w)
	if clasp_r.is_finite():
		_arm_to(sk, 1, to_sk * clasp_r, fold, w)
	for k in _neck.size():
		if _neck[k] >= 0:
			_turn_about(sk, _neck[k], axis, -(rear * float(NECK_SHARE[k]) + lean * nod_shares[3 + k]) * w)
	if absf(stretch) > 1e-5 and _neck[2] >= 0:
		_turn_about(sk, _neck[2], axis, stretch * w)
	if absf(yaw) > 1e-5:
		_turn_about(sk, _neck[0], up_sk, yaw * 0.55 * w)
		_turn_about(sk, _neck[1], up_sk, yaw * 0.45 * w)
	if absf(kiss_roll) > 1e-5 and eye_local.is_finite() and mouth_local.is_finite():
		var head_now := sk.get_bone_global_pose(_neck[2])
		var face := head_now * mouth_local - head_now * eye_local
		if face.length_squared() > 1e-10:
			_turn_about(sk, _neck[2], face.normalized(), kiss_roll * w)
	# Records (skeleton space as mount_pose.gd keeps them; the bed's own in world).
	if _neck[2] >= 0:
		posed_head = sk.get_bone_global_pose(_neck[2])
	if _neck[0] >= 0:
		posed_neck = sk.get_bone_global_pose(_neck[0]).origin
	posed_hips = sk.get_bone_global_pose(_hips).origin
	var g := sk.global_transform
	for k in 2:
		if _finger[k] >= 0:
			posed_hooves[k] = sk.get_bone_global_pose(_finger[k]).origin
		posed_hooves[2 + k] = sk.get_bone_global_pose(_hoof[k]).origin
		posed_hocks[k] = g * sk.get_bone_global_pose(_tarsal[k]).origin
		if _arm[k] >= 0:
			posed_arms[k] = g * sk.get_bone_global_pose(_arm[k]).origin
		if _neck[0] >= 0:
			# neck_place: beside the base of his neck, on each side, on the front of his shoulder. Her hooves rest on his
			# shoulders (the kiss place), REST_TOWARD_NECK of the way toward neck_place while he does not kiss.
			var s := g.basis.get_scale().x
			var side_dir := (g.basis * axis).normalized() * (-1.0 if k == 0 else 1.0)
			var neck_place := g * sk.get_bone_global_pose(_neck[0]).origin + side_dir * 0.13 * s + Vector3.UP * 0.06 * s + forward * 0.04 * s
			posed_shoulders[k] = neck_place
			if _shoulder[k] >= 0 and _arm[k] >= 0:
				var blade := (sk.get_bone_global_pose(_shoulder[k]).origin + sk.get_bone_global_pose(_arm[k]).origin) * 0.5
				posed_kiss_shoulders[k] = g * blade + side_dir * 0.08 * s + Vector3.UP * 0.04 * s
				posed_shoulders[k] = posed_kiss_shoulders[k].lerp(neck_place, REST_TOWARD_NECK)
	posed_barrel[0] = g * posed_hips
	posed_barrel[1] = g * posed_neck if posed_neck.is_finite() else Vector3.INF
	plant_error = 0.0
	if kneeling:
		for k in 2:
			plant_error = maxf(plant_error, posed_hocks[k].distance_to(kneel_hocks[k]))
	else:
		for k in 2:
			var carried := plants[k] + sk.global_transform.basis * ((to_sk.basis * (-body.global_basis.z * Vector3(1, 0, 1)).normalized()) * body_along)
			plant_error = maxf(plant_error, (g * sk.get_bone_global_pose(_hoof[k]).origin).distance_to(carried))


## One foreleg planted on the bed: as mount_pose.gd's, free of the game's standing limits (they stop the knee before the
## cannon stands upright beside her).
func _arm_to(sk: Skeleton3D, k: int, goal: Vector3, fold: Vector3, w: float) -> void:
	if _arm[k] < 0 or _fore[k] < 0 or _wrist[k] < 0:
		return
	var wrist := sk.get_bone_global_pose(_wrist[k]).origin
	_two_bone_side(sk, _arm[k], _fore[k], _wrist[k], wrist.lerp(goal, w), Vector3.ZERO)
	if _finger[k] >= 0:
		var at := sk.get_bone_global_pose(_wrist[k]).origin
		var now := sk.get_bone_global_pose(_finger[k]).origin - at
		if now.length_squared() > 1e-8:
			_turn_free(sk, _wrist[k], now.normalized(), now.normalized().slerp(fold, w).normalized())


## One hind leg kneeling: femur and lower leg bring the hock to `hock_goal` (skeleton space), the middle joint on his
## forward side (the stifle forward, the gaskin running back down to the hock), free of the standing limits; then the
## cannon laid along `back` so the hoof rests on the mattress. `amount` 0 to 1 of the way.
func _kneel_leg(sk: Skeleton3D, k: int, hock_goal: Vector3, back: Vector3, fwd: Vector3, amount: float) -> void:
	var start := sk.get_bone_global_pose(_tarsal[k]).origin
	_two_bone_side(sk, _femur[k], _lower[k], _tarsal[k], start.lerp(hock_goal, amount), fwd)
	var hock := sk.get_bone_global_pose(_tarsal[k]).origin
	var tip := sk.get_bone_global_pose(_hoof[k]).origin
	var now := tip - hock
	if now.length_squared() > 1e-8:
		var from := now.normalized()
		_turn_free(sk, _tarsal[k], from, from.slerp(back, amount).normalized())


## Two bones (upper, lower) turned so the end joint reaches `goal`, the middle joint on the `side` side of the line from
## the upper joint to the goal (skeleton space), with no joint limits.
func _two_bone_side(sk: Skeleton3D, upper: int, lower: int, end: int, goal: Vector3, side: Vector3) -> void:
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
	var bend := side - u * side.dot(u) if side.length_squared() > 1e-10 else Vector3.ZERO
	if bend.length_squared() < 1e-10:
		bend = (b - a) - u * (b - a).dot(u)
	if bend.length_squared() < 1e-10:
		return
	bend = bend.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + (u * cos_a + bend * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))) * l1
	_turn_free(sk, upper, (b - a).normalized(), (knee - a).normalized())
	var b2 := sk.get_bone_global_pose(lower).origin
	var c2 := sk.get_bone_global_pose(end).origin
	if (c2 - b2).length_squared() > 1e-10:
		_turn_free(sk, lower, (c2 - b2).normalized(), (a + u * d - b2).normalized())


## `bone` turned (skeleton space, about its own origin) so `from` points along `to`; no joint limits.
func _turn_free(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.dot(to) > 0.999999 or from.dot(to) < -0.999:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from, to)) * pose.basis
	sk.set_bone_global_pose(bone, pose)


## The lean, the neck's yaw and the head's stretch that bring his muzzle nearest `goal` (skeleton space): his spine3, neck
## and head joints and muzzle as they stand before the lean, turned as the pass will turn them, searched over the lean,
## the yaw and (when allowed) the stretch in turn. Returns (lean, yaw, the muzzle's miss in metres of the skeleton's
## space, stretch).
func _solve_lean(sk: Skeleton3D, goal: Vector3, axis: Vector3, up: Vector3, w: float) -> Vector4:
	var joints := PackedVector3Array([sk.get_bone_global_pose(_lean_spine[2]).origin, sk.get_bone_global_pose(_neck[0]).origin,
		sk.get_bone_global_pose(_neck[1]).origin, sk.get_bone_global_pose(_neck[2]).origin])
	var head := sk.get_bone_global_pose(_neck[2])
	var mouth := head * mouth_local
	var eye := head * eye_local if eye_local.is_finite() else mouth
	var top := clampf(lean_most, LEAN_LEAST + 0.05, LEAN_MOST)
	var cur := Vector3(clampf(nod, LEAN_LEAST, top), 0.0, 0.0)
	var reach := clampf(stretch_most, 0.0, 1.0)
	for _round in 3:
		cur.x = _golden(joints, mouth, eye, goal, axis, up, w, 0, LEAN_LEAST, top, cur)
		cur.y = _golden(joints, mouth, eye, goal, axis, up, w, 1, -YAW_MOST, YAW_MOST, cur)
		if reach > 0.001:
			cur.z = _golden(joints, mouth, eye, goal, axis, up, w, 2, 0.0, reach, cur)
	var reached := _mouth_for(joints, mouth, eye, axis, up, w, cur)
	return Vector4(cur.x, cur.y, reached.distance_to(goal) * sk.global_transform.basis.get_scale().x, cur.z)


## A golden-section search of one of the lean, the yaw or the stretch (`which` 0, 1, 2; the others as in `cur`) for the
## muzzle nearest `goal`.
func _golden(joints: PackedVector3Array, mouth: Vector3, eye: Vector3, goal: Vector3, axis: Vector3, up: Vector3, w: float,
		which: int, low: float, high: float, cur: Vector3) -> float:
	const R := 0.6180339887
	var a := low
	var b := high
	var c := b - (b - a) * R
	var d := a + (b - a) * R
	var fc := _miss_at(joints, mouth, eye, goal, axis, up, w, which, c, cur)
	var fd := _miss_at(joints, mouth, eye, goal, axis, up, w, which, d, cur)
	for _i in 18:
		if fc < fd:
			b = d
			d = c
			fd = fc
			c = b - (b - a) * R
			fc = _miss_at(joints, mouth, eye, goal, axis, up, w, which, c, cur)
		else:
			a = c
			c = d
			fc = fd
			d = a + (b - a) * R
			fd = _miss_at(joints, mouth, eye, goal, axis, up, w, which, d, cur)
	return (a + b) * 0.5


func _miss_at(joints: PackedVector3Array, mouth: Vector3, eye: Vector3, goal: Vector3, axis: Vector3, up: Vector3, w: float,
		which: int, value: float, cur: Vector3) -> float:
	var at := cur
	at[which] = value
	return _mouth_for(joints, mouth, eye, axis, up, w, at).distance_squared_to(goal)


## His muzzle after the pass's turns for this lean, yaw and stretch (`params` x, y, z; skeleton space): spine3, neck1,
## neck2 and head turned about the lateral axis as the pass turns them (the rear's undoing on the neck included, the
## stretch on the head), the neck yawed, the head rolled.
func _mouth_for(joints: PackedVector3Array, mouth: Vector3, eye: Vector3, axis: Vector3, up: Vector3, w: float, params: Vector3) -> Vector3:
	var lean := params.x
	var yaw := params.y
	var p := PackedVector3Array([joints[0], joints[1], joints[2], joints[3], mouth, eye])
	var angles := [-lean * nod_shares[2] * w, -(rear * float(NECK_SHARE[0]) + lean * nod_shares[3]) * w,
		-(rear * float(NECK_SHARE[1]) + lean * nod_shares[4]) * w, -(rear * float(NECK_SHARE[2]) + lean * nod_shares[5]) * w + params.z * w]
	for j in 4:
		if absf(float(angles[j])) < 1e-7:
			continue
		var turn := Basis(axis, float(angles[j]))
		for i in range(j + 1, 6):
			p[i] = p[j] + turn * (p[i] - p[j])
	if absf(yaw) > 1e-7:
		var y1 := Basis(up, yaw * 0.55 * w)
		for i in range(2, 6):
			p[i] = p[1] + y1 * (p[i] - p[1])
		var y2 := Basis(up, yaw * 0.45 * w)
		for i in range(3, 6):
			p[i] = p[2] + y2 * (p[i] - p[2])
	if absf(kiss_roll) > 1e-7:
		var face := p[4] - p[5]
		if face.length_squared() > 1e-10:
			var roll := Basis(face.normalized(), kiss_roll * w)
			p[4] = p[3] + roll * (p[4] - p[3])
	return p[4]
