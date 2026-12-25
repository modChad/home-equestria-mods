extends SkeletonModifier3D
## Her pose under him on the bed (bed_mount_refined.gd), the last modifier on her body's skeleton, after unfplap's
## missionary pose (whose body, head and tail still move her):
## - A (`spread`): her hind legs opened wider at the hips (each leg turned `spread_angle` out from her midline about her
##   body's long line through its hip joint), then her lower leg brought round his barrel (`barrel`, world: his hips to
##   the base of his neck), her hoof to a place on his flank (FLANK_*).
## - B (`forelegs`): her forelegs up round his neck, each hoof resting on the nearer of his shoulders
##   (`shoulders`, world): the upper arm and forearm bring her knee (the wrist bone) to the cannon's length short of the
##   hoof's place, back along the line to her own shoulder, and the cannon is laid onto the place.
## - Her body answering his strokes (`rock`): her spine moved toward her head, her hips kept still.
## - G with F: her head reaching up to him and rolled from his; her upper lip and face line reported for his kiss.
## Free turns (unfplap's own pose is past the game's limits as authored). Blended by `weight`; frees itself once faded out.

const SPREAD := 0.436
## A: her thighs also swung back toward him at the hip (radians), so her knees come by his flanks and the room in front of
## her hips is left for his forelegs.
const SWING_BACK := 0.0
var swing_back := SWING_BACK
## A: her lower leg (gaskin and cannon, the hock between) brought round his barrel: her hoof to a place on his flank,
## FLANK_ALONG of the way from his hips toward the base of his neck, out from his midline by FLANK_OUT and up by FLANK_UP
## (m, world), the hock bending as it bends now.
const FLANK_ALONG := 0.3
const FLANK_OUT := 0.17
const FLANK_UP := 0.07
var spread := true
var forelegs := true
var spread_angle := SPREAD
var weight := 0.0
var barrel := PackedVector3Array([Vector3.INF, Vector3.INF])
var shoulders := PackedVector3Array([Vector3.INF, Vector3.INF])
## G with F: her mouth (mouth_local, in her head bone's frame) reaching up toward `kiss_goal` (world: just above his mouth,
## so she rises to him) by `kiss_amount`: her neck turned from its root (neck1, neck2 in turn, at most REACH_STEP a round),
## her head turned back by as much (KEEP_FACE) so her face keeps the aim her gaze gave it: she lifts her head toward him
## rather than tucking her chin, which would crane her neck steeply.
var kiss_goal := Vector3.INF
var kiss_amount := 0.0
var mouth_local := Vector3.INF
const REACH_ROUNDS := 5
const REACH_STEP := 0.09
## Her neck's reach goes no further than this at each joint (radians, all rounds together): further, her neck can crane
## steeply; he leans the rest of the way.
const REACH_MOST := [0.28, 0.28]
const KEEP_FACE := 1.0
var reach_miss := -1.0
## With F (`kiss_share`, the kiss's share whatever G says): her forelegs kept clear of the kiss. Each hoof's place slid
## back along his body (at most KISS_SLIDE_MOST, m world) until her foreleg is open to KISS_EXTEND of its length, so her
## elbow stands out less; and her elbow turned out to her side and down (KISS_ELBOW_DOWN of the way down to level), below
## the two mouths rather than up beside them (on a taller mare her folded foreleg would rise across his face). At rest as
## well, REST_CLEAR of it (at rest her near foreleg would lie across his jaw in the act camera).
const KISS_EXTEND := 0.82
const KISS_SLIDE_MOST := 0.12
const KISS_ELBOW_DOWN := 0.5
const REST_CLEAR := 1.0
var kiss_share := 0.0
var kiss_slide := PackedFloat32Array([0.0, 0.0])
## With F and G (her head coming to the kiss, `kiss_amount`): her head rolled about its own face line (her poll to her
## mouth, so her mouth stays put) by KISS_ROLL (radians), to the side away from where his own kiss roll took his skull
## top (`kiss_side`, world), so the heads tilt apart and his forelock clears her mane.
const KISS_ROLL := 0.35
## The roll's side eased rather than switched: the side test (-1 to 1) taken through ROLL_SIDE_BAND, and the side itself
## moving toward it at ROLL_SIDE_RATE (per second). Picked by a sign, it would flip her head's roll in one frame where
## the test crosses zero as he comes in for the kiss (a pop at the kiss's start, her ears and mane jumping), and the test
## sweeps through zero within a frame or two.
const ROLL_SIDE_BAND := 0.3
const ROLL_SIDE_RATE := 2.5
var _roll_side := NAN
var kiss_side := Vector3.ZERO
var kiss_roll_now := 0.0
## Her body answering his strokes (`rock`, world: toward her head by a share of his stroke, bed_mount_refined.gd): her
## spine moved by it first, graded from none at her hips (her opening stays where his stroke meets it) to all of it at
## her withers, her neck, head and forelegs carried; her legs and head are then laid from there.
var rock := Vector3.ZERO
const ROCK_GRADES := [0.35, 0.7, 1.0]
var _spine := PackedInt32Array()
var _rock_poses: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D()]
## Her mouth as this pass left it (world; INF without mouth_local), for the kiss.
var posed_mouth := Vector3.INF
## Her upper lip (lip_local, in her head bone's frame: the head rig's upper lip at rest, as the game's own mouth point takes
## it) as this pass left it (world), and her face's line out through it (from her head joint, world, unit): where his lips
## meet hers, and the steady line they meet along.
var lip_local := Vector3.INF
var posed_lip := Vector3.INF
var posed_face := Vector3.ZERO
var _head := -1
var _neck2 := -1
## For tests and debugging: her hooves (fore L, R, hind L, R) as this pass left them (world), and the forelegs' miss (m).
var posed_hooves := PackedVector3Array([Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF])
var fore_miss := PackedFloat32Array([-1.0, -1.0])

