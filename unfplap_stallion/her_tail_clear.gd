extends SkeletonModifier3D
## Her tail clear of him in the stallion mount (mount.gd; a long tail can come up through his chest): the last modifier
## on the skeleton that carries her visible tail (the devkit hair rig's mTail1 to mTail6, or a fitted body's pony_tail_01
## to pony_tail_05), after the game's tail motion and unfplap's tail pose, whose swing aside, rock and flick still play.
## His torso, forelegs and hind legs are capsules on his bones (fitted on the game 0.3.2 stallion body's bind pose), read
## after his own modifiers in his skeleton's update. From the root out, each tail joint's segment end (and its middle)
## that comes nearer a capsule than the capsule's radius plus the tail's own (measured per joint, else TAIL_RADIUS; times
## her size) plus MARGIN is put out to that distance, and the joint turned the shortest way so its segment points there;
## the rest of the tail follows it. The tail's tip past its last joint is checked the same way. Blended by `weight`;
## frees itself once faded out. Nothing is allocated per frame.

const HAIR_NAMES := ["mTail1", "mTail2", "mTail3", "mTail4", "mTail5", "mTail6"]
const BODY_NAMES := ["pony_tail_01", "pony_tail_02", "pony_tail_03", "pony_tail_04", "pony_tail_05"]
## His torso: the middles of 7 cm slices of his body from the withers to the hips, each a point in its bone's rest frame,
## with the slice's radius (90th percentile of its points' distances across his body); a capsule joins each to the next.
const TORSO := [
	["pony_neck1", Vector3(0.0076, -0.0818, 0.0), 0.136],
	["pony_neck1", Vector3(0.0079, -0.0084, 0.0), 0.141],
	["pony_spine3", Vector3(-0.0676, 0.0146, 0.0), 0.141],
	["pony_spine2", Vector3(-0.0691, 0.0066, 0.0), 0.151],
	["pony_spine1", Vector3(-0.1079, -0.0185, 0.0), 0.178],
	["pony_spine1", Vector3(-0.0295, -0.0279, 0.0), 0.178],
	["pony_hips", Vector3(-0.0054, 0.0368, 0.0), 0.178],
]
## His legs: each bone from its head to its child's, with the radius of its middle (80th percentile).
const LEGS := [
	["pony_upperArm_L", "pony_lowerArm_L", 0.063], ["pony_lowerArm_L", "pony_wrist_L", 0.063],
	["pony_wrist_L", "pony_hand_L", 0.073], ["pony_hand_L", "pony_finger_L", 0.08],
	["pony_upperArm_R", "pony_lowerArm_R", 0.063], ["pony_lowerArm_R", "pony_wrist_R", 0.063],
	["pony_wrist_R", "pony_hand_R", 0.073], ["pony_hand_R", "pony_finger_R", 0.08],
	["pony_femur_L", "pony_tibia_L", 0.078], ["pony_tibia_L", "pony_legLower_L", 0.063],
	["pony_femur_R", "pony_tibia_R", 0.077], ["pony_tibia_R", "pony_legLower_R", 0.063],
	["pony_shoulder_L", "pony_upperArm_L", 0.07], ["pony_shoulder_R", "pony_upperArm_R", 0.07],
	["pony_legLower_L", "pony_tarsal_L", 0.055], ["pony_legLower_R", "pony_tarsal_R", 0.055],
]
const TAIL_RADIUS := 0.045
const MARGIN := 0.01
const ROUNDS := 2
## The tip past the last joint, as a share of the segment before it.
const TIP_EXTEND := 0.8

## His body's skeleton, her size, the blend and her right (world, level; the mount sets it each frame).
var him: Skeleton3D
## Her body node (her tail's meshes are searched under it: they need not be children of the skeleton).
var her_body: Node
var her_scale := 1.0
var weight := 0.0
var her_right := Vector3.RIGHT
## The tail first eased toward hanging (HANG of the way): its root down and out to the side the act swung it to (HANG_OUT
## radians off straight down), the rest straight down; so it falls by her thigh, not over her back or between the two
## of them, before it is put clear. The act's own sway rides on what is left.
const HANG := 0.6
const HANG_OUT := 0.6
## For tests and debugging: the joints turned and the largest turn (degrees) in the last pass.
var turned := 0
var turned_most_deg := 0.0

