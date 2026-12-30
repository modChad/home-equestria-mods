extends SkeletonModifier3D
## Milky Way's mane springs (modChad): the hair model of Lively Manes and Tails' mane_rig.gd, on
## her own lock bones. Her hair (hair/milky_way_hair_v2.scn) already has a bone per lock under
## mHead (mwMane1a-c, 2a-b, 3a-b, 4a-b, mwBack1, mwBack2, mwBack3a-d), so no strip rig is built:
## each of those bones is a soft spring back to its modelled turn, pushed by what her head does:
## - her head speeding up, slowing down or bobbing (the hair lags, then overshoots);
## - her head turning (the hair swings the other way);
## - the air as she moves (it streams back at a gallop);
## - a stride bob and rock while she walks, trots or gallops (her head in game moves smoothly).
## Each bone's turn is held inside a limit so a lock can't fold over. Stepped at 240 Hz.
## The first bone of a lock (at her scalp) is stiff and barely turns; the hair moves further out.
## The game's merged near hair keeps the rig's bones and weights, so it moves with them.

## By depth under mHead (1 = at the scalp): spring (1/s²), damping (1/s), limit (degrees).
const STIFF := [0.0, 80.0, 52.0, 37.0, 27.0]
const DAMP := [0.0, 6.5, 5.5, 5.0, 4.5]
const LIMIT := [0.0, 8.0, 25.0, 32.0, 38.0]
const LINEAR := 1.2      # her head's acceleration, m/s² -> rad/s² per m of hair
const WIND := 4.0        # air: speed² -> rad/s²
const SPIN := 0.8        # her head's angular acceleration
const BOB_TROT := 0.03   # stride bob (m), walking/trotting and galloping, at BOB_HZ
const BOB_GALLOP := 0.008
const BOB_HZ := 2.6
const ROCK_TROT := 7.0   # stride rock (degrees): fore and aft at the stride rate, a sway at half of it
const ROCK_GALLOP := 4.0
const SWAY_TROT := 4.0
const SUBSTEP := 1.0 / 240.0
const MAX_SUBSTEPS := 8
const JUMP := 25.0       # m/s: faster is a teleport, start again
const PREFIX := "mw"
const HEAD := "mHead"

var size := 1.0          # her body scale
var _head := -1
var _bones := PackedInt32Array()      # parents before children
var _parent := PackedInt32Array()     # index into _bones, -1 = mHead
var _depth := PackedInt32Array()
var _rest: Array[Quaternion] = []
var _dir: Array[Vector3] = []         # toward the bone's hair, in its parent's frame
var _len := PackedFloat32Array()
var _theta: Array[Vector3] = []
var _omega: Array[Vector3] = []
var _world: Array[Quaternion] = []
var _prev_pos := Vector3.INF
var _prev_vel := Vector3.ZERO
var _prev_rot := Quaternion.IDENTITY
var _prev_spin := Vector3.ZERO
var _phase := 0.0
var _phase2 := 0.0
var _fresh := true


## Reads her lock bones off the skeleton this node sits on; `mane` (her mane's rig mesh) tells
## where each bone's hair lies. False when she has no such bones.
func setup(mane: MeshInstance3D) -> bool:
	var sk := get_skeleton()
	if sk == null: return false
	_head = sk.find_bone(HEAD)
	if _head < 0: return false
	_bones.clear(); _parent.clear(); _depth.clear(); _rest.clear(); _dir.clear(); _len.resize(0)
	var slot := {}
	var open: Array = [[_head, -1, 0]]
	while not open.is_empty():
		var at: Array = open.pop_front()
		for child in sk.get_bone_children(int(at[0])):
			if not sk.get_bone_name(child).begins_with(PREFIX): continue
			slot[child] = _bones.size()
			_bones.append(child); _parent.append(int(at[1])); _depth.append(int(at[2]) + 1)
			_rest.append(sk.get_bone_rest(child).basis.get_rotation_quaternion())
			open.append([child, _bones.size() - 1, int(at[2]) + 1])
	if _bones.is_empty(): return false
	var centre := _centres(sk, mane, slot)
	for i in _bones.size():
		var b := _bones[i]
		var origin := sk.get_bone_global_rest(b).origin
		var kids := sk.get_bone_children(b)
		var to: Vector3 = (centre[i] as Vector3) - origin if centre[i] != null else Vector3.ZERO
		if to.length() < 0.01 and not kids.is_empty(): to = sk.get_bone_global_rest(kids[0]).origin - origin
		if to.length() < 0.01: to = origin - sk.get_bone_global_rest(sk.get_bone_parent(b)).origin
		if to.length() < 0.01: to = Vector3.DOWN * 0.05
		var frame := sk.get_bone_global_rest(sk.get_bone_parent(b)).basis.get_rotation_quaternion()
		_dir.append((frame.inverse() * to).normalized())
		_len.append(clampf(to.length() * 2.0, 0.04, 0.4))
	reset()
	return true