var _fading := false
var _fade_rate := 1.0
var _found := false
var _ok := false
var _hips := -1
var _neck := -1
var _femur := PackedInt32Array()
var _lower := PackedInt32Array()
var _tarsal := PackedInt32Array()
var _hoof := PackedInt32Array()
var _arm := PackedInt32Array()
var _fore := PackedInt32Array()
var _wrist := PackedInt32Array()
var _finger := PackedInt32Array()


func fade_out(seconds: float) -> void:
	_fading = true
	_fade_rate = 1.0 / maxf(seconds, 0.05)


func _find(sk: Skeleton3D) -> bool:
	if _found:
		return _ok
	_found = true
	_hips = sk.find_bone("pony_hips")
	_neck = sk.find_bone("pony_neck1")
	_neck2 = sk.find_bone("pony_neck2")
	_head = sk.find_bone("pony_head")
	for side: String in ["L", "R"]:
		_femur.append(sk.find_bone("pony_femur_" + side))
		_lower.append(sk.find_bone("pony_legLower_" + side))
		_tarsal.append(sk.find_bone("pony_tarsal_" + side))
		_hoof.append(sk.find_bone("pony_hoof_%s_end" % side))
		_arm.append(sk.find_bone("pony_upperArm_" + side))
		_fore.append(sk.find_bone("pony_lowerArm_" + side))
		var wrist := sk.find_bone("pony_wrist_" + side)
		_wrist.append(wrist if wrist >= 0 else sk.find_bone("pony_hand_" + side))
		_finger.append(sk.find_bone("pony_finger_%s_end" % side))
	for name: String in ["pony_spine1", "pony_spine2", "pony_spine3"]:
		_spine.append(sk.find_bone(name))
	_ok = _hips >= 0 and _neck >= 0
	return _ok


