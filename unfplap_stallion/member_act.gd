extends "res://mods/unfplap_stallion/mount.gd"
## Member only (Stallion Parts' "Your body in acts", 0.3.13 and later; its default): one of unfplap's acts, standing,
## oral or on a bed, with nothing of him drawn but his member, so nothing of him blocks the view or clips into the scene.
## - His pony is put away for the act by the game's own switch (Stallion Parts' provider: member_alone) and his rig stays
##   where he stood. She keeps unfplap's own pose. Neither body has to fit the other, so no size matters.
## - Each frame the member is placed on her opening's outward normal, its tip as deep as the stroke: the share of a full
##   stroke from ext/anatomy_player.gd times reach_m(), which is the whole member, or as much as she takes (HER_DEPTH; in
##   her mouth MOUTH_DEPTH), the rest staying outside her. In oral it is her lips, along her face. It is drawn once he is
##   out and rising, hidden while she turns between the two, and comes in from COME_IN short of her each time it shows.
##   Deeper than DRAWN_TO nothing of it is drawn (it would not be seen, and a long one would come out through her back).
## - F (a kiss), A and D (caresses), the right mouse button and G (a smack) count for her as in the whole-body mount, and
##   draw nothing.
## - The camera (act_camera.gd, `\` goes round): "behind", his own side of it, over her; "side", beside the contact, on the
##   side her tail leaves free (the roomier one by a wall); "face", before her face, following it slowly.
## Everything else is the mount's (mount.gd): the young-pony rule, the touches, the keys, the leak.

## At a full stroke the root stays this far outside her (m, times his size).
const BASE_OUT := 0.012
## As much of him as she takes, and her mouth (m, times her size).
const HER_DEPTH := 0.28
const MOUTH_DEPTH := 0.11
## Drawn no deeper than this past her lips, and in her mouth (m, times her size).
const DRAWN_TO := 0.1
const MOUTH_DRAWN_TO := 0.06
## In oral he goes in between her lips: this far down her face from her upper lip, the game's own mouth point (m, times
## her size).
const BELOW_LIP := 0.02
## The drawn depth follows the stroke this closely (s); it shows from COME_IN short of her (m, times his size) and glides in
## (COME_TAU) for its first COME_FOR (s), no longer, so it never lags his strokes.
const DEPTH_TAU := 0.035
const COME_IN := 0.1
const COME_TAU := 0.16
const COME_FOR := 0.5
var _come_left := 0.0

var bed := false
var _depth := 0.0
var _shown := false
var _side := 0.0
## The act camera's view (degrees); the side view needs this much room (m, times her size); her face is followed this
## slowly (s).
const FOV := 55.0
const ROOM := 1.0
const FACE_TAU := 0.8
var _face_slow := Vector3.ZERO
## Her tail's last joint as drawn (world), and its skeleton.
const TAIL_ENDS := ["mTail6", "mTail5", "mTail4", "pony_tail_05", "pony_tail_04", "pony_tail_03"]
var _tail_skel: Skeleton3D
var _tail_end := -1
var _tail_at := Vector3.INF
## Her muzzle's direction and the way down her face in her head bone's frame, and that bone as drawn (read in her
## skeleton's update).
var _face_in_head := Vector3.INF
var _chin_in_head := Vector3.ZERO
var _head_drawn := Transform3D(Basis.IDENTITY, Vector3.INF)
## Her body's physics interpolation before a bed act (bed_mount.gd: on the bed she is drawn a step behind her bones).
var _interp_before := -1