var _found := false
var _chain := PackedInt32Array()
## The tail's own thickness at each joint (m, her skeleton's rest units): the 85th percentile of its hair's distances from
## that joint's segment, measured once on her tail's own meshes (TAIL_RADIUS when none is found).
var _radii := PackedFloat32Array()
## For tests and debugging: the meshes looked at for the thickness, and how many of her tail's joints each skeleton
## carries.
var radius_meshes: PackedStringArray = []
var _tip_dir := Vector3.ZERO
var _tip_len := 0.0
var _his_found := false
var _torso_bones := PackedInt32Array()
var _leg_a := PackedInt32Array()
var _leg_b := PackedInt32Array()
var _cents := PackedVector3Array()
var _cap_a := PackedVector3Array()
var _cap_b := PackedVector3Array()
var _cap_r := PackedFloat32Array()
var _caps := 0
var _fading := false
var _fade_rate := 1.0
var _solved := PackedVector3Array()


func fade_out(seconds: float) -> void:
	_fading = true
	_fade_rate = 1.0 / maxf(seconds, 0.05)


func _enter_tree() -> void:
	if is_instance_valid(him) and not him.skeleton_updated.is_connected(_on_him_updated):
		him.skeleton_updated.connect(_on_him_updated)


func _exit_tree() -> void:
	if is_instance_valid(him) and him.skeleton_updated.is_connected(_on_him_updated):
		him.skeleton_updated.disconnect(_on_him_updated)


## His capsules in world space, as his skeleton has just drawn him (after his modifiers, the mount's pose included).
func _on_him_updated() -> void:
	if not is_instance_valid(him):
		return
	if not _his_found:
		_his_found = true
		for row: Array in TORSO:
			_torso_bones.append(him.find_bone(str(row[0])))
		for row: Array in LEGS:
			_leg_a.append(him.find_bone(str(row[0])))
			_leg_b.append(him.find_bone(str(row[1])))
		_cents.resize(TORSO.size())
		_cap_a.resize(TORSO.size() - 1 + LEGS.size())
		_cap_b.resize(_cap_a.size())
		_cap_r.resize(_cap_a.size())
	var g := him.global_transform
	var s := g.basis.get_scale().x
	_caps = 0
	for k in TORSO.size():
		if _torso_bones[k] < 0:
			return
		_cents[k] = g * (him.get_bone_global_pose(_torso_bones[k]) * (TORSO[k][1] as Vector3))
	for k in TORSO.size() - 1:
		_cap_a[_caps] = _cents[k]
		_cap_b[_caps] = _cents[k + 1]
		_cap_r[_caps] = maxf(float(TORSO[k][2]), float(TORSO[k + 1][2])) * s
		_caps += 1
	for k in LEGS.size():
		if _leg_a[k] < 0 or _leg_b[k] < 0:
			continue
		_cap_a[_caps] = g * him.get_bone_global_pose(_leg_a[k]).origin
		_cap_b[_caps] = g * him.get_bone_global_pose(_leg_b[k]).origin
		_cap_r[_caps] = float(LEGS[k][2]) * s
		_caps += 1


func _find(sk: Skeleton3D) -> bool:
	if _found:
		return _chain.size() >= 2
	_found = true
	var names := HAIR_NAMES if sk.find_bone(HAIR_NAMES[0]) >= 0 else BODY_NAMES
	for name: String in names:
		var bone := sk.find_bone(name)
		if bone >= 0:
			_chain.append(bone)
	if _chain.size() < 2:
		return false
	# The tip: the last joint's segment taken as its parent's (the parent's own direction, in its rest frame).
	var prev := sk.get_bone_global_rest(_chain[_chain.size() - 2])
	var last := sk.get_bone_global_rest(_chain[_chain.size() - 1])
	var along := last.origin - prev.origin
	_tip_len = along.length() * TIP_EXTEND
	_tip_dir = (prev.basis.inverse() * along).normalized()
	_measure_radii(sk)
	return true


