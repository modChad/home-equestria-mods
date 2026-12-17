extends SkeletonModifier3D
## Lively Manes and Tails: the mane's own springs (modChad). The same kind of hair model as the
## tail's (tail_layer.gd), applied to strips of mane rooted along her neck:
##
## Each strip is a short chain of joints on the mane skeleton (chains.gd builds it): its root rides
## her neck where that hair grows (a blend of the hair skeleton's mChest / mNeck / mHead by where on
## the crest it sits), so the hair bends where it grows, not from a point up by her crown. Every
## other joint is a soft spring back to the modelled shape, pushed by what her neck does:
## - her neck speeding up, slowing down or bobbing (the hair lags, then overshoots: the bounce);
## - her neck turning (the hair swings the other way, like the tail's whip);
## - the air as she moves (the hair streams back at a gallop);
## - a stride bob while she walks, trots or gallops (2.6 Hz, as the tail's trot), since her head in
##   game moves smoothly and would hardly push the springs on its own.
## Each joint's turn is held inside a limit, so a lock can never fold over. Stepped at 240 Hz, in
## the game's physics frames (as the tail layer is).

## Per joint along a strip (1 = the first that moves; the root stretch stays put): spring (1/s²),
## damping (1/s), limit (degrees). 2026-12-17 (user: subtle movement; matched to Milky Way's
## mane_springs.gd): the first joint at her scalp is stiff and turns at most 8°, the rest together
## at most ~66° root to tip (was 30/35/40/40°: the bends stacked and the ends whipped).
const STIFF := [0.0, 80.0, 52.0, 37.0, 27.0, 20.0, 16.0]
const DAMP := [0.0, 6.5, 5.5, 5.0, 4.5, 4.5, 4.5]
const LIMIT := [0.0, 8.0, 18.0, 20.0, 20.0, 20.0, 20.0]
## How hard each push turns the hair (tuned headless and in renders).
const LINEAR := 1.2      # her neck's acceleration, m/s² -> rad/s² per m of hair
const WIND := 4.0        # air: speed² -> rad/s²
const SPIN := 0.8        # her neck's angular acceleration
## Stride bob (m of up and down at the neck): walking/trotting and galloping, at 2.6 Hz.
const BOB_TROT := 0.015
const BOB_GALLOP := 0.008
const BOB_HZ := 2.6
## (Halved 2026-12-17 for subtler movement: bob 3 → 1.5 cm, rock 7/4 → 3.5/2.5°, sway 4 → 2°.)
## Stride rock (degrees): her neck rocks with each stride (as the tail's trot pitches the dock); the
## hair, hanging, only swings when its roots rock, not when they move straight up and down. Pitch
## (fore and aft) at the stride rate, a sway side to side at half of it.
const ROCK_TROT := 3.5
const ROCK_GALLOP := 2.5
const SWAY_TROT := 2.0
const SUBSTEP := 1.0 / 240.0
## A jump faster than this (m/s) is a teleport: start again.
const JUMP := 25.0

var hair: Skeleton3D
## Per strip: {bones: PackedInt32Array, b0, b1, f (hair bones and blend), rest_root: Transform3D,
## build_inv: Transform3D, offsets: Array[Vector3] (rest local of each bone), dirs: Array[Vector3]}
var strips: Array = []
var stiff_scale := 1.0
var damp_scale := 1.0
var wind_scale := 1.0
var size := 1.0

var _theta: Array = []   # per strip: Array[Vector3] local rotation vectors
var _omega: Array = []
var _prev_pos: Array = []
var _prev_vel: Array = []
var _prev_rot: Array = []
var _prev_spin: Array = []
var _phase := 0.0
var _phase2 := 0.0
var _fresh := true


func setup(hair_skeleton: Skeleton3D, list: Array) -> void:
	hair = hair_skeleton
	strips = list
	reset()


func reset() -> void:
	_theta.clear(); _omega.clear(); _prev_pos.clear(); _prev_vel.clear(); _prev_rot.clear(); _prev_spin.clear()
	for s: Dictionary in strips:
		var n := (s.bones as PackedInt32Array).size()
		var t: Array[Vector3] = []; var o: Array[Vector3] = []
		for k in n: t.append(Vector3.ZERO); o.append(Vector3.ZERO)
		_theta.append(t); _omega.append(o)
		_prev_pos.append(Vector3.INF); _prev_vel.append(Vector3.ZERO); _prev_rot.append(Quaternion.IDENTITY); _prev_spin.append(Vector3.ZERO)
	_fresh = true


## `mane tune`: stiffness, damping and air as scales of the built-in values.
func tune(stiffness: float, drag: float, wind: float, body: float) -> void:
	stiff_scale = maxf(stiffness, 0.01); damp_scale = maxf(drag, 0.01); wind_scale = maxf(wind, 0.0); size = maxf(body, 0.01)


