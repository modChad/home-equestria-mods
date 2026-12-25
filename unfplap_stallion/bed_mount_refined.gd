extends "res://mods/unfplap_stallion/mount.gd"
## The Refined missionary (Stallion Parts' "Missionary style: Refined"; bed_mount.gd is the Simple one). His hind legs
## stay grounded, hooves planted on the mattress, standing over her as in the Simple one: the kneel (C) is always off,
## whatever the tuning or a test asks.
## His part in unfplap's missionary (the patch's pose table opens it to him with Stallion Parts' "Missionary" on): she
## lies on her back on the bed as unfplap poses her (its authored pose in the bed's frame, her head toward the pillows),
## and he is over her on the mattress, between her hind legs and facing her head.
## - Placement: once the act is ACTIVE (unfplap has then taken its snapshot of where he stood, which its exit puts him
##   back to) and settled BED_SETTLE_FRAMES with her opening told, his rig is set on the mattress, turned as her body lies,
##   so that his member's root sits where the shaft needs it (bed_pose.gd turns and moves his body to it).
## - Four switches (Stallion Parts' tuning "bed": "spread", "her_forelegs", "gaze", "kneel"; A, B and G on by default, C
##   always off; for tests the provider's "bench_bed_switches" meta names the ones on): A her hind legs opened round him,
##   his forelegs planted flat beside her ribs; B her forelegs up round his neck, hooves on his shoulders; G her head to
##   his (unfplap's own missionary gaze given his eyes; with F held, a point part of the way from his eyes to his mouth);
##   C him kneeling, his lower hind legs on the mattress and his hips at a kneeling height (KNEEL_HIP), the root on her
##   opening's line at that height (the shaft tilted to it as needed). Off: his standing crouch, and unfplap's pose for
##   her.
## - Each frame: the root wanted, the pose's offset easing his body to it (its part along his facing drives his pelvis:
##   the strokes), corrected by what the drawn root showed against the plan the frame before (the pelvis's tuck moves it);
##   his forelegs planted, his head leaned from the root of his neck (mount_pose.gd's lean shares) to rest over her face, or
##   with F to her lips (his upper lip to hers, LIP_STANDOFF out along her face's line), the neck yawed and the head rolled
##   so the muzzles meet at their tips; the member aimed at the tip's place from where the drawn root will be; the
##   penetration to the parts; her body answering his strokes with a small rock (HER_ROCK_SHARE, her hips kept still).
## - F in the head view: the kiss, eased in and out (kiss_ease) (one kiss touch for her readiness when his mouth reaches
##   hers, as unfplap's kiss gives); his lids half closed, hers closed, and their eyes on each other while it lasts
##   (KISS_LIDS, KISS_LIDS_HER).
##   The game's kiss is not started on the bed (it would turn her head by its own rules); her head comes to him by G.
## - Her tail laid out from between his legs onto the mattress; his tail hung down behind him over his hocks.
## - The act's end: the standing mount's end (pose faded, collisions, controls, camera and keys given back), her layers
##   faded, and his rig back where it stood when the act began.

const BED_POSE := preload("res://mods/unfplap_stallion/bed_pose.gd")
const HER_BED := preload("res://mods/unfplap_stallion/her_bed.gd")
const HER_LOOK := preload("res://mods/unfplap_stallion/her_bed_look.gd")
const POSE_NODE_SCRIPT := "res://mods/unfplap/poses/skeleton_pose.gd"

