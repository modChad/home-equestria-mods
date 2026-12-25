extends "res://mods/unfplap_stallion/mount.gd"
## His part in unfplap's missionary, the Simple style (the patch's pose table opens it to him with Stallion Parts'
## "Missionary" on): she lies on her back on the bed as unfplap poses her (its authored pose in the bed's frame, her head
## toward the pillows; her head stays as that pose has it, on the mattress: nothing here turns it), and he is over her
## on the mattress, between her hind legs and facing her head.
## - Placement: once the act is ACTIVE (unfplap has then taken its snapshot of where he stood, which its exit puts him
##   back to) and settled BED_SETTLE_FRAMES with her opening told, his rig is set on the mattress, turned as her body lies,
##   so that with his body pitched BED_PITCH (mount_pose.gd's rear: a negative one lowers his front) his member's root
##   sits on her opening's outward normal, the shaft's length out less the depth.
## - Each frame: the root wanted there (lower than he stands: his body comes down on his hind legs, at most CROUCH_MAX;
##   lower still, the shaft tilts down to the tip's place), the pose's offset easing his body to it (its part along
##   his facing drives his pelvis: the strokes), his forelegs planted on the mattress either side of her chest, his head
##   bowed over her face, the member aimed at the tip's place, the penetration to the parts.
## - F in the head view: he bows to her mouth (one kiss touch for her readiness when his mouth reaches hers, as
##   unfplap's kiss gives). The game's kiss is not started on the bed: it would turn her head up off the mattress.
## - The act's end: the standing mount's end (pose faded, collisions, controls, camera and keys given back), and his
##   rig back where it stood when the act began.

## His body pitched nose-down on the bed (radians, the rear's sign).
const BED_PITCH := -0.10
## How far his body may come down on bent hind legs (m, times his size).
const CROUCH_MAX := 0.2
## His fore hooves this far outside her shoulders (m, times her size), beside her chest.
const FORE_OUT := 0.09
## His muzzle this far above her mouth while he does not kiss (m, times his size); and when he kisses.
const REST_ABOVE := 0.11
const KISS_ABOVE := 0.015
## Frames of ACTIVE before he is set on the bed.
const BED_SETTLE_FRAMES := 20
## Placed once track() has spoken; past this many frames of ACTIVE without it, on her pose as it stands.
const TRACK_WAIT_FRAMES := 240

## The bed's frame (unfplap's pose view: the middle of the mattress top, its pillow end at -Z) and the mattress's height.
var bed_frame := Transform3D(Basis.IDENTITY, Vector3.INF)
var mattress_y := NAN
var bed_placed := false
var bed_count := 0
## Where he stood when the act began (given back at its end).
var _start := Transform3D(Basis.IDENTITY, Vector3.INF)
## What the placement waits for ("" once placed), for tests and debugging.
var wait_reason := "begun"
var _active_frames := 0
## For tests and debugging: his crouch (m), the fore hooves' goals, her chest point, the kiss gap.
var crouch := 0.0
var fore_goals: Array[Vector3] = [Vector3.INF, Vector3.INF]
var her_chest := Vector3.INF
var bed_kiss_gap := -1.0
var _cannon := -1.0
var _her_arms := PackedInt32Array()
var _bed_kiss_touched := false
## Her body's physics interpolation as it was before the act (given back at its end). On the bed her body's node steps
## between three places, one each physics step (3.5 to 6 cm apart), while her bones are posed against each new place:
## interpolated, she would be drawn at the step before with the bones of the step now, displaced every third frame (a
## visible shimmer). Off for the act, she is drawn where her bones were posed.
var _her_interp := -1