func begin(provider_node: Node, rig_node: Node3D) -> void:
	if active:
		return
	# The mount is kept for the next act of its kind: her session is found again for this one.
	_session = null
	provider = provider_node
	rig = rig_node
	avatar = provider.call("avatar")
	skeleton = provider.call("body_skeleton")
	mare = _find_mare()
	mare_skel = _skeleton_of(mare) if is_instance_valid(mare) else null
	if not is_instance_valid(rig) or not is_instance_valid(avatar) or not is_instance_valid(skeleton) or not is_instance_valid(mare_skel):
		return
	_her_hips = mare_skel.find_bone("pony_hips")
	_her_tail = mare_skel.find_bone("pony_tail_01")
	_her_neck = mare_skel.find_bone("pony_neck1")
	_her_head = mare_skel.find_bone("pony_head")
	bed = act_family() == "bed"
	provider.set("act_partner", mare)
	provider.set("act_pose", "missionary" if bed else "")
	provider.call("act_begin")
	if not bool(provider.call("member_alone", true)):
		provider.set("act_partner", null)
		provider.set("act_pose", "")
		provider.call("act_end")
		return
	active = true
	tracked = false
	opening = Vector3.INF
	normal = Vector3.ZERO
	_open_local = Vector3.INF
	penetration = 0.0
	oral_active = false
	_shown = false
	_side = 0.0
	_kiss_held = false
	caress_on = [false, false]
	_caress_keys = [false, false]
	_caress_s = 0.0
	_smack_known = false
	_young_t = 0.0
	var parts_mod: Variant = provider.get("main")
	var consent_node: Variant = (parts_mod as Object).get("consent") if is_instance_valid(parts_mod) else null
	_consent = consent_node if is_instance_valid(consent_node) and (consent_node as Object).has_method("hide_failed") else null
	_controls_before = rig.get("controls_locked")
	rig.set("controls_locked", true)
	_measure_face()
	if not mare_skel.skeleton_updated.is_connected(_on_her_drawn):
		mare_skel.skeleton_updated.connect(_on_her_drawn)
	_tail_skel = _her_tail_skeleton()
	_tail_end = -1
	_tail_at = Vector3.INF
	if is_instance_valid(_tail_skel):
		for bone: String in TAIL_ENDS:
			if _tail_end < 0:
				_tail_end = _tail_skel.find_bone(bone)
		if _tail_end >= 0 and not _tail_skel.skeleton_updated.is_connected(_on_tail_drawn):
			_tail_skel.skeleton_updated.connect(_on_tail_drawn)
	_face_slow = Vector3.ZERO
	if bed:
		_interp_before = mare.physics_interpolation_mode
		mare.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not _seated_vr():
		camera = CAMERA.new()
		camera.name = "StallionActCamera"
		camera.mount = self
		avatar.get_parent().add_child(camera)
		camera.call("begin")
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	keys = KEYS.new()
	keys.name = "StallionActKeys"
	keys.mount = self
	get_tree().root.add_child(keys)
	set_process(true)


func end() -> void:
	if not active:
		return
	active = false
	set_process(false)
	_session = null
	if is_instance_valid(mare_skel) and mare_skel.skeleton_updated.is_connected(_on_her_drawn):
		mare_skel.skeleton_updated.disconnect(_on_her_drawn)
	if is_instance_valid(_tail_skel) and _tail_skel.skeleton_updated.is_connected(_on_tail_drawn):
		_tail_skel.skeleton_updated.disconnect(_on_tail_drawn)
	_tail_skel = null
	if is_instance_valid(provider):
		provider.set("act_pose", "")
		provider.set("act_partner", null)
		if bool(provider.call("fluid_waiting")):
			_leak()
		provider.call("act_end")
		provider.call("member_alone", false)
	if is_instance_valid(camera):
		camera.call("finish")
		camera.queue_free()
	camera = null
	if is_instance_valid(keys):
		keys.queue_free()
	keys = null
	if _interp_before >= 0 and is_instance_valid(mare):
		mare.physics_interpolation_mode = _interp_before as Node.PhysicsInterpolationMode
		mare.reset_physics_interpolation()
	_interp_before = -1
	if is_instance_valid(rig):
		rig.set("controls_locked", _controls_before if _controls_before != null else false)


func camera_modes() -> Array:
	return ["behind", "side", "face"]


func camera_fov() -> float:
	return FOV