## His body pitched nose-down on the bed (radians, the rear's sign): standing over her; kneeling.
const BED_PITCH := -0.10
const KNEEL_PITCH := 0.0
## How far his body may come down on bent hind legs standing (m, times his size).
const CROUCH_MAX := 0.2
## Kneeling (C): his hip joints this high over the mattress (m, times his size); each hock this far back of its hip joint
## and out from it, and this high (the leg's own thickness); the hoof's tip resting this high; a hock planted again once its
## hip joint has drifted this far from where it was planted under (all m, times his size).
const KNEEL_HIP := 0.31
const KNEEL_BACK := 0.06
const KNEEL_OUT := 0.02
const HOCK_LIFT := 0.035
const TOE_LIFT := 0.015
const KNEEL_REPLANT := 0.06
## His fore hooves this far outside her shoulders (m, times her size), beside her chest; with A beside her ribs, this far
## back of her shoulders toward her hips; each within this share of his foreleg's reach of his shoulder.
const FORE_OUT := 0.12
const FORE_BACK := 0.11
const FORE_REACH := 0.94
## His muzzle this far above her mouth while he does not kiss (m, times his size); the kiss eases in and out over KISS_EASE
## (s; smoothstepped: kiss_ease; as the game's own kiss, 0.6 s); the head's roll for the kiss (radians) so the muzzles pass
## beside each other.
const REST_ABOVE := 0.10
const KISS_EASE := 0.6
const KISS_ROLL := 0.40
## The kiss's mouth points stop this far apart (m, times his size): the inner mouths sit behind the lips. (Without lip
## points only: see LIP_STANDOFF.)
const KISS_STANDOFF := 0.012
## The kiss meets at the lips: his upper lip (the head rig's upper lip at rest, as the game's own mouth point for a mare
## takes it, carried in his head bone's frame) to hers, this far out from hers along her face's line (her head joint to
## her lip: steady; the line between the two mouths swings with his strokes, and the goal would with it). Meeting at the
## inner mouths, his muzzle would run on past her lips into her snout, his nose at her eye.
const LIP_STANDOFF := 0.008
## The eyes with the kiss: his half-closed to KISS_LIDS (hers: KISS_LIDS_HER) by the kiss's share through the game's
## expressions (its own kiss closes hers so: pony_affection.gd's touch "affection"), and each pony's eyes turned to the
## other's (left alone, her eyes rolled up past him and his stared ahead along the player's view). The game writes each
## pony's eye target and lids every physics tick just before its head rig's update, and unfplap's act stare holds her
## lids over any touch: so a feeder (her_bed_look.gd) on each head rig, just before its eye motion, hands on the aim and
## a floor for the lids.
const KISS_LIDS := 0.55
## Her eyes close with the kiss (half closed, her lid slants like a frown and she seems to glare through the kiss): fully
## down over HER_LIDS_EASE (s, smoothstepped) once the kiss is HER_LIDS_FROM of the way in, open again as F is let go.
const KISS_LIDS_HER := 1.0
const HER_LIDS_EASE := 0.3
const HER_LIDS_FROM := 0.4
const KISS_FACE := "stallion_bed_kiss"
## With the kiss his head may turn nose-up on its own joint by up to this (radians) where his lean alone leaves his muzzle
## short of her mouth (bed_pose.gd's stretch; a taller mare's mouth lies past his lean's reach).
const STRETCH_MOST := 0.8
## Her reach with F (G) goes to this far above his mouth (m, times her size): she rises to him, so the kiss meets higher and
## his head bows less steeply (reaching her mouth low and far, his face would pitch down 80 degrees).
const KISS_LIFT := 0.03
## Her gaze with F (G): this share of the way from his eyes to his mouth (aimed right at his mouth, her neck would crane
## steeply; her neck's own reach brings her mouth the rest of the way).
const GAZE_KISS_SHARE := 0.5
## Her body answering his strokes, a little: her spine moved toward her head by this share of his stroke (the
## part of his pelvis's travel left once its slow part is taken off), at most HER_ROCK_MOST (m, times her size); her hips
## stay where they are, so the contact is not moved (her_bed.gd); HER_ROCK_KISS of it while they kiss (her head rocks
## with her body, his follows hers).
const HER_ROCK_SHARE := 0.6
const HER_ROCK_MOST := 0.018
const HER_ROCK_KISS := 0.5
## The act camera's head view: beside the two heads on his right, this far out and up (m, times his size).
const HEAD_CAM_OUT := 0.62
const HEAD_CAM_UP := 0.05
## Her opening as unfplap tells it, carried in her frame and taken as the median of the last OPENING_MEDIAN readings (one
## reading in three can sit about 8 cm off the other two, which shook his pelvis every third frame).
const OPENING_MEDIAN := 5
## The resting lean (no F) goes no further than this (radians): he looks down at her, the kiss leans the rest of the way.
const REST_LEAN_MOST := 0.6
## The contact: the offset's easing (s) and the drawn root's bias against the plan, learned over BIAS_TAU (s).
const BED_OFFSET_TAU := 0.015
const BIAS_TAU := 0.08
## Her tail laid out on the mattress (her hair rig's tail): this far aside of straight back (radians): straight back, it
## runs out along the mattress between his legs, clear of both (aside it would cross a hind leg, toward her head a
## foreleg).
const HER_TAIL_SIDE := 0.0
## Frames of ACTIVE before he is set on the bed.
const BED_SETTLE_FRAMES := 20
## Placed once track() has spoken; past this many frames of ACTIVE without it, on her pose as it stands.
const TRACK_WAIT_FRAMES := 240

## The four switches (see above).
var sw_spread := true
var sw_her_forelegs := true
var sw_gaze := true
var sw_kneel := false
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
## For tests and debugging: his crouch or kneel drop (m), the fore hooves' goals, her chest point, the kiss gap, the
## kiss's share.
var crouch := 0.0
var fore_goals: Array[Vector3] = [Vector3.INF, Vector3.INF]
var her_chest := Vector3.INF
var bed_kiss_gap := -1.0
var kiss_amount := 0.0
## The kiss's share eased (smoothstep of kiss_amount) for everything it moves: the heads, her forelegs, the eyes.
var kiss_ease := 0.0
## Her eyes' closing with the kiss (0 to 1, before its smoothstep).
var her_lids_amount := 0.0
var _cannon := -1.0
var _her_arms := PackedInt32Array()
var _bed_kiss_touched := false
## Kneeling: his hip joints' midpoint and each one in his body's space (standing), the hocks' places (world), the hind
## cannon's length (world), his foreleg's reach (world).
var _hip_local := Vector3.ZERO
var _hips_local: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var kneel_hocks := PackedVector3Array()
var _hind_cannon := 0.18
var _arm_reach := 0.22
## The contact's learning: the plan for the root last frame and the drawn root's bias against it.
var _plan_last := Vector3.INF
var _bias := Vector3.ZERO
## Her layers: her pose (A, B), the gaze feeder (G), her tail laid out.
var her_layer: Node
var her_look: Node
var her_tail: Node
## Her body's physics interpolation as it was before the act (given back at its end). On the bed her body's node steps
## between three places, one each physics step (3.5 to 6 cm apart), while her bones are posed against each new place:
## interpolated, she would be drawn at the step before with the bones of the step now, displaced every third frame (a
## visible shimmer). Off for the act, she is drawn where her bones were posed.
var _her_interp := -1
## Her opening's last readings in her frame (and its normal's), for the median; the raw last of each unfplap call (world).
var _open_hist := PackedVector3Array()
var _normal_hist := PackedVector3Array()
var aim_open := Vector3.INF
var track_open := Vector3.INF
## His upper lip in his head bone's frame (INF without one), the lips' gap now (m; -1 without lip points), the lids' touch
## records (per pony) and the kiss's eye feeders (her_bed_look.gd on her head rig and on his; null until the first kiss).
var _lip_in_head := Vector3.INF
var bed_lip_gap := -1.0
var _her_lids := {}
var _his_lids := {}
var _eye_feeds: Array = [null, null]
## For tests and debugging: this frame's root wanted, the root the pose is given, the tip's place, the shaft length used.
var trace_root_want := Vector3.INF
var trace_root_model := Vector3.INF
var trace_tip_want := Vector3.INF
var trace_length := 0.0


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
	kiss_amount = 0.0
	kiss_ease = 0.0
	her_lids_amount = 0.0
	_bed_kiss_touched = false
	kneel_hocks = PackedVector3Array()
	_plan_last = Vector3.INF
	_bias = Vector3.ZERO
	_open_hist = PackedVector3Array()
	_normal_hist = PackedVector3Array()
	bed_lip_gap = -1.0
	_her_lids = {}
	_his_lids = {}
	_free_eye_feeds()
	super(provider_node, rig_node)
	if not active:
		return
	_lip_in_head = lip_rest_in_head(avatar, skeleton, _his_head)
	_read_switches()
	# The act camera is moved each frame from its own _process: the game's physics interpolation (on) would show it a
	# physics step late, in steps (a jump every third frame); off, as Stallion Parts' orbit camera has it.
	if is_instance_valid(camera):
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The bed's own pose in place of the standing one (same name, which tests look for).
	if is_instance_valid(pose):
		var limits: Variant = pose.get("limits")
		var head_only: Variant = pose.get("reach_head_only")
		skeleton.remove_child(pose)
		pose.queue_free()
		pose = BED_POSE.new()
		pose.name = "StallionMountPose"
		pose.mount = self
		pose.set("limits", limits)
		pose.set("reach_head_only", head_only)
		skeleton.add_child(pose)
		skeleton.move_child(pose, skeleton.get_child_count() - 1)
	# No standing squat on the bed: its layer (added at the frame's end by the standing begin) stays idle, weight 0.
	_her_arms = PackedInt32Array()
	if is_instance_valid(mare_skel):
		for side: String in ["L", "R"]:
			_her_arms.append(mare_skel.find_bone("pony_upperArm_" + side))
	_measure_limbs()
	if is_instance_valid(mare):
		_her_interp = mare.physics_interpolation_mode
		mare.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if is_instance_valid(provider) and "act_pose" in provider:
		provider.set("act_pose", "missionary")
	_her_layers_begin.call_deferred()