func begin(provider_node: Node, rig_node: Node3D) -> void:
	if active:
		return
	_start = rig_node.global_transform if is_instance_valid(rig_node) else Transform3D(Basis.IDENTITY, Vector3.INF)
	bed_placed = false
	bed_frame = Transform3D(Basis.IDENTITY, Vector3.INF)
	mattress_y = NAN
	crouch = 0.0
	wait_reason = "begun"
	_active_frames = 0
	_cannon = -1.0
	bed_kiss_gap = -1.0
	_bed_kiss_touched = false
	super(provider_node, rig_node)
	if not active:
		return
	_her_arms = PackedInt32Array()
	if is_instance_valid(mare_skel):
		for side: String in ["L", "R"]:
			_her_arms.append(mare_skel.find_bone("pony_upperArm_" + side))
	if is_instance_valid(mare):
		_her_interp = mare.physics_interpolation_mode
		mare.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if is_instance_valid(provider) and "act_pose" in provider:
		provider.set("act_pose", "missionary")


func end() -> void:
	var was_placed := active and bed_placed
	super()
	bed_placed = false
	if _her_interp >= 0 and is_instance_valid(mare):
		mare.physics_interpolation_mode = _her_interp as Node.PhysicsInterpolationMode
		mare.reset_physics_interpolation()
	_her_interp = -1
	# (Not while the world is being taken down: a mount freed with it ends from its _exit_tree.)
	if was_placed and is_instance_valid(rig) and rig.is_inside_tree() and _start.origin.is_finite():
		rig.global_transform = _start
		_yaw = _start.basis.get_euler().y
		rig.reset_physics_interpolation()


func _frame(delta: float) -> void:
	_frames += 1
	var her := _opening_now()
	var at: Vector3 = her[0]
	var out: Vector3 = her[1]
	var length := _shaft_length()
	var ready := part_ready()
	aim_weight = move_toward(aim_weight, 1.0 if ready else 0.0, delta / 0.4)
	var depth := penetration if ready else -STANDOFF
	depth_used = depth
	if not bed_placed:
		_bed_wait(delta, at, out, length, depth)
		if not bed_placed:
			return
	_hold_yaw()
	var natural := _bed_natural_height()
	var root_want := _bed_root_want(at, out, length, depth, natural)
	crouch = maxf(natural - root_want.y, 0.0)
	var root_now := _root_at(rear)
	var miss := root_want - root_now
	offset = offset.lerp(miss, 1.0 - exp(-delta / OFFSET_TAU))
	root_error = (root_want - (root_now + offset)).length()
	rear = move_toward(rear, BED_PITCH, delta * 0.5)
	var posed := is_instance_valid(pose)
	if posed and _plant_wait >= 0:
		_plant_wait -= 1
		if _plant_wait < 0:
			pose.call("reset_plants")
	if posed:
		_fore_goals()
		pose.set("rear", rear)
		pose.set("offset", offset)
		pose.set("clasp_l", fore_goals[0])
		pose.set("clasp_r", fore_goals[1])
		pose.set("fold_dir", Vector3.DOWN)
		pose.set("nod", 0.0)
		pose.call("blend_toward", 1.0, delta / BLEND_S)
	var root_world: Vector3 = provider.call("root_world")
	var tip_want := at - out * depth
	if root_world.is_finite():
		provider.call("act_aim", (tip_want - root_world).normalized(), aim_weight)
	provider.call("act_contact", penetration if ready else 0.0)
	if depth_used <= 0.0 and bool(provider.call("fluid_waiting")):
		_leak()
	_place_game_view()
	_kiss_tick()


## Waiting for the bed: unfplap's bed frame, the act ACTIVE (its pose has eased in by then, in POSING_IN) for
## BED_SETTLE_FRAMES, and her opening told (or TRACK_WAIT_FRAMES of ACTIVE without it); then placed. Her body sways with
## the strokes once the act runs, so stillness is not asked. `wait_reason` says what it waits for (for tests and
## debugging).
func _bed_wait(_delta: float, at: Vector3, out: Vector3, length: float, depth: float) -> void:
	var view := _pose_view()
	var frame: Variant = view.get("bed_frame") if view != null else null
	if not (frame is Transform3D) or not (frame as Transform3D).origin.is_finite():
		wait_reason = "no bed frame (view %s)" % ("none" if view == null else "has no frame")
		return
	var state := str(provider.call("act_state"))
	if state != "ACTIVE":
		wait_reason = "act state %s" % state
		return
	_active_frames += 1
	if _active_frames < BED_SETTLE_FRAMES or (not tracked and _active_frames < TRACK_WAIT_FRAMES):
		wait_reason = "settling (%d frames, tracked %s)" % [_active_frames, str(tracked)]
		return
	if not at.is_finite():
		wait_reason = "no opening"
		return
	wait_reason = ""
	bed_frame = frame
	mattress_y = bed_frame.origin.y
	_bed_place(at, out, length, depth)