## Her tail's thickness by joint, from her meshes skinned to a skeleton carrying her tail's joints by name (the hair rig's
## own, or the near rig's copy that draws her up close), each measured in its own skeleton's rest (every 7th point; once,
## as the mount begins). Capped at RADIUS_MOST.
const RADIUS_MOST := 0.16


func _measure_radii(sk: Skeleton3D) -> void:
	var n := _chain.size()
	var names := PackedStringArray()
	for bone in _chain:
		names.append(sk.get_bone_name(bone))
	# Plain arrays (packed ones are values: appending through dists[i] would fill a copy).
	var dists: Array = []
	for i in n:
		dists.append([])
	var under: Node = her_body if is_instance_valid(her_body) else sk.get_parent()
	for node: Node in under.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.mesh == null or String(mi.name).contains("Shadow"):
			continue
		var msk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if msk == null:
			continue
		# This skeleton's own copies of her tail's joints, and their rest heads (the tip as on hers).
		var mine := PackedInt32Array()
		for name in names:
			mine.append(msk.find_bone(name))
		radius_meshes.append("%s on %s: %d of %d joints" % [mi.name, msk.name, n - mine.count(-1), n])
		if mine.count(-1) > 0:
			continue
		var heads := PackedVector3Array()
		for i in n:
			heads.append(msk.get_bone_global_rest(mine[i]).origin)
		var last_rest := msk.get_bone_global_rest(mine[n - 1])
		heads.append(last_rest.origin + last_rest.basis.orthonormalized() * _tip_dir * _tip_len)
		var at := {}
		for i in n:
			at[mine[i]] = i
		var binds := PackedInt32Array()
		for b in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(b)
			if bone < 0:
				bone = msk.find_bone(String(mi.skin.get_bind_name(b)))
			binds.append(bone)
		for surface in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: Variant = arrays[Mesh.ARRAY_BONES]
			var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
			if not (bones is PackedInt32Array) or not (weights is PackedFloat32Array) or verts.is_empty():
				continue
			var per := (bones as PackedInt32Array).size() / verts.size()
			for v in range(0, verts.size(), 7):
				var best_w := 0.0
				var best_b := -1
				for j in per:
					var w: float = weights[v * per + j]
					if w > best_w:
						best_w = w
						best_b = bones[v * per + j]
				if best_b < 0 or best_b >= binds.size() or not at.has(binds[best_b]):
					continue
				var i: int = at[binds[best_b]]
				var p := msk.get_bone_global_rest(binds[best_b]) * (mi.skin.get_bind_pose(best_b) * verts[v])
				var a := heads[i]
				var ab := heads[i + 1] - a
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
				(dists[i] as Array).append(p.distance_to(a + ab * t))
	_radii.resize(n)
	for i in n:
		var d: Array = dists[i]
		if d.size() < 8:
			_radii[i] = TAIL_RADIUS
			continue
		d.sort()
		_radii[i] = minf(float(d[int(d.size() * 0.85)]), RADIUS_MOST)