## The four switches: Stallion Parts' tuning "bed" (spread, her_forelegs, gaze, kneel), then, for tests, the provider's
## "bench_bed_switches" meta (the letters of the ones on: "A", "B", "G", "C"; "" for none).
func _read_switches() -> void:
	var main_node: Variant = provider.get("main") if is_instance_valid(provider) else null
	var table: Variant = (main_node as Object).get("tuning") if main_node is Object else null
	var bed_table: Variant = (table as Dictionary).get("bed") if table is Dictionary else null
	if bed_table is Dictionary:
		var t := bed_table as Dictionary
		sw_spread = bool(t.get("spread", sw_spread))
		sw_her_forelegs = bool(t.get("her_forelegs", sw_her_forelegs))
		sw_gaze = bool(t.get("gaze", sw_gaze))
		sw_kneel = bool(t.get("kneel", sw_kneel))
	if is_instance_valid(provider) and provider.has_meta("bench_bed_switches"):
		var on := str(provider.get_meta("bench_bed_switches")).to_upper()
		sw_spread = on.contains("A")
		sw_her_forelegs = on.contains("B")
		sw_gaze = on.contains("G")
	# Never the kneel: his hind hooves stay planted on the mattress.
	sw_kneel = false


## His hind cannon's length and his foreleg's reach (world), from his skeleton's rest.
func _measure_limbs() -> void:
	var s := _scale()
	var tarsal := skeleton.find_bone("pony_tarsal_L")
	var toe := skeleton.find_bone("pony_hoof_L_end")
	if tarsal >= 0 and toe >= 0:
		_hind_cannon = skeleton.get_bone_global_rest(tarsal).origin.distance_to(skeleton.get_bone_global_rest(toe).origin) * s
	var arm := skeleton.find_bone("pony_upperArm_L")
	var fore := skeleton.find_bone("pony_lowerArm_L")
	var wrist := skeleton.find_bone("pony_wrist_L")
	if arm >= 0 and fore >= 0 and wrist >= 0:
		var r0 := skeleton.get_bone_global_rest(arm).origin
		var r1 := skeleton.get_bone_global_rest(fore).origin
		var r2 := skeleton.get_bone_global_rest(wrist).origin
		_arm_reach = (r0.distance_to(r1) + r1.distance_to(r2)) * s


## Her layers once the act's own modifiers are on her skeleton: her pose (A, B) last; the gaze feeder (G) just before
## unfplap's pose node; her tail laid out on her hair rig.
func _her_layers_begin() -> void:
	if not active or not is_instance_valid(mare_skel):
		return
	if sw_spread or sw_her_forelegs or sw_gaze:
		her_layer = HER_BED.new()
		her_layer.name = "StallionBedHer"
		her_layer.set("spread", sw_spread)
		her_layer.set("forelegs", sw_her_forelegs)
		mare_skel.add_child(her_layer)
	if sw_gaze:
		_her_look_begin()
	# Her tail is laid by this layer on the bed; the standing act's clearing stays idle (weight 0).
	var hair: Variant = mare.get("hair_skeleton")
	if hair is Skeleton3D and is_instance_valid(hair) and (hair as Skeleton3D).find_bone("mTail1") >= 0 and ResourceLoader.exists(TAIL_SCRIPT):
		her_tail = (load(TAIL_SCRIPT) as Script).new()
		her_tail.name = "StallionBedHerTail"
		her_tail.set("tail_side", HER_TAIL_SIDE)
		her_tail.set("hang", -1.0)
		(hair as Skeleton3D).add_child(her_tail)