## His rig on the mattress, turned as her body lies (toward her head), so that pitched BED_PITCH his root is where the
## shaft needs it; his standing measures taken first, as the standing mount takes them.
func _bed_place(at: Vector3, out: Vector3, length: float, depth: float) -> void:
	var forward := _her_forward()
	_yaw = atan2(-forward.x, -forward.z)
	var inv := avatar.global_transform.affine_inverse()
	var hinge := skeleton.global_transform * ((skeleton.get_bone_global_pose(_flank_l).origin + skeleton.get_bone_global_pose(_flank_r).origin) * 0.5)
	var root: Vector3 = provider.call("root_world")
	if not root.is_finite():
		return
	_hinge_local = inv * hinge
	_root_local = inv * root
	_measure_cannon()
	var basis := Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _scale())
	var natural := mattress_y + _local_root(BED_PITCH).y * _scale()
	var place := _bed_root_want(at, out, length, depth, natural) - basis * _local_root(BED_PITCH)
	place.y = mattress_y
	_placed_at = place
	_approach_dir = forward
	approach = 0.0
	_approach_on = false
	rig.set("rotation", Vector3(0.0, _yaw, 0.0))
	rig.global_position = place
	rig.reset_physics_interpolation()
	_tell_look()
	_plant_wait = PLANT_FRAMES
	offset = Vector3.ZERO
	rear = 0.0
	_placed = false
	bed_placed = true
	bed_count += 1
	placed_count += 1


## His root's height above the mattress standing on it, pitched BED_PITCH (world y).
func _bed_natural_height() -> float:
	return avatar.global_position.y + _local_root(BED_PITCH).y * _scale()


## Where his root should be: on her opening's normal, the shaft's length out less the depth, when his body can come
## down that far (CROUCH_MAX at most); lower than that, at his lowest with the shaft tilted down to the tip's place;
## higher than he stands, at his standing height with the shaft tilted up to it.
func _bed_root_want(at: Vector3, out: Vector3, length: float, depth: float, natural: float) -> Vector3:
	var on_line := at + out * (length - depth)
	var lowest := natural - CROUCH_MAX * _scale()
	var height := clampf(on_line.y, lowest, natural)
	if absf(height - on_line.y) < 1e-4:
		return on_line
	var tip := at - out * depth
	var back := Vector3(out.x, 0.0, out.z)
	back = back.normalized() if back.length_squared() > 1e-6 else -_her_forward()
	var rise := height - tip.y
	var flat := sqrt(maxf(length * length - rise * rise, 0.0))
	return tip + back * flat + Vector3.UP * rise


## His fore hooves' goals: on the mattress beside her chest (outside her shoulders by FORE_OUT), the wrist the cannon's
## length above the hoof (mount_pose.gd brings the wrist there and lays the cannon down).
func _fore_goals() -> void:
	fore_goals = [Vector3.INF, Vector3.INF]
	if not is_instance_valid(mare_skel) or _her_arms.size() != 2 or _her_arms[0] < 0 or _her_arms[1] < 0 or is_nan(mattress_y):
		return
	var a := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_arms[0]).origin
	var b := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_arms[1]).origin
	her_chest = (a + b) * 0.5
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := forward.cross(Vector3.UP).normalized()
	var half := absf((b - a).dot(right)) * 0.5 + FORE_OUT * _her_scale()
	var lift := maxf(_cannon, 0.0)
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var spot := her_chest + right * side * half
		fore_goals[k] = Vector3(spot.x, mattress_y + lift, spot.z)