func _process_modification_with_delta(delta: float) -> void:
	if _fading:
		weight = move_toward(weight, 0.0, delta * _fade_rate)
		if weight <= 0.0:
			queue_free()
			return
	var sk := get_skeleton()
	if sk == null or weight <= 0.0001 or not _find(sk):
		return
	var w := clampf(weight, 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var g := sk.global_transform
	var to_sk := g.affine_inverse()
	var hips := sk.get_bone_global_pose(_hips).origin
	var long := sk.get_bone_global_pose(_neck).origin - hips
	if long.length_squared() < 1e-8:
		return
	long = long.normalized()
	if rock.length_squared() > 1e-10:
		_rock(sk, to_sk.basis * rock * w)
	if spread:
		var b0 := to_sk * barrel[0] if barrel[0].is_finite() else Vector3.INF
		var b1 := to_sk * barrel[1] if barrel[1].is_finite() else Vector3.INF
		for k in 2:
			_open_leg(sk, k, hips, long, b0, b1, w)
	if forelegs:
		for k in 2:
			_foreleg(sk, k, to_sk, w)
	reach_miss = -1.0
	if kiss_amount > 0.001 and kiss_goal.is_finite() and mouth_local.is_finite() and _head >= 0 and _neck2 >= 0:
		_reach_up(sk, to_sk * kiss_goal, w * kiss_amount)
	kiss_roll_now = 0.0
	if kiss_amount > 0.001 and kiss_side.length_squared() > 1e-8 and mouth_local.is_finite() and _head >= 0:
		_kiss_roll(sk, to_sk, w * kiss_amount, delta)
	else:
		_roll_side = NAN
	if mouth_local.is_finite() and _head >= 0:
		posed_mouth = g * (sk.get_bone_global_pose(_head) * mouth_local)
	if lip_local.is_finite() and _head >= 0:
		var head_now := sk.get_bone_global_pose(_head)
		posed_lip = g * (head_now * lip_local)
		var line := posed_lip - g * head_now.origin
		posed_face = line.normalized() if line.length_squared() > 1e-10 else Vector3.ZERO
	for k in 2:
		if _finger[k] >= 0:
			posed_hooves[k] = g * sk.get_bone_global_pose(_finger[k]).origin
		if _hoof[k] >= 0:
			posed_hooves[2 + k] = g * sk.get_bone_global_pose(_hoof[k]).origin


## Her spine moved by `move` (skeleton space), graded down to none at her hips (ROCK_GRADES: spine1, spine2, spine3).
func _rock(sk: Skeleton3D, move: Vector3) -> void:
	for i in _spine.size():
		if _spine[i] >= 0:
			_rock_poses[i] = sk.get_bone_global_pose(_spine[i])
	for i in _spine.size():
		if _spine[i] >= 0:
			var pose := _rock_poses[i]
			pose.origin += move * float(ROCK_GRADES[i])
			sk.set_bone_global_pose(_spine[i], pose)


## One hind leg opened (A): the whole leg turned out at the hip about her long line, then the gaskin and the cannon bent
## toward his barrel's line (b0 to b1, skeleton space).
func _open_leg(sk: Skeleton3D, k: int, hips: Vector3, long: Vector3, b0: Vector3, b1: Vector3, w: float) -> void:
	if _femur[k] < 0 or _lower[k] < 0 or _tarsal[k] < 0 or _hoof[k] < 0:
		return
	var hip := sk.get_bone_global_pose(_femur[k]).origin
	var hock := sk.get_bone_global_pose(_tarsal[k]).origin
	# Out from her midline: of the two turns about her long line, the one that takes the hock further from it.
	var mid_off := (hock - hips) - long * (hock - hips).dot(long)
	var plus := Basis(long, spread_angle) * (hock - hip) + hip - hips
	var minus := Basis(long, -spread_angle) * (hock - hip) + hip - hips
	var out_plus := (plus - long * plus.dot(long)).length()
	var out_minus := (minus - long * minus.dot(long)).length()
	var sign := 1.0 if out_plus >= out_minus else -1.0
	if mid_off.length_squared() < 1e-10:
		return
	_turn_about(sk, _femur[k], long, sign * spread_angle * w)
	# Back toward him: of the two turns about her lateral line through the hip, the one that takes the hock toward her tail.
	var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
	var lateral := long.cross(up)
	if lateral.length_squared() > 1e-10:
		lateral = lateral.normalized()
		var hock2 := sk.get_bone_global_pose(_tarsal[k]).origin
		var back_plus := (Basis(lateral, swing_back) * (hock2 - hip)).dot(long)
		var back_minus := (Basis(lateral, -swing_back) * (hock2 - hip)).dot(long)
		_turn_about(sk, _femur[k], lateral, (swing_back if back_plus < back_minus else -swing_back) * w)
	if not b0.is_finite() or not b1.is_finite():
		return
	# Her lower leg round his barrel: the hoof to its place on his flank, the hock bending as it does now.
	var s_inv := 1.0 / maxf(sk.global_transform.basis.get_scale().x, 1e-4)
	var flank := b0.lerp(b1, FLANK_ALONG)
	var hip_now := sk.get_bone_global_pose(_femur[k]).origin
	var out_dir := hip_now - flank
	var up_sk := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
	out_dir -= up_sk * out_dir.dot(up_sk)
	# Across his barrel's line only: her hip lies ahead of the flank point, and taken whole the "out" would run along his
	# back (her hoof would rest on his withers near his midline, not on his flank).
	var along_b := b1 - b0
	along_b -= up_sk * along_b.dot(up_sk)
	if along_b.length_squared() > 1e-10:
		along_b = along_b.normalized()
		out_dir -= along_b * out_dir.dot(along_b)
	if out_dir.length_squared() < 1e-10:
		return
	var goal := flank + out_dir.normalized() * FLANK_OUT * s_inv + up_sk * FLANK_UP * s_inv
	var hoof_now := sk.get_bone_global_pose(_hoof[k]).origin
	_two_bone(sk, _lower[k], _tarsal[k], _hoof[k], hoof_now.lerp(goal, w))


## One foreleg up round his neck (B): the knee to the cannon's length short of the hoof's place (the nearer of his two
## shoulders), back along the line to her shoulder; then the cannon laid onto the place.
func _foreleg(sk: Skeleton3D, k: int, to_sk: Transform3D, w: float) -> void:
	if _arm[k] < 0 or _fore[k] < 0 or _wrist[k] < 0 or _finger[k] < 0:
		return
	var shoulder := sk.get_bone_global_pose(_arm[k]).origin
	var place := Vector3.INF
	var best := INF
	for s: Vector3 in shoulders:
		if not s.is_finite():
			continue
		var p := to_sk * s
		var d := p.distance_squared_to(shoulder)
		if d < best:
			best = d
			place = p
	if not place.is_finite():
		return
	var wrist := sk.get_bone_global_pose(_wrist[k]).origin
	var tip := sk.get_bone_global_pose(_finger[k]).origin
	var cannon := wrist.distance_to(tip)
	var up_sk := (to_sk.basis * Vector3.UP).normalized()
	var s_inv := 1.0 / maxf(sk.global_transform.basis.get_scale().x, 1e-4)
	var clear := maxf(kiss_share, REST_CLEAR)
	kiss_slide[k] = 0.0
	if clear > 0.001 and barrel[0].is_finite() and barrel[1].is_finite():
		# Slid back along his body (his hips to his neck's base, level) until her foreleg is open to KISS_EXTEND.
		var leg := shoulder.distance_to(sk.get_bone_global_pose(_fore[k]).origin) + sk.get_bone_global_pose(_fore[k]).origin.distance_to(wrist) + cannon
		var ahead := to_sk.basis * (barrel[1] - barrel[0])
		ahead -= up_sk * ahead.dot(up_sk)
		var v := shoulder - place
		var open_len := KISS_EXTEND * leg
		if ahead.length_squared() > 1e-10 and v.length() < open_len:
			ahead = ahead.normalized()
			var b := v.dot(ahead)
			var t := minf(-b + sqrt(maxf(b * b - v.length_squared() + open_len * open_len, 0.0)), KISS_SLIDE_MOST * s_inv) * clear
			place -= ahead * t
			kiss_slide[k] = t / s_inv
	var back := shoulder - place
	if back.length_squared() < 1e-10:
		return
	var knee_goal := place + back.normalized() * cannon
	# The elbow out to her side of him (round the outside of his chest), not under him.
	var outward := shoulder - sk.get_bone_global_pose(_hips).origin
	var long := sk.get_bone_global_pose(_neck).origin - sk.get_bone_global_pose(_hips).origin
	outward = outward - long.normalized() * outward.dot(long.normalized()) if long.length_squared() > 1e-8 else outward
	if clear > 0.001:
		# Out to her side and down, below the mouths (with F, and at rest REST_CLEAR of it).
		var flat := outward - up_sk * outward.dot(up_sk)
		if flat.length_squared() > 1e-10 and outward.length_squared() > 1e-10:
			var low := (flat.normalized() - up_sk * KISS_ELBOW_DOWN).normalized()
			outward = outward.normalized().lerp(low, clear)
	_two_bone(sk, _arm[k], _fore[k], _wrist[k], wrist.lerp(knee_goal, w), outward)
	var at := sk.get_bone_global_pose(_wrist[k]).origin
	var now := sk.get_bone_global_pose(_finger[k]).origin - at
	var want := place - at
	if now.length_squared() > 1e-10 and want.length_squared() > 1e-10:
		_turn_free(sk, _wrist[k], now.normalized(), now.normalized().slerp(want.normalized(), w).normalized())
	fore_miss[k] = (sk.global_transform.basis.get_scale().x) * (sk.get_bone_global_pose(_finger[k]).origin).distance_to(place)


## Her mouth brought toward `goal` (skeleton space): her lower then upper neck, then a little her head, each turned the
## shortest way toward it in bounded steps, `amount` 0 to 1 of the way.
func _reach_up(sk: Skeleton3D, goal: Vector3, amount: float) -> void:
	# In her midline plane only: about her lateral axis (her long line across the world's up), so her head lifts toward
	# him without twisting aside.
	var long := sk.get_bone_global_pose(_neck).origin - sk.get_bone_global_pose(_hips).origin
	var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
	var lateral := long.cross(up)
	if lateral.length_squared() < 1e-10:
		return
	lateral = lateral.normalized()
	var spent := [0.0, 0.0]
	for _round in REACH_ROUNDS:
		for j in 2:
			var pair: Array = [[_neck, 1.0], [_neck2, 1.0]][j]
			var bone: int = pair[0]
			var at := sk.get_bone_global_pose(bone).origin
			var mouth := sk.get_bone_global_pose(_head) * mouth_local
			var from := mouth - at
			var to := goal - at
			from -= lateral * from.dot(lateral)
			to -= lateral * to.dot(lateral)
			if from.length_squared() < 1e-8 or to.length_squared() < 1e-8:
				continue
			var step := clampf(from.signed_angle_to(to, lateral), -REACH_STEP, REACH_STEP) * float(pair[1]) * amount
			var most := float(REACH_MOST[j]) * amount
			var next := clampf(float(spent[j]) + step, -most, most)
			step = next - float(spent[j])
			spent[j] = next
			_turn_about(sk, bone, lateral, step)
			_turn_about(sk, _head, lateral, -step * KEEP_FACE)
	reach_miss = (sk.get_bone_global_pose(_head) * mouth_local).distance_to(goal) * sk.global_transform.basis.get_scale().x


## Her head rolled about her poll-to-mouth line (her mouth stays put) to the side away from his skull top's (`kiss_side`).
func _kiss_roll(sk: Skeleton3D, to_sk: Transform3D, amount: float, delta: float) -> void:
	var head_pose := sk.get_bone_global_pose(_head)
	var face := head_pose * mouth_local - head_pose.origin
	if face.length_squared() < 1e-10:
		return
	face = face.normalized()
	var up_sk := (to_sk.basis * Vector3.UP).normalized()
	var top := up_sk - face * up_sk.dot(face)
	if top.length_squared() < 1e-8:
		return
	top = top.normalized()
	var side := to_sk.basis * kiss_side
	var want := clampf(face.cross(top).dot(side.normalized()) / ROLL_SIDE_BAND, -1.0, 1.0)
	_roll_side = want if is_nan(_roll_side) else move_toward(_roll_side, want, maxf(delta, 0.0) * ROLL_SIDE_RATE)
	var angle := -_roll_side * KISS_ROLL * amount
	_turn_about(sk, _head, face, angle)
	kiss_roll_now = angle


static func _nearest_on(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-10), 0.0, 1.0)
	return a + ab * t