## The gaze feeder (G) just before unfplap's missionary pose node on her skeleton, once that node is there.
func _her_look_begin() -> void:
	if is_instance_valid(her_look) or not is_instance_valid(mare_skel):
		return
	var pose_node: Node = null
	for child: Node in mare_skel.get_children():
		var script := child.get_script() as Script
		if script != null and script.resource_path == POSE_NODE_SCRIPT:
			pose_node = child
			break
	if pose_node == null:
		return
	her_look = HER_LOOK.new()
	her_look.name = "StallionBedLook"
	her_look.set("pose_node", pose_node)
	mare_skel.add_child(her_look)
	mare_skel.move_child(her_look, pose_node.get_index())


func end() -> void:
	var was_placed := active and bed_placed
	super()
	bed_placed = false
	# The kiss's lids and eyes given back (the act may end with F still held).
	kiss_amount = 0.0
	kiss_ease = 0.0
	her_lids_amount = 0.0
	_eyes_tick()
	_free_eye_feeds()
	for node: Node in [her_layer, her_tail]:
		if is_instance_valid(node):
			node.call("fade_out", BLEND_S)
	her_layer = null
	her_tail = null
	if is_instance_valid(her_look):
		her_look.queue_free()
	her_look = null
	if _her_interp >= 0 and is_instance_valid(mare):
		mare.physics_interpolation_mode = _her_interp as Node.PhysicsInterpolationMode
		mare.reset_physics_interpolation()
	_her_interp = -1
	# (Not while the world is being taken down: a mount freed with it ends from its _exit_tree.)
	if was_placed and is_instance_valid(rig) and rig.is_inside_tree() and _start.origin.is_finite():
		rig.global_transform = _start
		_yaw = _start.basis.get_euler().y
		rig.reset_physics_interpolation()


func on_aim(normal_in: Vector3, opening_in: Vector3) -> void:
	aim_open = opening_in
	super(normal_in, opening_in)


func on_track(target: Vector3, rear_dir: Vector3, penetration_m: float, mare_anchor: Node3D) -> void:
	track_open = target
	super(target, rear_dir, penetration_m, mare_anchor)


## Her opening and normal now for the bed: unfplap's, carried in her frame, the per-axis median of the last OPENING_MEDIAN
## readings; before unfplap has spoken, the standing mount's estimate.
func _bed_opening() -> Array:
	if _open_hist.is_empty() or not is_instance_valid(mare):
		return _opening_now()
	return [mare.global_transform * _median3(_open_hist), (mare.global_basis * _median3(_normal_hist)).normalized()]


func _push_reading(hist: PackedVector3Array, reading: Vector3) -> PackedVector3Array:
	hist.append(reading)
	while hist.size() > OPENING_MEDIAN:
		hist.remove_at(0)
	return hist


static func _median3(hist: PackedVector3Array) -> Vector3:
	if hist.is_empty():
		return Vector3.INF
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for v: Vector3 in hist:
		xs.append(v.x)
		ys.append(v.y)
		zs.append(v.z)
	xs.sort()
	ys.sort()
	zs.sort()
	var m := hist.size() / 2
	return Vector3(xs[m], ys[m], zs[m])


func _frame(delta: float) -> void:
	_frames += 1
	if tracked and opening.is_finite() and normal != Vector3.ZERO and is_instance_valid(mare):
		var inv := mare.global_transform.affine_inverse()
		_open_hist = _push_reading(_open_hist, inv * opening)
		_normal_hist = _push_reading(_normal_hist, inv.basis * normal)
	var her := _bed_opening()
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
	rear = move_toward(rear, KNEEL_PITCH if sw_kneel else BED_PITCH, delta * 0.5)
	var natural := _bed_natural_height()
	var root_want: Vector3
	if sw_kneel:
		var drop := _kneel_drop()
		root_want = _root_on_height(at, out, length, depth, natural - drop)
		crouch = drop
	else:
		root_want = _bed_root_want(at, out, length, depth, natural)
		crouch = maxf(natural - root_want.y, 0.0)
	var root_now := _root_at(rear)
	# The drawn root against last frame's plan (the pelvis's tuck and the frame's lag move it), learned and taken off.
	var drawn: Vector3 = provider.call("root_world")
	if drawn.is_finite() and _plan_last.is_finite():
		_bias = _bias.lerp(drawn - _plan_last, 1.0 - exp(-delta / BIAS_TAU))
	var miss := root_want - root_now - _bias
	offset = offset.lerp(miss, 1.0 - exp(-delta / BED_OFFSET_TAU))
	var plan := root_now + offset
	var drawn_next := drawn + (plan - _plan_last) if drawn.is_finite() and _plan_last.is_finite() else plan + _bias
	_plan_last = plan
	root_error = (root_want - (plan + _bias)).length()
	trace_root_want = root_want
	trace_root_model = plan
	trace_length = length
	var posed := is_instance_valid(pose)
	if posed and _plant_wait >= 0:
		_plant_wait -= 1
		if _plant_wait < 0:
			pose.call("reset_plants")
	if posed:
		if sw_kneel:
			_kneel_plants()
		_fore_goals()
		pose.set("rear", rear)
		pose.set("offset", offset)
		pose.set("clasp_l", fore_goals[0])
		pose.set("clasp_r", fore_goals[1])
		pose.set("fold_dir", Vector3.DOWN)
		pose.set("kneel", sw_kneel)
		pose.set("kneel_hocks", kneel_hocks)
		var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
		var tilt := asin(clampf((HOCK_LIFT - TOE_LIFT) * _scale() / maxf(_hind_cannon, 0.01), -0.5, 0.5))
		pose.set("kneel_back", (-fwd * cos(tilt) + Vector3.DOWN * sin(tilt)).normalized())
		pose.call("blend_toward", 1.0, delta / BLEND_S)
	var tip_want := at - out * depth
	trace_tip_want = tip_want
	if drawn_next.is_finite():
		provider.call("act_aim", (tip_want - drawn_next).normalized(), aim_weight)
	provider.call("act_contact", penetration if ready else 0.0)
	if depth_used <= 0.0 and bool(provider.call("fluid_waiting")):
		_leak()
	# (The game camera is left where the game keeps it: the bed starts no game kiss, and carried on his muzzle through
	# the kiss's lean, it would drag his body after it.)
	_kiss_tick()
	_her_tick()
	_eyes_tick()
	_tails_tick()