## His cannon's length (wrist to hoof tip, world m), once.
func _measure_cannon() -> void:
	var wrist := skeleton.find_bone("pony_wrist_L")
	if wrist < 0:
		wrist = skeleton.find_bone("pony_hand_L")
	var tip := skeleton.find_bone("pony_finger_L_end")
	if wrist < 0 or tip < 0:
		_cannon = 0.08 * _scale()
		return
	_cannon = skeleton.get_bone_global_rest(wrist).origin.distance_to(skeleton.get_bone_global_rest(tip).origin) * _scale()


## F in the head view: his head bowed to her mouth, one kiss touch for her readiness when his mouth reaches hers; else
## bowed over her face. Her head is left as unfplap's pose has it.
func _kiss_tick() -> void:
	var held := Input.is_physical_key_pressed(KEY_F) and camera_mode() == "head" \
		and str(provider.call("act_state")) in KISS_STATES and not _typing()
	if held and not _kiss_held:
		kiss_mode = "kiss"
		kiss_min_gap = -1.0
		_bed_kiss_touched = false
	elif not held and _kiss_held:
		kiss_mode = ""
	_kiss_held = held
	var hers := _her_mouth()
	bed_kiss_gap = hers.distance_to(_mouth()) if hers.is_finite() else -1.0
	if held and bed_kiss_gap >= 0.0:
		kiss_gap = bed_kiss_gap
		kiss_min_gap = bed_kiss_gap if kiss_min_gap < 0.0 else minf(kiss_min_gap, bed_kiss_gap)
		if not _bed_kiss_touched and bed_kiss_gap <= KISS_REACH * _scale() and str(provider.call("act_state")) == "ACTIVE":
			_bed_kiss_touched = true
			if _kiss_touch():
				kiss_touches += 1
	if not is_instance_valid(pose) or not hers.is_finite() or not _eye_in_head.is_finite() or not _mouth_in_head.is_finite():
		return
	var above := KISS_ABOVE if held else REST_ABOVE
	if caressing() and not held:
		# The caress: his head bobbing down close over hers and back.
		above = lerpf(REST_ABOVE, REST_ABOVE * 0.4, _caress_bob())
	var goal := hers + Vector3.UP * (above * _scale())
	var ease := 1.0 - exp(-get_process_delta_time() / GOAL_TAU)
	_head_goal = goal if not _head_goal.is_finite() else _head_goal.lerp(goal, ease)
	pose.set("head_yaw", false)
	pose.set("head_goal", _head_goal)
	pose.set("face_pitch", FACE_PITCH)
	pose.set("mouth_local", _mouth_in_head)
	pose.set("eye_local", _eye_in_head)


## Drops from her opening come to rest on the mattress.
func _leak_ground() -> float:
	return mattress_y if not is_nan(mattress_y) else super()


## The act camera on the bed: "head", above and behind his head looking down at her face (the kiss); "under", level
## with the mattress at the bed's side, looking in at the contact.
func camera_targets(mode: String) -> Array:
	if not bed_placed:
		return super(mode)
	var s := _scale()
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := forward.cross(Vector3.UP).normalized()
	if mode == "under":
		var root: Vector3 = provider.call("root_world")
		var at: Vector3 = _opening_now()[0]
		if not root.is_finite() or not at.is_finite():
			return super(mode)
		var mid := root.lerp(at, 0.5)
		return [mid + right * 1.05 * s + Vector3.UP * 0.12 * s - forward * 0.15 * s, mid]
	var head := _head_world().origin
	var hers := _her_mouth()
	var look := hers if hers.is_finite() else head + forward * 0.3 * s + Vector3.DOWN * 0.3 * s
	return [head - forward * 0.32 * s + Vector3.UP * 0.30 * s + right * 0.14 * s, look]
