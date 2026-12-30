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
## Flowing strands: strip index -> {x, v, t: joints' places, speeds and rest places (world)}
var _strands: Dictionary = {}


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
	_strands.clear()
	_fresh = true


## `mane tune`: stiffness, damping and air as scales of the built-in values.
func tune(stiffness: float, drag: float, wind: float, body: float) -> void:
	stiff_scale = maxf(stiffness, 0.01); damp_scale = maxf(drag, 0.01); wind_scale = maxf(wind, 0.0); size = maxf(body, 0.01)


func _anchor(s: Dictionary) -> Transform3D:
	var t0 := hair.get_bone_global_pose(int(s.b0))
	var t1 := hair.get_bone_global_pose(int(s.b1))
	var blend := t0.interpolate_with(t1, float(s.f)) if int(s.b0) != int(s.b1) else t0
	return blend * (s.build_inv as Transform3D) * (s.rest_root as Transform3D)


## A long lock as one hanging strand (2026-12-29). It is a line of stretches of fixed length from her
## crown to the tip, and each stretch only ever turns: smoothly, toward the way it hangs at her speed
## (as modelled standing, streaming back at a run). The crown answers at once, the tip slowly, so a
## head turn, a start or a stop runs down the hair, and the quick bob of her stride dies out on the way.
const FLOW_FIRM := 22.0    # rad/s at the crown
const FLOW_SOFT := 5.0     # rad/s at the tip
const FLOW_DAMP := 0.85    # share of critical damping: settles with one soft swing
const FLOW_STEP := 1.0 / 120.0
## How far back it streams (against how it hangs): none below the first speed, all at the second (m/s).
const FLOW_STREAM := 1.9
const FLOW_FROM := 0.6
const FLOW_FULL := 4.0
const FLOW_ASIDE := 0.3    # and out to the side it hangs on, off her back
const FLOW_FALL := 0.4     # split manes: and down, so a high ponytail streams along her back, not over it
const FLOW_RIPPLE := 0.16  # a slow wave down the streaming hair
const FLOW_RIPPLE_HZ := 0.9
const FLOW_SWAY := 0.05    # and a sway as she walks
const FLOW_THROW := 0.07   # starting and stopping (per m/s²)
func _flow(sk: Skeleton3D, s: Dictionary, si: int, to_world: Transform3D, delta: float) -> void:
	var bones: PackedInt32Array = s.bones
	var n := bones.size()
	var hold := int(s.get("hold", 0))
	var joints: Array = s.joints
	# How her head, neck and chest hold each joint now, and which way each stretch would hang.
	var goal: Array[Vector3] = []; var turned: Array[Quaternion] = []; var scales: Array[Vector3] = []
	for k in n:
		var g := _frame(s, k)
		goal.append(g.origin); turned.append(g.basis.orthonormalized().orthonormalized().get_rotation_quaternion().normalized()); scales.append(g.basis.get_scale())
	var hang: Array[Vector3] = []; var length: Array[float] = []
	for k in n - 1:
		var d := goal[k + 1] - goal[k]
		length.append(d.length()); hang.append(d.normalized() if d.length() > 0.0001 else Vector3.DOWN)
	var here := to_world.origin; var facing := to_world.basis.orthonormalized()
	var st: Dictionary = _strands.get(si, {})
	if not st.is_empty() and here.distance_to(st.at) / delta > JUMP * size: st = {}
	if st.is_empty():
		var still: Array[Vector3] = []
		for k in n - 1: still.append(Vector3.ZERO)
		st = {"d": hang.duplicate(), "w": still, "q": turned.duplicate(), "at": here, "facing": facing, "pace": Vector3.ZERO, "throw": Vector3.ZERO, "r": 0.0}
		_strands[si] = st
	# Her travel over the ground (the pony's, not her bobbing head's), smoothed; in this skeleton's space.
	var was: Vector3 = st.pace
	st.pace = was.lerp((here - (st.at as Vector3)) / delta / size, 1.0 - exp(-delta * 6.0))
	var jolt := ((st.pace as Vector3) - was) / delta
	st.throw = (st.throw as Vector3).lerp(jolt.limit_length(10.0), 1.0 - exp(-delta * 8.0))
	var into := facing.inverse()
	var turn_by := (into * (st.facing as Basis)).get_rotation_quaternion()   # what she turned away from under the hair
	st.at = here; st.facing = facing
	st.r = fmod(float(st.r) + delta, 1000.0)
	var travel: Vector3 = into * (st.pace as Vector3); var speed := travel.length()
	var back := -travel / speed if speed > 0.05 else Vector3.ZERO
	var up := into * Vector3.UP
	var chest := hair.get_bone_global_pose(int(s.chest)).origin
	var head := hair.get_bone_global_pose(int(s.head))
	var pelvis := hair.get_bone_global_pose(int(s.pelvis)).origin if int(s.pelvis) >= 0 else chest
	var rump := pelvis + (pelvis - chest).normalized() * 0.12
	var across := (chest - pelvis).cross(up).normalized()
	# Split manes carry how loose each stretch is, how much it streams and which side it hangs on
	# (chains.gd _loosen); Fluttershy's two long locks go by their length alone.
	var split := s.has("loose")
	var own := signf(across.x * float(s.side)) if split else signf((goal[n - 2] - chest).dot(across))
	var out := own * (smoothstep(0.02, 0.1, absf(float(s.side))) if split else 1.0)
	var quick := float(s.get("quick", 1.0))
	var stream := smoothstep(FLOW_FROM, FLOW_FULL, speed) * wind_scale * float(s.get("air", 1.0))
	var walk := smoothstep(0.08, 0.4, speed) * (1.0 - 0.6 * stream)
	var thrown: Vector3 = into * (st.throw as Vector3)
	var dirs: Array[Vector3] = st.d; var rate: Array[Vector3] = st.w; var qs: Array[Quaternion] = st.q
	var aim: Array[Vector3] = []
	for k in n - 1:
		var down := float(k + 1) / (n - 1)
		var free: float = (s.loose as PackedFloat32Array)[k] if split else smoothstep(0.08, 0.7, down)
		var wave := sin(TAU * FLOW_RIPPLE_HZ * float(st.r) - down * 4.0 + si * 1.7)
		var wave2 := sin(TAU * FLOW_RIPPLE_HZ * 1.37 * float(st.r) - down * 5.0 + si)
		var to: Vector3 = hang[k] + (back * FLOW_STREAM + across * (out * FLOW_ASIDE)) * (stream * free)
		if split: to -= up * (FLOW_FALL * stream * free)
		to += (across * wave + up * (0.7 * wave2)) * (FLOW_RIPPLE * stream * 2.0 * free)
		to += (across * sin(_phase2 - down * 2.0) + back * (0.6 * sin(_phase - down * 2.0))) * (FLOW_SWAY * walk * free)
		to -= thrown * (FLOW_THROW * free * float(s.get("give", 1.0)))
		aim.append(to.normalized() if to.length() > 0.01 else hang[k])
	var steps := clampi(ceili(delta / FLOW_STEP), 1, 8)
	var h := delta / steps
	for k in n - 1:
		var down := float(k + 1) / (n - 1)
		if k < hold: dirs[k] = hang[k]; rate[k] = Vector3.ZERO; continue
		# The hair stays where it was in the world as she turns under it, then follows.
		var give: float = minf((s.loose as PackedFloat32Array)[k], down) * float(s.give) if split else down
		dirs[k] = Quaternion.IDENTITY.slerp(turn_by, give) * dirs[k]
		var w := lerpf(FLOW_FIRM, FLOW_SOFT * quick, pow(give, 0.6)) * sqrt(stiff_scale * float(s.get("stiff", 1.0)))
		for step in steps:
			rate[k] += ((aim[k] - dirs[k]) * (w * w) - rate[k] * (2.0 * FLOW_DAMP * damp_scale * w)) * h
			var next := (dirs[k] + rate[k] * h).normalized()
			if next.is_finite() and next.length() > 0.5: dirs[k] = next
	for k in n:
		var w := lerpf(FLOW_FIRM, FLOW_SOFT, pow(float(k) / (n - 1), 0.6))
		qs[k] = turned[k] if k <= hold else qs[k].slerp(turned[k], 1.0 - exp(-delta * w)).normalized()
	# Laid out from her crown, eased off her head, neck and barrel (never fed back into the motion).
	var x: Array[Vector3] = [goal[0]]
	var near := 0.85 if split else 0.97   # hair modelled against her may press in a little rather than crumple
	var skull := head * (s.get("skull", Vector3.ZERO) as Vector3)
	for k in range(1, n):
		var p := x[k - 1] + dirs[k - 1] * length[k - 1]
		if k > hold:
			var clear: Vector3 = (s.clear as Array)[k]
			for again in 2:
				p = _ease_out(p, chest, head.origin, clear.x * near)
				p = _ease_out(p, skull, skull + up * 0.001, clear.z * near)
				p = _ease_out(p, rump, chest, clear.y * near) if split and (s.beside as PackedByteArray)[k] == 0 else _ease_aside(p, rump, chest, clear.y, across * own, up)
				var d := p - x[k - 1]
				if d.length() > 0.0001: p = x[k - 1] + d.normalized() * length[k - 1]
		x.append(p)
	# Each bone turns with its stretch of the strand.
	var bend := Quaternion.IDENTITY
	var prev := Transform3D.IDENTITY
	for k in n:
		if k < n - 1:
			var modelled: Vector3 = (joints[k + 1] as Vector3) - (joints[k] as Vector3)
			var rest := qs[k] * modelled.normalized(); var dir := (x[k + 1] - x[k]).normalized()
			if modelled.length() > 0.0001 and rest.dot(dir) > -0.999: bend = Quaternion(rest, dir)
		var g := Transform3D(Basis((bend * qs[k]).normalized()).scaled_local(scales[k]), x[k])
		var l := prev.affine_inverse() * g if k > 0 else g
		var r := l.basis.orthonormalized().orthonormalized().get_rotation_quaternion().normalized()
		var z := l.basis.get_scale()
		_put(sk, bones[k], l.origin, r, z)
		prev = prev * Transform3D(Basis(r).scaled_local(z), l.origin)