## Waiting for the bed: unfplap's bed frame, the act ACTIVE (its pose has eased in by then, in POSING_IN) for
## BED_SETTLE_FRAMES, and her opening told (or TRACK_WAIT_FRAMES of ACTIVE without it); then placed. `wait_reason` says what
## it waits for (for tests and debugging).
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


## His rig on the mattress, turned as her body lies (toward her head), so that pitched as he will be his root is where the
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
	var femurs: Array[Vector3] = []
	for side: String in ["L", "R"]:
		var bone := skeleton.find_bone("pony_femur_" + side)
		femurs.append(inv * (skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin) if bone >= 0 else _hinge_local)
	_hips_local = femurs
	_hip_local = (femurs[0] + femurs[1]) * 0.5
	_measure_cannon()
	var pitch := KNEEL_PITCH if sw_kneel else BED_PITCH
	var basis := Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _scale())
	var natural := mattress_y + _local_root(pitch).y * _scale()
	var want: Vector3
	if sw_kneel:
		var hip_y := mattress_y + _local_hip(pitch).y * _scale()
		want = _root_on_height(at, out, length, depth, natural - (hip_y - (mattress_y + KNEEL_HIP * _scale())))
	else:
		want = _bed_root_want(at, out, length, depth, natural)
	var place := want - basis * _local_root(pitch)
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
	kneel_hocks = PackedVector3Array()
	_plan_last = Vector3.INF
	_bias = Vector3.ZERO
	_placed = false
	bed_placed = true
	bed_count += 1
	placed_count += 1


## His root's height above the mattress standing on it, at the rear now (world y).
func _bed_natural_height() -> float:
	return avatar.global_position.y + _local_root(rear).y * _scale()


## His hip joints' midpoint in his body's space with the body reared by `theta` (as _local_root is).
func _local_hip(theta: float) -> Vector3:
	return _hinge_local + Basis(Vector3.RIGHT, theta) * (_hip_local - _hinge_local)


## How far his body comes down for his hip joints to sit KNEEL_HIP over the mattress (m, world).
func _kneel_drop() -> float:
	var hip := avatar.global_position.y + _local_hip(rear).y * _scale()
	return hip - (mattress_y + KNEEL_HIP * _scale())


## Where his root should be standing: on her opening's normal, the shaft's length out less the depth, when his body can
## come down that far (CROUCH_MAX at most); lower than that, at his lowest with the shaft tilted down to the tip's place;
## higher than he stands, at his standing height with the shaft tilted up to it.
func _bed_root_want(at: Vector3, out: Vector3, length: float, depth: float, natural: float) -> Vector3:
	var on_line := at + out * (length - depth)
	var lowest := natural - CROUCH_MAX * _scale()
	var height := clampf(on_line.y, lowest, natural)
	if absf(height - on_line.y) < 1e-4:
		return on_line
	return _root_on_height(at, out, length, depth, height)


## The root at `height` (world y), the shaft's length from the tip's place, back along her opening's level line.
func _root_on_height(at: Vector3, out: Vector3, length: float, depth: float, height: float) -> Vector3:
	var tip := at - out * depth
	var back := Vector3(out.x, 0.0, out.z)
	back = back.normalized() if back.length_squared() > 1e-6 else -_her_forward()
	var rise := clampf(height - tip.y, -length, length)
	var flat := sqrt(maxf(length * length - rise * rise, 0.0))
	return tip + back * flat + Vector3.UP * rise


## Kneeling: each hock's place on the mattress, back of and a little out from its hip joint (his body's plan for this
## frame), planted again once a hip joint drifts KNEEL_REPLANT from where its hock was planted under.
func _kneel_plants() -> void:
	var s := _scale()
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := forward.cross(Vector3.UP).normalized()
	var hips: Array[Vector3] = []
	var body := Transform3D(Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * s), avatar.global_position + offset)
	for k in 2:
		hips.append(body * (_hinge_local + Basis(Vector3.RIGHT, rear) * (_hips_local[k] - _hinge_local)))
	var again := kneel_hocks.size() != 2
	if not again:
		for k in 2:
			var want := hips[k] - forward * KNEEL_BACK * s
			if Vector2(want.x - kneel_hocks[k].x, want.z - kneel_hocks[k].z).length() > KNEEL_REPLANT * s:
				again = true
	if not again:
		return
	kneel_hocks = PackedVector3Array()
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var spot := hips[k] - forward * KNEEL_BACK * s + right * side * KNEEL_OUT * s
		kneel_hocks.append(Vector3(spot.x, mattress_y + HOCK_LIFT * s, spot.z))


## His fore hooves' goals: on the mattress beside her chest (outside her shoulders by FORE_OUT), or with A beside her ribs
## (FORE_BACK toward her hips), the knee (wrist bone) the cannon's length above the hoof (bed_pose.gd brings it there and
## lays the cannon down); with A each within FORE_REACH of his foreleg's reach of his shoulder as drawn.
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
	var centre := her_chest - forward * (FORE_BACK * _her_scale() if sw_spread else 0.0)
	var arms: Variant = pose.get("posed_arms") if is_instance_valid(pose) else null
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var spot := centre + right * side * half
		var goal := Vector3(spot.x, mattress_y + lift, spot.z)
		if sw_spread and arms is PackedVector3Array and (arms as PackedVector3Array).size() == 2 and (arms as PackedVector3Array)[k].is_finite():
			# Within his reach: slid back toward him along his facing until it is.
			var arm: Vector3 = (arms as PackedVector3Array)[k]
			var reach := FORE_REACH * _arm_reach
			var d := goal - arm
			var across := d - forward * d.dot(forward)
			if across.length() < reach and d.length() > reach:
				var ahead := sqrt(maxf(reach * reach - across.length_squared(), 0.0))
				goal = arm + across + forward * minf(ahead, d.dot(forward))
		fore_goals[k] = goal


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