func _process_modification_with_delta(delta: float) -> void:
	if _fading:
		weight = move_toward(weight, 0.0, delta * _fade_rate)
		if weight <= 0.0:
			queue_free()
			return
	turned = 0
	turned_most_deg = 0.0
	var sk := get_skeleton()
	if sk == null or weight <= 0.0001 or _caps == 0 or not _find(sk):
		return
	var w := clampf(weight, 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var g := sk.global_transform
	var gb := g.basis.orthonormalized()
	var gb_inv := gb.inverse()
	var s := g.basis.get_scale().x
	var n := _chain.size()
	# The side the act swung the tail to: its third joint's side of the root.
	var root_at := g * sk.get_bone_global_pose(_chain[0]).origin
	var side := signf((g * sk.get_bone_global_pose(_chain[mini(2, n - 1)]).origin - root_at).dot(her_right))
	if side == 0.0:
		side = 1.0
	for i in n:
		var bone := _chain[i]
		var pose := sk.get_bone_global_pose(bone)
		var p0 := g * pose.origin
		var p1: Vector3
		if i + 1 < n:
			p1 = g * sk.get_bone_global_pose(_chain[i + 1]).origin
		else:
			p1 = p0 + gb * (pose.basis.orthonormalized() * _tip_dir) * _tip_len * s
		var tail_r := (_radii[i] if i < _radii.size() else TAIL_RADIUS) * s + MARGIN
		# Eased toward hanging first.
		var seg := p1 - p0
		var length := seg.length()
		if length > 1e-5:
			var hang_dir := (Vector3.DOWN * cos(HANG_OUT) + her_right * side * sin(HANG_OUT)) if i == 0 else Vector3.DOWN
			p1 = p0 + seg.normalized().slerp(hang_dir, HANG) * length
		var q := p1
		for round in ROUNDS:
			for c in _caps:
				q = _clear(q, _cap_a[c], _cap_b[c], _cap_r[c] + tail_r)
				# The segment's middle: put out as well, by moving its end twice as far.
				var mid := (p0 + q) * 0.5
				var mid_out := _clear(mid, _cap_a[c], _cap_b[c], _cap_r[c] + tail_r)
				if not mid_out.is_equal_approx(mid):
					q += (mid_out - mid) * 2.0
		var from := g * (sk.get_bone_global_pose(_chain[i + 1]).origin if i + 1 < n else pose.origin + pose.basis.orthonormalized() * _tip_dir * _tip_len) - p0
		var to := q - p0
		if from.length_squared() < 1e-10 or to.length_squared() < 1e-10:
			continue
		var turn := Quaternion(from.normalized(), to.normalized())
		if turn.get_angle() < 0.001:
			continue
		turn = Quaternion.IDENTITY.slerp(turn, w)
		turned += 1
		turned_most_deg = maxf(turned_most_deg, rad_to_deg(turn.get_angle()))
		pose.basis = (gb_inv * Basis(turn) * gb) * pose.basis
		sk.set_bone_global_pose(bone, pose)
	if _solved.size() != n:
		_solved.resize(n)
	for i in n:
		_solved[i] = g * sk.get_bone_global_pose(_chain[i]).origin


## For tests and debugging: the tail's joints as drawn now (world), its measured thickness by joint, his capsules (world
## ends, radius).
func debug_state() -> Dictionary:
	var sk := get_skeleton()
	var joints: Array = []
	for p in _solved:
		joints.append([p.x, p.y, p.z])
	var caps: Array = []
	for c in _caps:
		caps.append([_cap_a[c].x, _cap_a[c].y, _cap_a[c].z, _cap_b[c].x, _cap_b[c].y, _cap_b[c].z, _cap_r[c]])
	return {"joints": joints, "radii": Array(_radii), "radius_meshes": Array(radius_meshes), "chain_names": Array(_chain).map(func(b: int) -> String: return get_skeleton().get_bone_name(b) if get_skeleton() != null else str(b)), "scale": sk.global_transform.basis.get_scale().x if sk != null else 0.0,
		"caps": caps, "names": _chain.size()}


## A point put out of a capsule (axis a to b) to `reach` from its axis, along the line from the axis.
static func _clear(p: Vector3, a: Vector3, b: Vector3, reach: float) -> Vector3:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	var on := a + ab * t
	var off := p - on
	var d := off.length()
	if d >= reach:
		return p
	if d < 1e-5:
		return on + Vector3.DOWN * reach
	return on + off / d * reach