## Out of a round shape (straight away from its middle line).
static func _ease_out(p: Vector3, a: Vector3, b: Vector3, reach: float) -> Vector3:
	var c := Geometry3D.get_closest_point_to_segment(p, a, b)
	var d := p.distance_to(c)
	return p if d >= reach or d < 0.0001 else c + (p - c) * (reach / d)


## Off her barrel, only ever sideways to the side the hair hangs on.
static func _ease_aside(p: Vector3, a: Vector3, b: Vector3, reach: float, aside: Vector3, up: Vector3) -> Vector3:
	var line := b - a; var t := (p - a).dot(line) / maxf(line.length_squared(), 0.0001)
	if t <= -0.25 or t >= 1.25: return p
	var c := a + line * clampf(t, 0.0, 1.0)
	var end := smoothstep(-0.25, 0.0, t) * (1.0 - smoothstep(1.0, 1.25, t))
	var v := (p - c).dot(up); var r := reach * end
	if absf(v) >= r: return p
	var need := sqrt(r * r - v * v); var side := (p - c).dot(aside)
	return p if side >= need else p + aside * (need - side)


static func _put(sk: Skeleton3D, bone: int, at: Vector3, turn: Quaternion, size_: Vector3) -> void:
	sk.set_bone_pose_position(bone, at); sk.set_bone_pose_rotation(bone, turn); sk.set_bone_pose_scale(bone, size_)