## F in the head view: the kiss eased in (KISS_EASE): his lean solved to her mouth, the head rolled so the muzzles pass
## beside each other, one kiss touch for her readiness when his mouth reaches hers; at rest his muzzle REST_ABOVE over hers.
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
	kiss_amount = move_toward(kiss_amount, 1.0 if held else 0.0, get_process_delta_time() / KISS_EASE)
	kiss_ease = kiss_amount * kiss_amount * (3.0 - 2.0 * kiss_amount)
	her_lids_amount = move_toward(her_lids_amount, 1.0 if held and kiss_amount >= HER_LIDS_FROM else 0.0, get_process_delta_time() / HER_LIDS_EASE)
	var hers := _bed_her_mouth()
	bed_kiss_gap = hers.distance_to(_mouth()) if hers.is_finite() else -1.0
	var her_lip := _bed_her_lip()
	var line: Vector3 = her_layer.get("posed_face") if is_instance_valid(her_layer) else Vector3.ZERO
	var lips := _lip_in_head.is_finite() and her_lip.is_finite() and line.length_squared() > 0.5
	bed_lip_gap = her_lip.distance_to(_head_world() * _lip_in_head) if lips else -1.0
	# The kiss's reach is told by the lips where there are lip points (the inner mouths stay a muzzle's length apart).
	var gap := bed_lip_gap if lips else bed_kiss_gap
	if held and gap >= 0.0:
		kiss_gap = gap
		kiss_min_gap = gap if kiss_min_gap < 0.0 else minf(kiss_min_gap, gap)
		if not _bed_kiss_touched and gap <= KISS_REACH * _scale() and str(provider.call("act_state")) == "ACTIVE":
			_bed_kiss_touched = true
			if _kiss_touch():
				kiss_touches += 1
	if not is_instance_valid(pose) or not hers.is_finite() or not _mouth_in_head.is_finite():
		return
	var rest_above := REST_ABOVE
	if caressing() and not held:
		# The caress: his head bobbing down close over hers and back.
		rest_above = lerpf(REST_ABOVE, REST_ABOVE * 0.4, _caress_bob())
	var rest := hers + Vector3.UP * rest_above * _scale()
	var meet := hers
	var reach_local := _mouth_in_head
	if lips:
		# Lips to lips, out along her face's steady line; his reach point slides from his inner mouth to his lip with the kiss.
		meet = her_lip + line * LIP_STANDOFF * _scale()
		reach_local = _mouth_in_head.lerp(_lip_in_head, kiss_ease)
	else:
		var mine := _mouth()
		meet = hers + (mine - hers).normalized() * KISS_STANDOFF * _scale() if mine.distance_to(hers) > 1e-4 else hers
	pose.set("lean_most", lerpf(REST_LEAN_MOST, 1.3, kiss_ease))
	pose.set("head_goal", Vector3.INF)
	pose.set("head_yaw", false)
	pose.set("lean_goal", rest.lerp(meet, kiss_ease))
	pose.set("kiss_roll", KISS_ROLL * kiss_ease)
	pose.set("stretch_most", STRETCH_MOST * kiss_ease)
	pose.set("mouth_local", reach_local)
	pose.set("eye_local", _eye_in_head)


## Her mouth for the kiss: her inner mouth as her layer drew it (her head's reach included), else the game's mouth point.
func _bed_her_mouth() -> Vector3:
	if is_instance_valid(her_layer):
		var drawn: Variant = her_layer.get("posed_mouth")
		if drawn is Vector3 and (drawn as Vector3).is_finite():
			return drawn
	return _her_mouth()


## Her upper lip for the kiss as her layer drew it (her head's reach and roll included); INF without it.
func _bed_her_lip() -> Vector3:
	if is_instance_valid(her_layer):
		var drawn: Variant = her_layer.get("posed_lip")
		if drawn is Vector3 and (drawn as Vector3).is_finite():
			return drawn
	return Vector3.INF


## A body's upper lip in its head bone's frame (`head_bone` on `skel`): its head rig's upper lip bone (mFaceLipUpperCenter,
## which the game's own mouth point for a mare reads; else the nose base) at rest, carried from the head rig's mHead into
## the body's head bone by the rest relation the game's neck link pins them with (as mouth_rest_in_head). INF without one.
static func lip_rest_in_head(body: Node3D, skel: Skeleton3D, head_bone: int) -> Vector3:
	var head: Variant = body.get("head") if is_instance_valid(body) else null
	var head_skel: Variant = (head as Object).get("skeleton") if head is Object and is_instance_valid(head) else null
	if not (head_skel is Skeleton3D) or not is_instance_valid(skel) or head_bone < 0:
		return Vector3.INF
	var hs := head_skel as Skeleton3D
	var m_head := hs.find_bone("mHead")
	var lip := hs.find_bone("mFaceLipUpperCenter")
	if lip < 0:
		lip = hs.find_bone("mFaceNoseBase")
	if m_head < 0 or lip < 0:
		return Vector3.INF
	var head_rest := hs.get_bone_global_rest(m_head)
	var link := (skel.global_transform * skel.get_bone_global_rest(head_bone)).affine_inverse() * (hs.global_transform * head_rest)
	return link * (head_rest.affine_inverse() * hs.get_bone_global_rest(lip).origin)