## The middle of the hair each bone carries (hair-skeleton rest space), or null.
func _centres(sk: Skeleton3D, mane: MeshInstance3D, slot: Dictionary) -> Array:
	var sum: Array = []; var total := PackedFloat32Array()
	for i in _bones.size(): sum.append(Vector3.ZERO); total.append(0.0)
	if mane != null and mane.mesh != null:
		var skin := mane.skin
		for s in mane.mesh.get_surface_count():
			var arrays := mane.mesh.surface_get_arrays(s)
			if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null: continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if verts.is_empty(): continue
			var stride: int = bones.size() / verts.size()
			for v in verts.size():
				for k in stride:
					var w: float = weights[v * stride + k]
					if w <= 0.0: continue
					var bind: int = bones[v * stride + k]
					var bone := bind
					if skin != null and bind < skin.get_bind_count():
						var named := str(skin.get_bind_name(bind))
						bone = sk.find_bone(named) if not named.is_empty() else skin.get_bind_bone(bind)
					if not slot.has(bone): continue
					var i: int = slot[bone]
					sum[i] = (sum[i] as Vector3) + verts[v] * w
					total[i] += w
	var out: Array = []
	for i in _bones.size(): out.append((sum[i] as Vector3) / total[i] if total[i] > 0.5 else null)
	return out


func reset() -> void:
	_theta.clear(); _omega.clear(); _world.clear()
	for i in _bones.size():
		_theta.append(Vector3.ZERO); _omega.append(Vector3.ZERO); _world.append(Quaternion.IDENTITY)
	_prev_pos = Vector3.INF; _prev_vel = Vector3.ZERO; _prev_spin = Vector3.ZERO
	_fresh = true


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _bones.is_empty() or delta <= 0.0: return
	delta = minf(delta, 0.1)
	var steps := clampi(ceili(delta / SUBSTEP), 1, MAX_SUBSTEPS)
	var h := delta / steps
	_phase = fmod(_phase + delta * TAU * BOB_HZ, TAU)
	_phase2 = fmod(_phase2 + delta * TAU * BOB_HZ * 0.5, TAU)
	var to_world := sk.global_transform
	var head := to_world * sk.get_bone_global_pose(_head)
	var pos := head.origin / size
	var rot := head.basis.get_rotation_quaternion()
	var vel := Vector3.ZERO; var acc := Vector3.ZERO; var spin := Vector3.ZERO; var spin_acc := Vector3.ZERO
	if _prev_pos.is_finite() and not _fresh:
		vel = (pos - _prev_pos) / delta
		if vel.length() > JUMP:
			vel = Vector3.ZERO
			for i in _bones.size(): _theta[i] = Vector3.ZERO; _omega[i] = Vector3.ZERO
		else:
			acc = (vel - _prev_vel) / delta
			var dq := rot * _prev_rot.inverse()
			if dq.w < 0.0: dq = -dq
			spin = dq.get_axis() * dq.get_angle() / delta if dq.get_angle() > 0.00001 else Vector3.ZERO
			spin_acc = (spin - _prev_spin) / delta
	_prev_pos = pos; _prev_vel = vel; _prev_rot = rot; _prev_spin = spin
	_fresh = false
	acc = acc.limit_length(60.0); spin_acc = spin_acc.limit_length(200.0)
	var ground := Vector2(vel.x, vel.z).length()
	var trot := smoothstep(0.3, 1.8, ground); var gallop := smoothstep(3.0, 4.5, ground)
	var w := TAU * BOB_HZ
	acc += Vector3.UP * (-(BOB_TROT * trot + BOB_GALLOP * gallop) * w * w * sin(_phase))
	var rock := deg_to_rad(ROCK_TROT * trot * (1.0 - gallop) + ROCK_GALLOP * gallop)
	var sway := deg_to_rad(SWAY_TROT * trot * (1.0 - gallop))
	var w2 := w * 0.5
	var turn := spin_acc + to_world.basis.x.normalized() * (rock * w * w * sin(_phase)) + to_world.basis.y.normalized() * (sway * w2 * w2 * sin(_phase2))
	var air := -vel * vel.length()
	for step in steps:
		for i in _bones.size():
			var frame: Quaternion = rot if _parent[i] < 0 else _world[_parent[i]]
			var u: Vector3 = frame * (_q(_theta[i]) * _dir[i])
			var a := LINEAR * u.cross(-acc) / maxf(_len[i], 0.03) * 0.1
			a += WIND * u.cross(air) * 0.1
			a += -SPIN * turn
			var d := mini(_depth[i], STIFF.size() - 1)
			var a_local: Vector3 = frame.inverse() * a - float(STIFF[d]) * _theta[i] - float(DAMP[d]) * _omega[i]
			_omega[i] += a_local * h
			var th := _theta[i] + _omega[i] * h
			var lim := deg_to_rad(float(LIMIT[d]))
			if th.length() > lim:
				th = th.normalized() * lim
				_omega[i] *= 0.5
			_theta[i] = th
			_world[i] = frame * _q(th) * _rest[i]
	for i in _bones.size():
		sk.set_bone_pose_rotation(_bones[i], _q(_theta[i]) * _rest[i])


static func _q(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.000001 else Quaternion.IDENTITY