func toggle_camera() -> void:
	_side = 0.0
	super()


## A full stroke: the whole member but its root, or as much as she takes there.
func reach_m(_gap: float) -> float:
	var most := (MOUTH_DEPTH if oral_active else HER_DEPTH) * _her_scale()
	return clampf(float(provider.call("member_length")) - BASE_OUT * _scale(), 0.02, most)


func _frame(delta: float) -> void:
	var view := _pose_view()
	# A pose change running (unfplap's view has the target's id from its start; only the edge's name tells).
	var turning := view != null and "edge_id" in view and not str(view.get("edge_id")).is_empty()
	_mouth_switch(view != null and str(view.get("contact_kind")) == "mouth")
	_ease_opening(delta)
	var place := _contact_now()
	var ready := part_ready()
	var shown := not turning and (tracked or not ready)
	if shown and not _shown:
		_depth = -COME_IN * _scale()
		_come_left = COME_FOR
	_shown = shown
	_depth = lerpf(_depth, penetration if ready else -STANDOFF, 1.0 - exp(-delta / (COME_TAU if _come_left > 0.0 or not ready else DEPTH_TAU)))
	if ready:
		_come_left = maxf(_come_left - delta, 0.0)
	depth_used = _depth
	provider.call("place_member", place[0], place[1], Vector3.UP, _depth, shown, (MOUTH_DRAWN_TO if oral_active else DRAWN_TO) * _her_scale())
	var face := _her_face()
	_face_slow = face if _face_slow == Vector3.ZERO else _face_slow.lerp(face, 1.0 - exp(-delta / FACE_TAU))
	provider.call("act_contact", penetration if ready and not turning else 0.0)
	if (penetration <= 0.0 or turning) and bool(provider.call("fluid_waiting")):
		_leak()
	_kiss_tick()


## Where the member meets her now: [the point, its outward direction].
func _contact_now() -> Array:
	if oral_active:
		var lips := _her_mouth()
		if not lips.is_finite():
			lips = opening
		elif _head_drawn.origin.is_finite():
			lips += (mare_skel.global_basis.orthonormalized() * (_head_drawn.basis.orthonormalized() * _chin_in_head)) * BELOW_LIP * _her_scale()
		if lips.is_finite():
			return [lips, _her_face()]
	return _opening_now()


## unfplap's contact gone over to her mouth, or back (its oral, N).
func _mouth_switch(on: bool) -> void:
	if on == oral_active:
		return
	if is_instance_valid(provider) and bool(provider.call("fluid_waiting")):
		_leak()
	oral_active = on
	_shown = false
	_side = 0.0
	provider.set("act_pose", POSE_ORAL if on else "")


## One press of F, one kiss for her (not with him in her mouth).
func _kiss_tick() -> void:
	var state := str(provider.call("act_state"))
	var held := Input.is_physical_key_pressed(KEY_F) and state in KISS_STATES and not _typing()
	if held and not _kiss_held and not oral_active and Time.get_ticks_msec() >= _kiss_ready_at:
		_kiss_ready_at = Time.get_ticks_msec() + KISS_COOLDOWN_MS
		if state == "ACTIVE" and _kiss_touch():
			kiss_touches += 1
	_kiss_held = held


## Her muzzle's direction at rest (the way her body faces) in her head bone's frame.
func _measure_face() -> void:
	_face_in_head = Vector3.INF
	_head_drawn = Transform3D(Basis.IDENTITY, Vector3.INF)
	if _her_head < 0 or _her_neck < 0 or _her_hips < 0:
		return
	var ahead := mare_skel.get_bone_global_rest(_her_neck).origin - mare_skel.get_bone_global_rest(_her_hips).origin
	ahead.y = 0.0
	if ahead.length_squared() > 1e-6:
		var to_head := mare_skel.get_bone_global_rest(_her_head).basis.orthonormalized().inverse()
		_face_in_head = to_head * ahead.normalized()
		_chin_in_head = to_head * Vector3.DOWN