## The eyes with the kiss (KISS_LIDS): each pony's lids by the kiss's share, and each one's eyes turned to the other's;
## everything given back once the kiss has eased out.
func _eyes_tick() -> void:
	var k := kiss_ease if bed_placed else 0.0
	var her_k := her_lids_amount * her_lids_amount * (3.0 - 2.0 * her_lids_amount) if bed_placed else 0.0
	_kiss_lids(mare, her_k, _her_lids, KISS_LIDS_HER)
	_kiss_lids(avatar, k, _his_lids, KISS_LIDS)
	var his_eye := Vector3.INF
	var her_eye := Vector3.INF
	if k > 0.001:
		his_eye = _head_world() * _eye_in_head if _eye_in_head.is_finite() else Vector3.INF
		her_eye = _eye_world(mare)
	_feed_eyes(0, mare, his_eye, k, KISS_LIDS_HER * her_k)
	_feed_eyes(1, avatar, her_eye, k, KISS_LIDS * k)


## One pony's lids with the kiss: the game's expressions touch (KISS_FACE, as its own kiss closes hers), given back at zero.
## (unfplap's act stare overrides it on her: her eye feeder below holds the same floor.)
func _kiss_lids(body: Node, k: float, rec: Dictionary, lids: float) -> void:
	var ex: Variant = body.get("expressions") if is_instance_valid(body) else null
	if not (ex is Object) or not is_instance_valid(ex):
		rec.clear()
		return
	if k > 0.001:
		(ex as Object).call("touch", KISS_FACE, 0.25 * k, lids * k)
		rec["on"] = true
	elif rec.get("on", false):
		(ex as Object).call("release_touch", KISS_FACE)
		rec.clear()


func _free_eye_feeds() -> void:
	for feed: Variant in _eye_feeds:
		if feed is Node and is_instance_valid(feed):
			(feed as Node).queue_free()
	_eye_feeds = [null, null]


## One pony's eye feeder (her_bed_look.gd on its head rig, kept just before its eye motion): its eyes to `at` (world) by
## `k` and its lids' floor `lids`; idle (weight and floor 0) without a kiss.
func _feed_eyes(i: int, body: Node, at: Vector3, k: float, lids: float) -> void:
	var feed: Node = _eye_feeds[i] if is_instance_valid(_eye_feeds[i]) else null
	if k <= 0.001 or not at.is_finite():
		if feed != null:
			feed.set("eye_weight", 0.0)
			feed.set("lids", 0.0)
		return
	var motion: Variant = body.get("eye_motion") if is_instance_valid(body) else null
	if not (motion is Node) or not is_instance_valid(motion) or not ((motion as Node).get_parent() is Skeleton3D):
		return
	var holder := (motion as Node).get_parent() as Skeleton3D
	if feed == null or feed.get_parent() != holder:
		if feed != null:
			feed.queue_free()
		feed = HER_LOOK.new()
		feed.name = "StallionBedEyes"
		holder.add_child(feed)
		_eye_feeds[i] = feed
	var at_index := (motion as Node).get_index()
	if feed.get_index() != at_index - 1:
		holder.move_child(feed, maxi(at_index - (1 if feed.get_index() < at_index else 0), 0))
	feed.set("eyes", motion)
	feed.set("eye_point", at)
	feed.set("eye_weight", k)
	feed.set("lids", lids)


## A body's eye centre as its head rig last drew it (its eye motion's centre in mHead's frame); INF without one.
static func _eye_world(body: Node) -> Vector3:
	var head: Variant = body.get("head") if is_instance_valid(body) else null
	var hs: Variant = (head as Object).get("skeleton") if head is Object and is_instance_valid(head) else null
	var motion: Variant = body.get("eye_motion") if is_instance_valid(body) else null
	var center: Variant = (motion as Object).get("_eye_center_head") if motion is Object and is_instance_valid(motion) else null
	if not (hs is Skeleton3D) or not (center is Vector3) or (center as Vector3) == Vector3.ZERO:
		return Vector3.INF
	var bone := (hs as Skeleton3D).find_bone("mHead")
	if bone < 0:
		return Vector3.INF
	return (hs as Skeleton3D).global_transform * ((hs as Skeleton3D).get_bone_global_pose(bone) * (center as Vector3))