## Two bones (upper, lower) turned so the end joint reaches `goal` (or as near as their lengths allow), the middle joint on
## the side it bends to now; skeleton space, free turns.
func _two_bone(sk: Skeleton3D, upper: int, lower: int, end: int, goal: Vector3, prefer := Vector3.ZERO) -> void:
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
	var side := prefer - u * prefer.dot(u) if prefer.length_squared() > 1e-10 else (b - a) - u * (b - a).dot(u)
	if side.length_squared() < 1e-10:
		side = (b - a) - u * (b - a).dot(u)
	if side.length_squared() < 1e-10:
		side = (c - b) - u * (c - b).dot(u)
	if side.length_squared() < 1e-10:
		return
	side = side.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + (u * cos_a + side * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))) * l1
	_turn_free(sk, upper, (b - a).normalized(), (knee - a).normalized())
	var b2 := sk.get_bone_global_pose(lower).origin
	var c2 := sk.get_bone_global_pose(end).origin
	if (c2 - b2).length_squared() > 1e-10:
		_turn_free(sk, lower, (c2 - b2).normalized(), (a + u * d - b2).normalized())


func _turn_free(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.dot(to) > 0.999999 or from.dot(to) < -0.999:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from, to)) * pose.basis
	sk.set_bone_global_pose(bone, pose)


func _turn_about(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 1e-6:
		return
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	sk.set_bone_global_pose(bone, pose)