func _on_her_drawn() -> void:
	if _her_head >= 0:
		_head_drawn = mare_skel.get_bone_global_pose(_her_head)


func _on_tail_drawn() -> void:
	_tail_at = _tail_skel.global_transform * _tail_skel.get_bone_global_pose(_tail_end).origin


func _her_face() -> Vector3:
	if not _face_in_head.is_finite() or not _head_drawn.origin.is_finite():
		return _her_forward()
	return (mare_skel.global_basis.orthonormalized() * (_head_drawn.basis.orthonormalized() * _face_in_head)).normalized()


func _head_at() -> Vector3:
	if _head_drawn.origin.is_finite():
		return mare_skel.global_transform * _head_drawn.origin
	return mare.global_position + Vector3.UP * 0.9 * _her_scale()


func _leak_point() -> Vector3:
	if not _leak_mouth and is_instance_valid(mare) and _open_local.is_finite():
		return mare.global_transform * _open_local
	return super()


func _leak_ground() -> float:
	var view := _pose_view() if bed else null
	var frame: Variant = view.get("bed_frame") if view != null else null
	return (frame as Transform3D).origin.y if frame is Transform3D and (frame as Transform3D).origin.is_finite() else super()


func camera_targets(mode: String) -> Array:
	var place := _contact_now()
	var at: Vector3 = place[0]
	var away := (place[1] as Vector3) * Vector3(1.0, 0.0, 1.0)
	if bed or away.length_squared() < 0.04:
		away = -_her_forward()
	away = away.normalized()
	var across := away.cross(Vector3.UP).normalized()
	var s := _her_scale()
	if _side == 0.0:
		_side = _free_side(at, across, s)
	across *= _side
	var up := Vector3.UP
	match mode:
		"side":
			if bed:
				return [at + (across * 0.95 + up * 0.3 + away * 0.32) * s, at - away * 0.08 * s]
			return [at + (across * 1.25 + up * 0.02 - away * 0.22) * s, at - (away * 0.26 + up * 0.1) * s]
		"face":
			var head := _head_at()
			if bed:
				return [head + (up * 0.75 + away * 0.50 + across * 0.22) * s, head]
			if oral_active:
				return [at + (away * 0.55 + across * 0.62 + up * 0.14) * s, at]
			var face := _face_slow if _face_slow.length_squared() > 0.01 else _her_forward()
			face = Vector3(face.x, clampf(face.y, -0.35, 0.15), face.z).normalized()
			var from := head + (face * 0.9 + across * 0.12) * s
			from.y = maxf(from.y, mare.global_position.y + 0.2 * s)
			return [from, head + (face * 0.08 + up * 0.04) * s]
	if bed:
		return [at + (away * 0.42 + up * 0.95 + across * 0.08) * s, at + (-away * 0.36 + up * 0.02) * s]
	if oral_active:
		return [at + (away * 0.78 + up * 0.10 + across * 0.16) * s, at + (-away * 0.05 + up * 0.07) * s]
	return [at + (away * 0.80 + up * 0.50 + across * 0.22) * s, at + (-away * 0.18 - up * 0.02) * s]


## The side of her (1 or -1 along `across`) for the camera: away from where her tail lies, unless a wall is within ROOM
## there; then the roomier one.
func _free_side(at: Vector3, across: Vector3, s: float) -> float:
	var want := 1.0
	if _tail_at.is_finite() and absf((_tail_at - at).dot(across)) > 0.04 * s:
		want = -signf((_tail_at - at).dot(across))
	var there := _room(at, across * want, s)
	return want if there >= ROOM * s or there >= _room(at, -across * want, s) else -want


func _room(at: Vector3, way: Vector3, s: float) -> float:
	var space := mare.get_world_3d().direct_space_state if mare.is_inside_tree() else null
	var from := at + Vector3.UP * 0.35 * s
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 1.2 * s, 1)) if space != null else {}
	return 1.2 * s if hit.is_empty() else from.distance_to(hit.position)