## Her layers each frame: her pose (A, B) given his barrel and shoulders as drawn and kept last on her skeleton; her
## gaze (G) given his eyes, his mouth as the kiss eases in.
func _her_tick() -> void:
	var w := float(pose.get("weight")) if is_instance_valid(pose) else 0.0
	if is_instance_valid(her_layer) and her_layer.is_inside_tree():
		var holder := her_layer.get_parent()
		if her_layer.get_index() != holder.get_child_count() - 1:
			holder.move_child(her_layer, holder.get_child_count() - 1)
		her_layer.set("weight", w)
		if is_instance_valid(pose):
			her_layer.set("barrel", pose.get("posed_barrel"))
			var stroke := float(pose.get("stroke_now")) * _scale() * HER_ROCK_SHARE * lerpf(1.0, HER_ROCK_KISS, kiss_ease)
			var most := HER_ROCK_MOST * _her_scale()
			her_layer.set("rock", Vector3(-sin(_yaw), 0.0, -cos(_yaw)) * clampf(stroke, -most, most))
			# Her hooves beside the base of his neck, onto his shoulders as the kiss eases in (off his jaw and throat).
			var rest: PackedVector3Array = pose.get("posed_shoulders")
			var kissing: PackedVector3Array = pose.get("posed_kiss_shoulders")
			var places := PackedVector3Array([Vector3.INF, Vector3.INF])
			for k in 2:
				if k < rest.size() and rest[k].is_finite():
					places[k] = rest[k].lerp(kissing[k], kiss_ease) if k < kissing.size() and kissing[k].is_finite() else rest[k]
			her_layer.set("shoulders", places)
		# Her head reaching up to his mouth while F is held (G); her forelegs kept clear of the kiss with F (B).
		her_layer.set("kiss_goal", _mouth() + Vector3.UP * KISS_LIFT * _her_scale() if sw_gaze else Vector3.INF)
		her_layer.set("kiss_amount", kiss_ease if sw_gaze else 0.0)
		her_layer.set("kiss_share", kiss_ease)
		her_layer.set("kiss_side", _kiss_side())
		if not (her_layer.get("mouth_local") as Vector3).is_finite() and _her_head >= 0:
			her_layer.set("mouth_local", mouth_rest_in_head(mare, mare_skel, _her_head))
		if not (her_layer.get("lip_local") as Vector3).is_finite() and _her_head >= 0:
			her_layer.set("lip_local", lip_rest_in_head(mare, mare_skel, _her_head))
	if sw_gaze and not is_instance_valid(her_look) and _frames % 30 == 0:
		_her_look_begin()
	elif is_instance_valid(her_look) and is_instance_valid(mare_skel) and her_look.get_parent() == mare_skel:
		# Kept just before unfplap's pose node (other modifiers may be added after the act begins).
		var pose_node: Variant = her_look.get("pose_node")
		if pose_node is Node and is_instance_valid(pose_node) and (pose_node as Node).get_parent() == mare_skel \
				and her_look.get_index() != (pose_node as Node).get_index() - 1:
			mare_skel.move_child(her_look, maxi((pose_node as Node).get_index() - (1 if her_look.get_index() < (pose_node as Node).get_index() else 0), 0))
	var look := Vector3.INF
	if sw_gaze and _eye_in_head.is_finite():
		var head := _head_world()
		look = (head * _eye_in_head).lerp(_mouth(), GAZE_KISS_SHARE * kiss_ease)
	if is_instance_valid(her_look):
		her_look.set("point", look if w > 0.05 else Vector3.INF)
	# Her eyes stay with her own attention (set to the same point, they would give a flat, wide-eyed stare in place of
	# her smile); the gaze feed turns only her head.


## The side his kiss roll takes his skull top to (world, unit; zero without his face points): his face line (eye to
## mouth) across the level top of his head, as bed_pose.gd turns it; her head rolls the other way (her_bed.gd).
func _kiss_side() -> Vector3:
	if not _eye_in_head.is_finite() or not _mouth_in_head.is_finite():
		return Vector3.ZERO
	var head := _head_world()
	var face := head * _mouth_in_head - head * _eye_in_head
	if face.length_squared() < 1e-8:
		return Vector3.ZERO
	face = face.normalized()
	var top := Vector3.UP - face * Vector3.UP.dot(face)
	if top.length_squared() < 1e-8:
		return Vector3.ZERO
	return face.cross(top.normalized()).normalized() * signf(KISS_ROLL)


## Her tail laid straight back on the mattress between his hind legs (HER_TAIL_SIDE), kept last on her hair rig; his
## tail hung down behind him over his hocks.
func _tails_tick() -> void:
	var w := float(pose.get("weight")) if is_instance_valid(pose) else 0.0
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	if is_instance_valid(her_tail) and her_tail.is_inside_tree():
		var holder := her_tail.get_parent()
		if her_tail.get_index() != holder.get_child_count() - 1:
			holder.move_child(her_tail, holder.get_child_count() - 1)
		her_tail.set("facing", forward)
		her_tail.set("ground_y", mattress_y)
		if float(her_tail.get("weight")) <= 0.0:
			# The side her tail lies to now (her right +1), kept for the act.
			var hair := holder as Skeleton3D
			var t1 := hair.find_bone("mTail1")
			var t3 := hair.find_bone("mTail3")
			if t1 >= 0 and t3 >= 0:
				var lean := (hair.global_transform * hair.get_bone_global_pose(t3).origin) - (hair.global_transform * hair.get_bone_global_pose(t1).origin)
				her_tail.set("side", 1.0 if lean.dot(forward.cross(Vector3.UP)) >= 0.0 else -1.0)
		her_tail.set("weight", w)
	elif is_instance_valid(tail_clear_node) and tail_clear_node.is_inside_tree():
		tail_clear_node.set("weight", w)
		tail_clear_node.set("her_right", forward.cross(Vector3.UP).normalized())
	if is_instance_valid(tail_node):
		tail_node.set("facing", forward)
		tail_node.set("ground_y", mattress_y)
		tail_node.set("weight", w)


## Drops from her opening come to rest on the mattress.
func _leak_ground() -> float:
	return mattress_y if not is_nan(mattress_y) else super()


## The act camera on the bed: "head", beside the two heads on his right, level with them, looking across both faces (the
## kiss); "under", level with the mattress at the bed's side, looking in at the contact.
func camera_targets(mode: String) -> Array:
	if not bed_placed:
		return super(mode)
	var s := _scale()
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := forward.cross(Vector3.UP).normalized()
	if mode == "under":
		var root: Vector3 = provider.call("root_world")
		var at: Vector3 = _bed_opening()[0]
		if not root.is_finite() or not at.is_finite():
			return super(mode)
		var mid := root.lerp(at, 0.5)
		return [mid + right * 1.05 * s + Vector3.UP * 0.12 * s - forward * 0.15 * s, mid]
	var mine := _mouth()
	var hers := _bed_her_mouth()
	var look := mine.lerp(hers, 0.5) if hers.is_finite() else mine
	look += Vector3.UP * 0.03 * s
	return [look + right * HEAD_CAM_OUT * s + Vector3.UP * HEAD_CAM_UP * s, look]