func _anchor(s: Dictionary) -> Transform3D:
	var t0 := hair.get_bone_global_pose(int(s.b0))
	var t1 := hair.get_bone_global_pose(int(s.b1))
	var blend := t0.interpolate_with(t1, float(s.f)) if int(s.b0) != int(s.b1) else t0
	return blend * (s.build_inv as Transform3D) * (s.rest_root as Transform3D)


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or hair == null or not is_instance_valid(hair) or delta <= 0.0: return
	var steps := clampi(ceili(delta / SUBSTEP), 1, 16)
	var h := delta / steps
	_phase = fmod(_phase + delta * TAU * BOB_HZ, TAU)
	_phase2 = fmod(_phase2 + delta * TAU * BOB_HZ * 0.5, TAU)
	var to_world := sk.global_transform
	for si in strips.size():
		var s: Dictionary = strips[si]
		var bones: PackedInt32Array = s.bones
		var anchor := _anchor(s)
		sk.set_bone_pose(bones[0], anchor)
		# A kept piece (a bun, a hat) stays as modelled on her head (2026-12-17).
		if bool(s.get("keep", false)):
			for k in range(1, bones.size()): sk.set_bone_pose_rotation(bones[k], Quaternion.IDENTITY)
			continue
		# This strip's own scales (chains.gd pieces rules): stiffness (damping keeps its ratio),
		# how far it may bend, how hard her moves push it.
		var ks := float(s.get("stiff", 1.0)); var ls := float(s.get("limit", 1.0)); var ps := float(s.get("push", 1.0))
		# Joints under a hat (chains.gd _refresh_hats) hold still; the first below the brim swings half as far.
		var hold := int(s.get("hold", 0))
		var world := to_world * anchor
		var pos := world.origin / size
		var rot := world.basis.get_rotation_quaternion()
		var vel := Vector3.ZERO; var acc := Vector3.ZERO; var spin := Vector3.ZERO; var spin_acc := Vector3.ZERO
		var last: Vector3 = _prev_pos[si]
		if last.is_finite() and not _fresh:
			vel = (pos - last) / delta
			if vel.length() > JUMP:
				vel = Vector3.ZERO; reset_strip(si)
			else:
				acc = (vel - (_prev_vel[si] as Vector3)) / delta
				var dq := rot * (_prev_rot[si] as Quaternion).inverse()
				if dq.w < 0.0: dq = -dq
				spin = dq.get_axis() * dq.get_angle() / delta if dq.get_angle() > 0.00001 else Vector3.ZERO
				spin_acc = (spin - (_prev_spin[si] as Vector3)) / delta
		_prev_pos[si] = pos; _prev_vel[si] = vel; _prev_rot[si] = rot; _prev_spin[si] = spin
		acc = acc.limit_length(60.0); spin_acc = spin_acc.limit_length(200.0)
		# Stride bob, by her speed over the ground.
		var ground := Vector2(vel.x, vel.z).length()
		var bob := BOB_TROT * smoothstep(0.3, 1.8, ground) + BOB_GALLOP * smoothstep(3.0, 4.5, ground)
		var w := TAU * BOB_HZ
		acc += Vector3.UP * (-bob * w * w * sin(_phase))
		var trot := smoothstep(0.3, 1.8, ground); var gallop := smoothstep(3.0, 4.5, ground)
		var rock := deg_to_rad(ROCK_TROT * trot * (1.0 - gallop) + ROCK_GALLOP * gallop)
		var sway := deg_to_rad(SWAY_TROT * trot * (1.0 - gallop))
		var w2 := w * 0.5
		var rock_acc := to_world.basis.x.normalized() * (rock * w * w * sin(_phase)) + to_world.basis.y.normalized() * (sway * w2 * w2 * sin(_phase2))
		var theta: Array = _theta[si]
		var omega: Array = _omega[si]
		var offsets: Array = s.offsets
		var dirs: Array = s.dirs
		for step in steps:
			var parent_rot := rot
			for k in range(1, bones.size()):
				if k <= hold:
					theta[k] = Vector3.ZERO; omega[k] = Vector3.ZERO
					continue
				var local_q := _q(theta[k])
				var bone_rot := parent_rot * local_q
				var u: Vector3 = (bone_rot * (dirs[k] as Vector3)).normalized()
				# The strip's hair length (as Milky Way's per-bone hair length), not the joint's own
				# segment: short manes have 3 cm segments and were pushed far harder (2026-12-17).
				var length: float = clampf(float(s.get("far", 0.2)), 0.04, 0.4)
				var a := Vector3.ZERO
				a += LINEAR * u.cross(-acc) / maxf(length, 0.03) * 0.1
				a += WIND * wind_scale * u.cross(-vel * vel.length()) * 0.1
				a += -SPIN * (spin_acc + rock_acc)
				a *= ps
				var a_local := parent_rot.inverse() * a
				var kk := float(STIFF[mini(k, STIFF.size() - 1)]) * stiff_scale * ks
				var cc := float(DAMP[mini(k, DAMP.size() - 1)]) * damp_scale * sqrt(ks)
				a_local += -kk * (theta[k] as Vector3) - cc * (omega[k] as Vector3)
				omega[k] = (omega[k] as Vector3) + a_local * h
				var th: Vector3 = (theta[k] as Vector3) + (omega[k] as Vector3) * h
				var lim := deg_to_rad(float(LIMIT[mini(k, LIMIT.size() - 1)]) * ls * (0.5 if hold > 0 and k == hold + 1 else 1.0))
				if th.length() > lim:
					th = th.normalized() * lim
					omega[k] = (omega[k] as Vector3) * 0.5
				theta[k] = th
				parent_rot = parent_rot * _q(theta[k])
		for k in range(1, bones.size()):
			sk.set_bone_pose_rotation(bones[k], _q(theta[k]))
	_fresh = false


func reset_strip(si: int) -> void:
	var theta: Array = _theta[si]; var omega: Array = _omega[si]
	for k in theta.size(): theta[k] = Vector3.ZERO; omega[k] = Vector3.ZERO


static func _q(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.000001 else Quaternion.IDENTITY