func _frame(s: Dictionary, k: int) -> Transform3D:
	var jb: Array = (s.jb as Array)[k]
	var t0 := hair.get_bone_global_pose(int(jb[0]))
	if int(jb[0]) != int(jb[1]): t0 = t0.interpolate_with(hair.get_bone_global_pose(int(jb[1])), float(jb[2]))
	return t0 * ((s.jrest as Array)[k] as Transform3D)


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
		if bool(s.get("flow", false)) and not bool(s.get("keep", false)):
			_flow(sk, s, si, to_world, delta)
			continue
		var anchor := _anchor(s)
		sk.set_bone_pose(bones[0], anchor)
		# A kept piece (a bun, a hat) stays as modelled on her head (2026-12-17).
		# Each joint's place as her chest, neck and head stand now (chains.gd _ride): the strand
		# twists along its length with a head turn instead of riding its root as one stiff piece.
		# Kept as position, rotation and scale: the game narrows her head (scaled bones), and a joint
		# relative to a scaled one is slightly skewed, which a bone pose can't hold.
		var b_pos: Array[Vector3] = []; var b_rot: Array[Quaternion] = []; var b_scale: Array[Vector3] = []
		var twist := bool(s.get("twist", false))
		if twist:
			b_pos.append(Vector3.ZERO); b_rot.append(Quaternion.IDENTITY); b_scale.append(Vector3.ONE)
			var prev := sk.get_bone_pose(bones[0])
			for k in range(1, bones.size()):
				var l := prev.affine_inverse() * _frame(s, k)
				var r := l.basis.orthonormalized().orthonormalized().get_rotation_quaternion().normalized()
				var z := l.basis.get_scale()
				b_pos.append(l.origin); b_rot.append(r); b_scale.append(z)
				prev = prev * Transform3D(Basis(r).scaled_local(z), l.origin)
		if bool(s.get("keep", false)):
			for k in range(1, bones.size()):
				if twist: _put(sk, bones[k], b_pos[k], b_rot[k], b_scale[k])
				else: sk.set_bone_pose_rotation(bones[k], Quaternion.IDENTITY)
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
			if twist: _put(sk, bones[k], b_pos[k], (b_rot[k] * _q(theta[k])).normalized(), b_scale[k])
			else: sk.set_bone_pose_rotation(bones[k], _q(theta[k]))
	_fresh = false


func reset_strip(si: int) -> void:
	_strands.erase(si)
	var theta: Array = _theta[si]; var omega: Array = _omega[si]
	for k in theta.size(): theta[k] = Vector3.ZERO; omega[k] = Vector3.ZERO


static func _q(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.000001 else Quaternion.IDENTITY
