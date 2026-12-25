extends Node
## His mount for one of unfplap's standing acts (run by ext/anatomy_player.gd), from encounter(true) to
## encounter(false).
## - Placement: once she stands where unfplap put her (it puts her in front of a pony player), his rig is set behind
##   her, facing as she faces, so that rearing (mount_pose.gd: as the game's supported rear, hinged at his flanks, at
##   most 65 degrees, his hind hooves planted) brings his member's root to her opening, the shaft's length out along her
##   opening's outward normal. PonyForm sets his pony at the rig. Their bodies ignore each other's collision meanwhile.
## - Each frame: her opening and its normal (unfplap's, from set_aim and track; before the first, an estimate from her
##   tail's root or hips), the rear angle that lifts his root to that height, the offset that puts it where unfplap's
##   penetration asks (the pose moves his body's bones, never the rig), his forelegs round her barrel, his head turned
##   down over her neck, the member aimed at where the tip should be, and the penetration to the parts (contact keys).
##   Before he is erect the tip waits STANDOFF short of her lips.
## - His controls are held for the act and given back as they were. The camera (act_camera.gd, desktop only), the key
##   node (act_keys.gd) and the kiss helper (act_kiss.gd) live with the mount.
## - A press of F in the head view during ACTIVE (the nuzzle) is one kiss touch for her readiness, as unfplap's own kiss
##   gives: her act's facts touch("kiss"), reached through her unfplap runtime's public act handle (runtime.act, the
##   session the input service and the debug actions read), only when the pose's controls allow a kiss. One per press
##   of F (and none for KISS_COOLDOWN_MS after a game kiss ends, unfplap's kiss restart cooldown); her readiness keeps
##   its own touch cooldown.
## - Young ponies get nothing: unfplap's acts have no young-pony rule of their own, so while one of them runs with him
##   (this mount, for unfplap's standing act and, through the scripts that extend this one, its missionary; past this
##   mount, unfplap's own mark on her body for the act) Stallion Parts hides any young pony within 14 m of her or him
##   (consent.gd: the bonus act's rule and detection, its one scan from the act's start on) and shows her again once she
##   is gone or the act's wind-down is over; only one that cannot be hidden (the scan's result, read each frame:
##   hide_failed) ends the act, through unfplap's own stop (its exit's stop, the one its running checks use when an act
##   is interrupted), which winds the act down and ends this mount through its own encounter(false); asked again every
##   YOUNG_EVERY s while it lasts, and with no exit to ask this mount, and the hider with it, keeps running. The parts
##   coming off mid-act, or his body or the provider gone, stop unfplap's act the same way before this mount ends
##   (here and in ext/anatomy_player.gd). Nothing starts again by itself. A mount freed mid-act ends first. Young
##   onlookers get no witness record of these acts (ext/eligibility_api.gd).

const POSE := preload("res://mods/unfplap_stallion/mount_pose.gd")
const CAMERA := preload("res://mods/unfplap_stallion/act_camera.gd")
const KEYS := preload("res://mods/unfplap_stallion/act_keys.gd")
const KISS := preload("res://mods/unfplap_stallion/act_kiss.gd")
const SQUAT := preload("res://mods/unfplap_stallion/her_squat.gd")
const TAIL_CLEAR := preload("res://mods/unfplap_stallion/her_tail_clear.gd")
## The game's supported rear goes no higher (radians, 65 degrees).
const MAX_REAR := 1.1344640
## The mount, low over her back: reared MOUNT_REAR, his barrel and chest over her croup and back; the member angles up
## as steeply as MAX_TILT to reach her opening; only past that he rears more (to MOUNT_REAR_MAX) and then his
## hindquarters rise (to MAX_LIFT, m times his size).
const MOUNT_REAR := 1.0471976
const MOUNT_REAR_MAX := 1.1344640
## More rear as he swells past erect (to MOUNT_REAR + SWELL_REAR at full): the belly clearance Stallion Parts' stage
## table needs grows from 32 degrees of hang at erect to 36 at full.
const SWELL_REAR := 0.0349066
const MAX_TILT := 1.0471976
const MAX_LIFT := 0.04
## His tail laid aside while mounted (the game's own tail motion: its aside swing, radians, positive toward his right;
## the game clamps it to its first joint's limit), on the side away from the camera underneath.
const TAIL_ASIDE := -0.9
## F held: he nuzzles her neck. No game kiss is started in the standing mount, so the kiss branch (KISS_REACH,
## KISS_LEAVE) does not run here.
const KISS_REACH := 0.1
const KISS_LEAVE := 0.15
## After a placement his feet are taken as planted this many frames on, once his pony stands at the rig.
const PLANT_FRAMES := 6
## The rear eases critically damped at this rate (1/s); the offset follows with this time constant (s).
const REAR_OMEGA := 4.0
const OFFSET_TAU := 0.05
## The pose blends in and out over this long (s).
const BLEND_S := 0.9
## Her opening before unfplap's first track(): below the root of her tail (metres, times her size); her hips bone,
## further back and down, if she has no tail chain.
const OPENING_BELOW_TAIL := 0.07
const OPENING_BACK := 0.13
const OPENING_DOWN := 0.06
## Before he is erect, the tip waits this far short of her lips (m).
const STANDOFF := 0.04
## The aim's target is the one opening unfplap's act tracks, never chosen here. A jump of it in her own frame larger
## than OPENING_JUMP between frames (m, her units) is eased at OPENING_EASE (m/s) instead of taken at once; her body's
## own motion carries the opening and is followed exactly. (unfplap eases its own swap between her openings.) Past
## OPENING_NEW it is another contact altogether (her mouth in oral, and back): taken at once.
const OPENING_JUMP := 0.02
const OPENING_EASE := 0.5
const OPENING_NEW := 0.25
## The pose's offset larger than this (m) places the rig again.
const REPLACE_AT := 0.3
## His forelegs: the hooves against her barrel, this far ahead of her hips, out to the side and down (times her size).
const CLASP_AHEAD := 0.36
const CLASP_SIDE := 0.19
const CLASP_DOWN := 0.02
## His lean eased off her: his body reared this much more (radians) and his clasp opened this far out and up (m, times
## her size), both at the full lean (LEAN_FULL, 50.8 degrees) and in proportion below it, so his lowered chest and
## forelegs press less into her back and barrel. Stallion Parts' tuning "mount": lean_rear_deg, clasp_open.
const LEAN_FULL := 0.8866272
var lean_rear := 0.0
var clasp_open := 0.0
## The nod his neck takes in oral (NOD_HEAD, radians; as mount_pose.gd's `nod`). NOD_UNDER is not used.
const NOD_HEAD := 0.45
const NOD_UNDER := 0.3
## The kiss runs in these act states; it counts as a touch in ACTIVE only; no new kiss this soon after one (ms).
const KISS_STATES := ["ACTIVE", "CLIMAX", "AFTERGLOW"]
const KISS_COOLDOWN_MS := 500
## His head held low over her neck and withers all act (HEAD_LOW), which eases the nuzzle and kiss. The pose
## (mount_pose.gd _lower_head) brings his drawn muzzle to a resting place over her crest, REST_ALONG of the way from her
## withers toward her poll and REST_CLEAR out from it (m, times her size), and keeps his face (eye to muzzle) pitched
## FACE_PITCH below level; with F held, to her crest nearest his muzzle (NUZZLE_CLEAR out: into her mane), or to her
## mouth once it comes within KISS_REACH (the kiss, his face pitched no higher than KISS_FACE_PITCH). The goal moves
## with a GOAL_TAU ease. The face pitch is the eye-to-muzzle line's (this head's big eyes sit high: standing it reads
## about -55 degrees): FACE_PITCH (about -80 degrees) bows his head well down, KISS_FACE_PITCH is the standing look. Her
## crest: her body mesh's topmost points along her neck (crest_of), carried by her neck bones as drawn (read in her
## skeleton's update). HEAD_LOW is off: none of this head lowering; his neck takes only the lean (his_nod), and the
## nuzzle uses the pose's reach (his_reach).
const HEAD_LOW := false
## Her squat (her_squat.gd): she lowers herself into a squat stance, which helps his reach and spares his neck a sharp
## bend. In this mount (not in oral) her croup comes down SQUAT_DROP (m, times her size), her hooves planted, easing in
## over SQUAT_EASE s; while she squats his rear may go as low as SQUAT_REAR (in place of MOUNT_REAR; her lower opening
## asks for less) and his face rests pitched SQUAT_FACE_PITCH (in place of FACE_PITCH): his chest lower and nearer her
## withers, his head reaches her crest with less bend. `squat` false (or the provider's "bench_no_squat" meta, set for
## tests) keeps her standing.
const SQUAT_DROP := 0.09
## His tail while mounted (at the lower rear the game's tail would stand straight out behind him, a stiff plank):
## Stallion Parts' tail layer (lie_tail.gd) hanging it TAIL_HANG (radians) off straight down, back behind him, and
## TAIL_HANG_SIDE to his left (the side TAIL_ASIDE swings it to); skipped if Stallion Parts has no such layer.
const TAIL_SCRIPT := "res://mods/stallion_parts/lie_tail.gd"
const TAIL_HANG := 0.45
const TAIL_HANG_SIDE := 0.5
## His nuzzle (F): the side of her neck below her mane (aimed into the mane, his muzzle would go to the back of her
## skull): NUZZLE_ALONG of the way from her withers to her poll along her crest, NUZZLE_BELOW down from it and
## NUZZLE_SIDE out on the side his muzzle is when F goes down (kept until it is let go: near her midline the side would
## flip from frame to frame) (m, times her size). His reach ends over her withers in every squat (his muzzle stays 2 to
## 5 cm behind them wherever along her neck it aims), so the place is the base of her neck, where he can come nearest it.
const NUZZLE_ALONG := 0.0
const NUZZLE_BELOW := 0.06
const NUZZLE_SIDE := 0.07
## NUZZLE_ALONG in use (tests may set others); the side the nuzzle keeps (1 her right, -1 her left, 0 not chosen yet).
var nuzzle_along := NUZZLE_ALONG
var nuzzle_side := 0.0
const SQUAT_EASE := 1.0
const SQUAT_REAR := 0.7854
## Her spread squat lowers her whole body, her withers with her opening: his rear may go as low as SQUAT_REAR_SPREAD then,
## or his chest stays high over her lowered withers (at the 45 degree floor his neck base would sit 0.38 m above them).
const SQUAT_REAR_SPREAD := 0.5236
const SQUAT_FACE_PITCH := -1.05
const REST_ALONG := 0.25
const REST_CLEAR := 0.05
const NUZZLE_CLEAR := 0.02
const FACE_PITCH := -1.40
const KISS_FACE_PITCH := -0.96
const GOAL_TAU := 0.25
const RUNTIME_SCRIPT := "res://mods/unfplap/runtime.gd"
## A young pony near who cannot be hidden: unfplap's stop asked again every YOUNG_EVERY s while that lasts.
const YOUNG_EVERY := 0.5
var _young_t := 0.0
## Stallion Parts' consent node (the hider), found at the act's start.
var _consent: Object
## For tests and debugging: a timing switch; the mount's, the pose's and the camera's microseconds are added up here.
var timing := false
var spent_us := 0

var provider: Node
var rig: Node3D
var avatar: Node3D
var skeleton: Skeleton3D
var mare: Node3D
var mare_skel: Skeleton3D
var active := false
var pose: Node
var camera: Node
var keys: Node
var kiss: RefCounted
var squat := true
## The dynamic squat (her_squat.gd "blend": the spread and the bend together): her drop for this pair from where his
## member sits against her opening, worked out at his first placement: her opening's line (the shaft along her
## opening's normal) above his root as he would rear `squat_rear`, by as much as she then lowers (nothing for a mare at
## his height or under), at most `squat_drop_max` (m, times her size). Her squat takes it by the spread first (to
## `squat_spread_max` at each leg) and by the bend for the rest; she sinks as he rears onto her (her squat's weight
## follows his rear toward SQUAT_REAR) and rises as the act ends. Stallion Parts' tuning "mount" may set squat_rear_deg,
## squat_drop_max, squat_spread_max_deg and her_head ("share", the default: her head's turn shared down her neck;
## "forward": her look held forward, lifted; "": as the game leaves it).
var squat_rear := SQUAT_REAR
var squat_drop_max := 0.14
var squat_spread_max := 0.6109
var her_head := "share"
## His head over her, a natural lean in, lowered the way unfplap lowers hers: his withers and neck turned down `his_nod`
## (radians) past the game's own hold, shared over them by mount_pose.gd's nod_shares; and the nuzzle's reach: "full"
## (his head, upper and lower neck in turn toward her, from the lean) or "head" (his head alone). Stallion Parts' tuning
## "mount": his_nod_deg, his_reach.
var his_nod := 0.30
## His face's pitch held through the lean (radians above level, negative below; tuning "mount": his_face_deg, below level);
## NAN: off, the face follows the neck.
var face_keep := NAN
var his_reach := "full"
## When F holds the nuzzle and his muzzle is still more than HER_TURN_AT short of its place (m, times her size), she
## turns her head toward him, partway, over HER_TURN_S (shared down her neck: her_squat.gd TURN_*); back as F is let go.
const HER_TURN_AT := 0.04
const HER_TURN_S := 0.8
var her_turn := 0.0
## His clasp on a mare smaller than him sits as far ahead of her hips as on one his size (her hind legs stay clear of
## his forelegs); on a mare broader than him his hind hooves plant STANCE_PER_SCALE more each side per unit of her size
## past his (m).
const STANCE_PER_SCALE := 0.3
## The drop worked out for this pair (m, world; -1 before his first placement) and, for tests and debugging, the misfit
## it came from.
var dyn_drop := -1.0
var dyn_need := 0.0
## The nuzzle's place, chosen when F goes down: "ear" or "neck" (the side of her neck below her mane), whichever is
## nearer the base of his neck; and her ear as a point in her head bone's frame (from her standing rest).
var nuzzle_pick := ""
const EAR_UP := 0.075
const EAR_SIDE := 0.045
const EAR_BACK := 0.01
var squat_node: Node
var tail_node: Node
## Her tail kept clear of his chest and legs (her_tail_clear.gd: a long tail can come up through his chest), on the
## skeleton that carries her tail.
var tail_clear_node: Node
## Times her squat had to be put back last on her skeleton (a modifier added after it would undo it), for tests and
## debugging.
var squat_moved_last := 0
## unfplap's view of her opening (world), its outward normal, the penetration (m) and whether track() has spoken.
var opening := Vector3.INF
var normal := Vector3.ZERO
var penetration := 0.0
var tracked := false
## The rear angle (radians) and the body offset (world m) the pose is given; the member's aim weight (0 until erect).
var rear := 0.0
var rear_speed := 0.0
var offset := Vector3.ZERO
var aim_weight := 0.0
## For tests and debugging: the root's miss from where unfplap wants it, and how often he was placed.
var root_error := 0.0
var placed_count := 0
## How often his yaw had to be put back, and why he was placed again (her body turned from him; his root too far from
## where the shaft needs it), for tests and debugging.
var yaw_fixes := 0
var replaced_turn := 0
var replaced_miss := 0
## The tip's depth past her lips the mount used this frame (negative: the standoff before he is erect).
var depth_used := 0.0
## unfplap's opening in her frame as the aim uses it (eased only through a jump), and for tests and debugging the largest
## jump seen between frames (m, her units) and the frames eased.
var _open_local := Vector3.INF
var opening_jump_max := 0.0
var opening_eased := 0
var _controls_before: Variant = null
var _excepted: Array = []
var _placed := false
var _frames := 0
var _hinge_local := Vector3.ZERO
var _root_local := Vector3.ZERO
var _yaw := 0.0
var _her_hips := -1
var _her_tail := -1
var _her_neck := -1
## For tests: a rear angle (radians) to hold instead of the mounting angle; NAN for none.
var rear_override := NAN
## For tests: a nod (radians) to hold instead of `his_nod`; NAN for none.
var nod_override := NAN
## For tests: his head held as the neck's bend and nod leave it (no reach, no lowering), whatever F does.
var hold_v4 := false
## Her body's facing must hold still this long (s) before he is placed; past TURN_REPLACE (radians) from his, he is
## placed again.
const STILL_FOR := 0.25
const TURN_REPLACE := 0.14
var _yaw_seen := NAN
var _still_t := 0.0
## Clear of her when standing: his chest (CHEST_PAD m ahead of the base of his neck) CLEAR_GAP m behind her opening.
## Placed that far back, he rears and comes forward onto her as the rear rises (the hind hooves following); at the end
## he steps back off her that far and LEAVE_EXTRA more over LEAVE_S, easing out, while the pose fades, and only then
## are his controls and the bodies' collisions given back.
const CHEST_PAD := 0.12
const CLEAR_GAP := 0.05
const LEAVE_S := 0.8
const LEAVE_EXTRA := 0.05
var _chest_local := Vector3.INF
var _placed_at := Vector3.INF
var _approach_dir := Vector3.FORWARD
var _clear_d := 0.0
## How far back of the mounting place he stands now (m).
var approach := 0.0
var _approach_on := false
var _leaving := false
var _leave_t := 0.0
var _leave_pose: Node
var _her_head := -1
var _his_head := -1
var _flank_l := -1
var _flank_r := -1
var _kiss_held := false
var _kiss_ready_at := 0
## For tests and debugging: the kiss touches given her readiness (kisses stays 0: nothing counts it).
var kisses := 0
var kiss_touches := 0
## The caress: unfplap's A and D, which its hands (Anon's) give a pony player nothing for. Each key starts or stops
## a caress on its side, as unfplap's caress latches; while either runs, one caress touch for her readiness every
## CARESS_TOUCH_S of it (unfplap's CARESS_TOUCH_SECONDS), through her act's facts as its own caress gives one (her likes,
## dislikes and the shared touch cooldown are its readiness's own). Shown as his muzzle nuzzling her neck (standing) or
## his head bobbing close over hers (the bed). Not while X is held (unfplap's auto settings own the keys then), nor while
## typing.
const CARESS_TOUCH_S := 5.0
const CARESS_BOB_HZ := 0.7
var caress_on: Array[bool] = [false, false]
var _caress_keys: Array[bool] = [false, false]
var _caress_s := 0.0
var _caress_t := 0.0
## Caress touches given (for tests and debugging).
var caress_touches := 0
## The smack: unfplap's G and right mouse begin its hand swing even for a pony player, and its camera, which ticks a
## pony player's hands as not actionable, cancels the swing on the next frame before it lands. Each swing it begins (its
## smack's _last_ms moves) is landed here through its own instant impact (smack.gd instant: the flank's jiggle, the
## sound and one smack touch for her readiness, its likes, dislikes and cooldowns as usual). `smacks_landed` is for tests
## and debugging.
var _smack_seen := 0
var _smack_known := false
var smacks_landed := 0
## "kiss" (the game's kiss, in reach), "nuzzle" (her neck and mane), "" (F up); the least gap between their mouths
## while F is held (m).
var kiss_mode := ""
var kiss_min_gap := -1.0
var _plant_wait := -1
var _session: Object
## The game camera's view hold as the act found it (the mount keeps that camera on his muzzle: the kiss aims at it).
var _view_hold_before: Variant = null
## Her mouth to his while F is held (m; -1 otherwise).
var kiss_gap := -1.0


func _ready() -> void:
	set_process(false)
	process_priority = 5


func begin(provider_node: Node, rig_node: Node3D) -> void:
	if active:
		return
	# The mount is kept for the next act of its kind: her session is found again for this one.
	_session = null
	if _leaving:
		_finish_leave()
	provider = provider_node
	rig = rig_node
	avatar = provider.call("avatar")
	skeleton = provider.call("body_skeleton")
	mare = _find_mare()
	if not is_instance_valid(rig) or not is_instance_valid(avatar) or not is_instance_valid(skeleton) or not is_instance_valid(mare):
		return
	mare_skel = _skeleton_of(mare)
	_her_hips = mare_skel.find_bone("pony_hips") if is_instance_valid(mare_skel) else -1
	_her_tail = mare_skel.find_bone("pony_tail_01") if is_instance_valid(mare_skel) else -1
	_her_neck = mare_skel.find_bone("pony_neck1") if is_instance_valid(mare_skel) else -1
	_her_head = mare_skel.find_bone("pony_head") if is_instance_valid(mare_skel) else -1
	_his_head = skeleton.find_bone("pony_head")
	_flank_l = skeleton.find_bone("pony_flank_L")
	_flank_r = skeleton.find_bone("pony_flank_R")
	if _flank_l < 0 or _flank_r < 0:
		return
	active = true
	tracked = false
	opening = Vector3.INF
	_open_local = Vector3.INF
	opening_jump_max = 0.0
	opening_eased = 0
	normal = Vector3.ZERO
	penetration = 0.0
	rear = 0.0
	rear_speed = 0.0
	offset = Vector3.ZERO
	aim_weight = 0.0
	_placed = false
	_frames = 0
	_yaw_seen = NAN
	_still_t = 0.0
	_chest_local = Vector3.INF
	_placed_at = Vector3.INF
	_clear_d = 0.0
	approach = 0.0
	_approach_on = false
	placed_count = 0
	_kiss_held = false
	caress_on = [false, false]
	_caress_keys = [false, false]
	_caress_s = 0.0
	_smack_known = false
	_measure_mouth()
	_mouth()
	_head_goal = Vector3.INF
	_face_pitch = FACE_PITCH
	_her_mouth_in_head = Vector3.INF
	oral_active = false
	oral = 0.0
	_oral_yaw = NAN
	_crest_begin()
	_young_t = 0.0
	var main_node: Variant = provider.get("main") if is_instance_valid(provider) else null
	var consent_node: Variant = (main_node as Object).get("consent") if main_node is Object and is_instance_valid(main_node) else null
	_consent = consent_node if consent_node is Object and is_instance_valid(consent_node) and (consent_node as Object).has_method("hide_failed") else null
	_controls_before = rig.get("controls_locked")
	rig.set("controls_locked", true)
	_except(true)
	pose = POSE.new()
	pose.name = "StallionMountPose"
	pose.mount = self
	skeleton.add_child(pose)
	skeleton.move_child(pose, skeleton.get_child_count() - 1)
	squat = not (is_instance_valid(provider) and provider.has_meta("bench_no_squat"))
	_read_tuning()
	# For tests: another rear for the squat.
	if is_instance_valid(provider) and provider.has_meta("bench_squat_rear"):
		squat_rear = deg_to_rad(float(provider.get_meta("bench_squat_rear")))
	dyn_drop = -1.0
	dyn_need = 0.0
	# Without the squat, no squat layer at all.
	if squat and is_instance_valid(mare_skel):
		squat_node = SQUAT.new()
		squat_node.name = "StallionMountSquat"
		squat_node.set("drop", SQUAT_DROP * _her_scale())
		squat_node.set("limits", mare.get("joint_limits"))
		squat_node.set("mode", "blend")
		squat_node.set("total_drop", 0.0)
		squat_node.set("spread_max", squat_spread_max)
		squat_node.set("head_mode", her_head)
		# For tests: the squat's kind, the spread's width and her head's option.
		if is_instance_valid(provider) and provider.has_meta("bench_squat_mode"):
			squat_node.set("mode", str(provider.get_meta("bench_squat_mode")))
		if is_instance_valid(provider) and provider.has_meta("bench_squat_spread"):
			squat_node.set("spread", deg_to_rad(float(provider.get_meta("bench_squat_spread"))))
		if is_instance_valid(provider) and provider.has_meta("bench_head_mode"):
			squat_node.set("head_mode", str(provider.get_meta("bench_head_mode")))
		# Added at the frame's end, not during the act's start: added there along with the tail layer, it could crash the
		# engine right after the act began (_frame keeps it last).
		mare_skel.add_child.call_deferred(squat_node)
	if not (is_instance_valid(provider) and provider.has_meta("bench_no_tail_clear")):
		var tail_skel := _her_tail_skeleton()
		if is_instance_valid(tail_skel):
			tail_clear_node = TAIL_CLEAR.new()
			tail_clear_node.name = "StallionMountTailClear"
			tail_clear_node.set("him", skeleton)
			tail_clear_node.set("her_body", mare)
			tail_clear_node.set("her_scale", _her_scale())
			tail_skel.add_child.call_deferred(tail_clear_node)
	pose.set("limits", avatar.get("joint_limits"))
	pose.set("reach_head_only", his_reach != "full")
	pose.set("stance_extra", maxf(_her_scale() - _scale(), 0.0) * STANCE_PER_SCALE)
	her_turn = 0.0
	_tail_aside(true)
	call_deferred("_tail_hang_begin")
	if not _seated_vr():
		camera = CAMERA.new()
		camera.name = "StallionActCamera"
		camera.mount = self
		avatar.get_parent().add_child(camera)
		camera.call("begin")
		# Moved each frame from its own _process: the game's physics interpolation (on) would draw it a physics step behind;
		# off, as Stallion Parts' orbit camera has it.
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_view_hold_before = rig.get("view_hold")
		rig.set("view_hold", true)
	keys = KEYS.new()
	keys.name = "StallionActKeys"
	keys.mount = self
	get_tree().root.add_child(keys)
	kiss = KISS.new()
	if "act_partner" in provider:
		provider.set("act_partner", mare)
	provider.call("act_begin")
	set_process(true)


func end() -> void:
	if not active:
		return
	active = false
	set_process(false)
	_session = null
	_crest_end()
	if is_instance_valid(_reach):
		_reach.call("fade_out", BLEND_S)
	_reach = null
	if is_instance_valid(provider) and "act_pose" in provider:
		provider.set("act_pose", "")
	if is_instance_valid(provider) and "act_partner" in provider:
		provider.set("act_partner", null)
	if kiss != null:
		kiss.call("stop")
	if is_instance_valid(provider) and bool(provider.call("fluid_waiting")):
		_leak()
	if is_instance_valid(provider):
		provider.call("act_end")
	if is_instance_valid(camera):
		camera.call("finish")
		camera.queue_free()
	camera = null
	if is_instance_valid(keys):
		keys.queue_free()
	keys = null
	_tail_aside(false)
	if is_instance_valid(rig):
		if _view_hold_before != null:
			rig.set("view_hold", _view_hold_before)
		_view_hold_before = null
	if is_instance_valid(pose):
		pose.call("fade_out", BLEND_S)
	_leave_pose = pose
	pose = null
	if is_instance_valid(squat_node):
		squat_node.call("fade_out", BLEND_S)
	squat_node = null
	if is_instance_valid(tail_clear_node):
		tail_clear_node.call("fade_out", BLEND_S)
	tail_clear_node = null
	if is_instance_valid(tail_node):
		tail_node.call("fade_out", BLEND_S)
	tail_node = null
	# He steps back off her as the pose fades; his controls and the collisions come back after. From where he was last
	# placed also when a placing again was pending (she turned as the act ended).
	if (_placed or placed_count > 0) and _placed_at.is_finite() and _clear_d > 0.0005 and is_instance_valid(rig) and is_instance_valid(avatar):
		_leaving = true
		_leave_t = 0.0
		set_process(true)
	else:
		_finish_leave()


func _leave_step(delta: float) -> void:
	_leave_t += delta
	var a := clampf(_leave_t / LEAVE_S, 0.0, 1.0)
	approach = (_clear_d + LEAVE_EXTRA * _scale()) * (1.0 - (1.0 - a) * (1.0 - a))
	_set_back(approach)
	if is_instance_valid(_leave_pose):
		_leave_pose.call("reset_plants")
	if a >= 1.0:
		_finish_leave()


func _finish_leave() -> void:
	_leaving = false
	_leave_pose = null
	set_process(active)
	_except(false)
	if is_instance_valid(rig):
		rig.set("controls_locked", _controls_before if _controls_before != null else false)


func _exit_tree() -> void:
	# Freed mid-act: the act ended here (the provider out of it, so the hider shows the young ponies again once this
	# mount's pose has faded), not left running with nopony to end it.
	if active:
		end()
		if is_instance_valid(_consent) and (_consent as Object).has_method("wind_down"):
			(_consent as Object).call("wind_down", BLEND_S)
	_crest_end()
	if _leaving:
		_finish_leave()


## His rig `d` m back of the mounting place along her facing (only its ground position: the game moves his pony with
## it, as it does for any rig moved by other code).
func _set_back(d: float) -> void:
	if not _placed_at.is_finite() or not is_instance_valid(rig):
		return
	var to := Vector3(_placed_at.x, rig.global_position.y, _placed_at.z) - _approach_dir * d
	if Vector2(to.x - rig.global_position.x, to.z - rig.global_position.z).length() > 0.0005:
		rig.global_position = to


## How far back his standing chest must be from the mounting place to clear her (m).
func _clear_distance(place: Vector3) -> float:
	if not _chest_local.is_finite():
		return 0.0
	var chest := place + Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _scale()) * _chest_local
	var rear_at := (_opening_now()[0] as Vector3).dot(_approach_dir)
	return maxf(0.0, chest.dot(_approach_dir) + (CHEST_PAD + CLEAR_GAP) * _scale() - rear_at)


## How far his standing chest is behind her opening now (m; below zero it is inside her), for tests and debugging.
func chest_gap() -> float:
	if not _chest_local.is_finite() or not is_instance_valid(avatar) or not is_instance_valid(mare):
		return NAN
	var chest := avatar.global_position + Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _scale()) * _chest_local
	return (_opening_now()[0] as Vector3).dot(_approach_dir) - chest.dot(_approach_dir) - CHEST_PAD * _scale()


## Erect, and mounted far enough to count as a part for unfplap.
func part_ready() -> bool:
	return active and is_instance_valid(provider) and bool(provider.call("part_ready"))


## How far the estimate before the first track() was from unfplap's opening (m), for tests and debugging.
var _estimate_miss := -1.0


func on_aim(normal_in: Vector3, opening_in: Vector3) -> void:
	if opening_in.is_finite() and opening_in != Vector3.ZERO and normal_in.length_squared() > 0.0001:
		if not tracked and _estimate_miss < 0.0 and is_instance_valid(mare):
			_estimate_miss = (_opening_estimate()[0] as Vector3).distance_to(opening_in)
		opening = opening_in
		normal = normal_in.normalized()
		tracked = true


func on_track(target: Vector3, rear_dir: Vector3, penetration_m: float, mare_anchor: Node3D) -> void:
	penetration = penetration_m
	if target.is_finite() and target != Vector3.ZERO:
		opening = target
		if rear_dir.length_squared() > 0.0001 and normal == Vector3.ZERO:
			normal = rear_dir.normalized()
		tracked = true
	if not is_instance_valid(mare) and is_instance_valid(mare_anchor):
		mare = _body_above(mare_anchor)


## How deep a full stroke of unfplap's takes the tip past her lips (m): his length less unfplap's pelvis gap, at most
## REACH_MOST of her size (a longer one would come out through her back).
const REACH_MOST := 0.21
func reach_m(gap: float) -> float:
	return clampf(_shaft_length() - gap, 0.02, REACH_MOST * _her_scale())


## For tests and debugging: degrees between his body's facing and hers (both from the skeletons), and between her root
## node's and her body's.
func orientation_error() -> Vector2:
	var his := skeleton.global_transform.basis * (skeleton.get_bone_global_pose(skeleton.find_bone("pony_neck1")).origin - skeleton.get_bone_global_pose(skeleton.find_bone("pony_hips")).origin)
	his.y = 0.0
	var hers := _her_forward()
	return Vector2(rad_to_deg(his.normalized().angle_to(hers)), rad_to_deg(_root_forward().angle_to(hers)))


## For tests and debugging: the mount's geometry now (heights above his feet, the pose's offset and more).
func readout() -> Dictionary:
	var her: Array = _opening_now()
	var ground := avatar.global_position.y
	var root: Vector3 = provider.call("root_world")
	return {"opening_h": (her[0] as Vector3).y - ground, "normal": her[1], "hinge_local": _hinge_local, "root_local": _root_local,
		"root_h": root.y - ground if root.is_finite() else -1.0, "rear_deg": rad_to_deg(rear), "offset": offset, "max_root_h": _local_root(MAX_REAR).y * _scale(),
		"length": _shaft_length(), "her_to_him": mare.global_position.distance_to(avatar.global_position), "scale": _scale(), "her_scale": _her_scale(),
		"estimate_miss": _estimate_miss, "torso_pitch_deg": _torso_pitch(), "hooves_lift": _hoof_lift()}


## His spine's pitch above level as drawn (degrees): hips to the base of the neck (the pose's own record).
func _torso_pitch() -> float:
	if not is_instance_valid(pose) or not (pose.get("posed_neck") as Vector3).is_finite():
		return NAN
	var d := skeleton.global_transform.basis * ((pose.get("posed_neck") as Vector3) - (pose.get("posed_hips") as Vector3))
	return rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))


## How far his hind hooves are from where they were planted, as drawn (m), the worse of the two.
func _hoof_lift() -> float:
	return float(pose.get("plant_error")) if is_instance_valid(pose) else NAN


## His head as drawn (world), from the pose's record; the bone's pose before the modifiers until the pose has one.
func _head_world() -> Transform3D:
	if is_instance_valid(pose):
		var posed: Transform3D = pose.get("posed_head")
		if posed.origin.is_finite():
			return skeleton.global_transform * posed
	return skeleton.global_transform * skeleton.get_bone_global_pose(_his_head)


## What his climax held inside her, let out of her opening through unfplap's own droplet node, bound to her body as
## unfplap's own climax does: a short drip at her opening (it follows her) and a small spray that may leave her body
## before the drops catch on it (clear_seconds); they run down her, drip off and pool. Stallion Parts' fluid colour;
## unfplap's "Show fluids" was checked when the drops were held.
const FLUID_SCRIPT := "res://mods/unfplap/anatomy/fluid.gd"
const LEAK_SECONDS := 2.5
var leaks := 0
var _leak_node: Node3D


func _leak() -> void:
	var amount := float(provider.call("take_fluid"))
	if amount <= 0.0 or not is_instance_valid(mare):
		return
	if not is_instance_valid(_leak_node):
		var script: Script = load(FLUID_SCRIPT) if ResourceLoader.exists(FLUID_SCRIPT) else null
		if script == null:
			return
		_leak_node = script.new() as Node3D
		if _leak_node == null:
			return
		_leak_node.name = "StallionLeak"
		_leak_node.set("skeleton", mare_skel)
		_leak_node.set("ground_y", _leak_ground())
		_leak_node.set("body_scale", _her_scale())
		mare.get_parent().add_child(_leak_node)
		get_tree().create_timer(30.0).timeout.connect(_leak_node.queue_free)
	var color: Color = provider.call("fluid_color")
	var size := float(provider.call("fluid_drop_size"))
	# In oral, from her mouth (and following it while it drips); else from her opening.
	_leak_mouth = oral_active
	var at := _leak_point()
	var away: Vector3 = (_her_forward() + Vector3.DOWN).normalized() if _leak_mouth else _opening_now()[1] as Vector3
	_leak_node.call("spray", at, away, clampi(roundi(amount * 0.35), 1, 30), 0.35, size, color, 0.35)
	_leak_node.call("drip", Callable(self, "_leak_point"), LEAK_SECONDS, maxf(amount * 0.65 / LEAK_SECONDS, 1.0), size * 0.9, color)
	leaks += 1


## Where the leak runs from: her mouth for one that began in oral, else her opening.
var _leak_mouth := false


## Where the leak's drops come to rest (world y): the ground she stands on.
func _leak_ground() -> float:
	return mare.global_position.y


## The family of unfplap's act now running ("standing", "bed"), from its session (the pose row's family); "" with none.
## ext/anatomy_player.gd picks the mount by it at the act's start.
static func act_family() -> String:
	var game: Node = Mods.game if is_instance_valid(Mods.game) else null
	if game == null:
		return ""
	for node: Node in game.find_children("*", "CharacterBody3D", true, false):
		if not bool(node.get_meta("sex_active", false)):
			continue
		for child: Node in node.get_children():
			var script := child.get_script() as Script
			if script != null and script.resource_path == RUNTIME_SCRIPT:
				var act: Variant = child.get("act")
				if act is Object and (act as Object).has_method("start_family"):
					return str((act as Object).call("start_family"))
	return ""


func _leak_point() -> Vector3:
	if not is_instance_valid(mare):
		return Vector3.ZERO
	if _leak_mouth:
		var mouth := _her_mouth()
		if mouth.is_finite():
			return mouth
	return opening if tracked and active and opening.is_finite() else (_opening_estimate()[0] as Vector3)


func key_step(direction: int, pressed: bool) -> void:
	if is_instance_valid(provider):
		provider.call("key", direction, pressed)


func toggle_camera() -> void:
	if is_instance_valid(camera):
		camera.call("toggle")


## The act camera's framings, in the order `\` goes through them.
func camera_modes() -> Array:
	return ["head", "under"]


## The widest view the act's camera takes (degrees; the player's own when it is narrower).
func camera_fov() -> float:
	return 179.0


func camera_mode() -> String:
	return str(camera.get("mode")) if is_instance_valid(camera) else ""


func _process(delta: float) -> void:
	if _leaving:
		_leave_step(delta)
		return
	if not active:
		return
	if not is_instance_valid(mare) or not is_instance_valid(avatar) or not is_instance_valid(skeleton) or not is_instance_valid(provider):
		if is_instance_valid(mare):
			_stop_her_act("his body or the parts are gone")
		end()
		return
	_young_t -= delta
	if _young_t <= 0.0 and _young_failed():
		_young_t = YOUNG_EVERY
		_stop_her_act("a young pony is near")
	var t0 := Time.get_ticks_usec() if timing else 0
	_caress_tick(delta)
	_smack_tick()
	_frame(delta)
	if timing:
		spent_us += Time.get_ticks_usec() - t0


func _frame(delta: float) -> void:
	_frames += 1
	if is_instance_valid(squat_node) and squat_node.is_inside_tree():
		# Kept last: the act's own modifiers on her are added after the mount begins, and one after it would put her back
		# up. Only her tail's clearing (when her tail is on this skeleton) comes after it. Not in oral, where its weight
		# is 0 and the oral reach keeps its own place.
		if is_instance_valid(mare_skel) and not oral_active:
			var last := mare_skel.get_child_count() - 1
			var behind_tail: bool = is_instance_valid(tail_clear_node) and tail_clear_node.get_parent() == mare_skel and tail_clear_node.get_index() == last
			if squat_node.get_index() != (last - 1 if behind_tail else last):
				mare_skel.move_child(squat_node, last)
				squat_moved_last += 1
		squat_node.set("forward", _her_forward())
		# She sinks as he rears onto her: her squat's weight follows his rear toward SQUAT_REAR (eased no faster than over
		# SQUAT_EASE); out again over the pose's blend as the act ends (end()).
		var sink := clampf(rear / maxf(squat_rear, 0.1), 0.0, 1.0) if _placed else 0.0
		squat_node.set("weight", move_toward(float(squat_node.get("weight")), sink if squat and not oral_active else 0.0, delta / SQUAT_EASE))
	if is_instance_valid(tail_clear_node) and tail_clear_node.is_inside_tree():
		var holder := tail_clear_node.get_parent()
		if tail_clear_node.get_index() != holder.get_child_count() - 1:
			holder.move_child(tail_clear_node, holder.get_child_count() - 1)
		tail_clear_node.set("weight", float(pose.get("weight")) if is_instance_valid(pose) else 0.0)
		var her_fwd: Vector3 = _her_forward()
		if her_fwd.length_squared() > 1e-6:
			tail_clear_node.set("her_right", her_fwd.cross(Vector3.UP).normalized())
	if is_instance_valid(tail_node) and is_instance_valid(avatar):
		var his_fwd := -avatar.global_basis.z
		his_fwd.y = 0.0
		if his_fwd.length_squared() > 1e-6:
			tail_node.set("facing", his_fwd.normalized())
		tail_node.set("ground_y", avatar.global_position.y)
		tail_node.set("weight", float(pose.get("weight")) if is_instance_valid(pose) else 0.0)
	_ease_opening(delta)
	var her := _opening_now()
	var at: Vector3 = her[0]
	var out: Vector3 = her[1]
	var length := _shaft_length()
	var ready := part_ready()
	aim_weight = move_toward(aim_weight, 1.0 if ready else 0.0, delta / 0.4)
	# The tip's depth past her lips: unfplap's penetration once he is ready, else the standoff.
	var depth := penetration if ready else -STANDOFF
	depth_used = depth
	# Oral (unfplap's STANDING_ORAL, N in a standing act): he stands off her back for it.
	var view := _pose_view()
	var oral_pose := view != null and (str(view.get("id")) == POSE_ORAL or str(view.get("to_id")) == POSE_ORAL)
	if oral_pose != oral_active:
		_oral_switch(oral_pose)
	if oral_active:
		_oral_frame(delta, view, ready)
		return
	var want := _mount_rear(at, out, length, depth) if is_nan(rear_override) else rear_override
	# Placed once her body has stopped turning (unfplap's presentation can turn her after it places her), and again if
	# it turns away from him later.
	var facing := _her_forward()
	var her_yaw := atan2(-facing.x, -facing.z)
	if _placed and absf(angle_difference(her_yaw, _yaw)) > TURN_REPLACE:
		_placed = false
		_still_t = 0.0
		replaced_turn += 1
	if not _placed:
		_still_t = 0.0 if is_nan(_yaw_seen) or absf(angle_difference(her_yaw, _yaw_seen)) > 0.01 else _still_t + delta
		_yaw_seen = her_yaw
		if _frames >= 2 and (_still_t >= STILL_FOR or _frames > 180):
			_place(_root_want(at, out, length, depth, want), want)
			if _placed and dyn_drop < 0.0:
				_set_drop(at, out, length, depth)
	if not _placed:
		return
	_hold_yaw()
	# The rear eased toward the mounting angle; then the offset that brings his root where the shaft needs it.
	var change := rear - want
	var decay := exp(-REAR_OMEGA * delta)
	var temp := (rear_speed + REAR_OMEGA * change) * delta
	rear_speed = (rear_speed - REAR_OMEGA * temp) * decay
	rear = want + (change + temp) * decay
	# Coming forward onto her as the rear rises; the hind hooves follow until he is there, then plant.
	if _approach_on:
		approach = minf(approach, _clear_d * (1.0 - smoothstep(0.0, 1.0, clampf(rear / maxf(want, 0.1), 0.0, 1.0))))
		if approach <= 0.0005:
			approach = 0.0
			_approach_on = false
			_plant_wait = PLANT_FRAMES
		_set_back(approach)
		if is_instance_valid(pose):
			pose.call("reset_plants")
	var root_now := _root_at(rear)
	var root_want := _root_want(at, out, length, depth, rear)
	var miss := root_want - root_now
	offset = offset.lerp(miss, 1.0 - exp(-delta / OFFSET_TAU))
	root_error = (root_want - (root_now + offset)).length()
	if miss.length() > REPLACE_AT * _scale():
		_placed = false
		replaced_miss += 1
		return
	var posed := is_instance_valid(pose)
	if posed and _plant_wait >= 0:
		_plant_wait -= 1
		if _plant_wait < 0:
			pose.call("reset_plants")
	if posed:
		pose.set("rear", rear + lean_rear * _lean_part())
		pose.set("offset", offset)
		pose.set("clasp_l", _clasp(-1.0))
		pose.set("clasp_r", _clasp(1.0))
		# His neck a little lower than the game holds it: a lean in (his_nod); his face held at face_keep when it is set.
		pose.set("nod", nod_override if not is_nan(nod_override) else his_nod)
		pose.set("face_keep", face_keep)
		if _eye_in_head.is_finite():
			pose.set("eye_local", _eye_in_head)
		pose.set("fold_dir", (-_her_forward() * 0.45 + Vector3.DOWN).normalized())
		pose.call("blend_toward", 1.0, delta / BLEND_S)
	# The member aimed at where the tip should be; the penetration to the contact keys.
	var root_world: Vector3 = provider.call("root_world")
	var tip_want := at - out * depth
	if root_world.is_finite():
		provider.call("act_aim", (tip_want - root_world).normalized(), aim_weight)
	provider.call("act_contact", penetration if ready else 0.0)
	# His climax held inside her leaks from her opening once he comes out.
	if depth_used <= 0.0 and bool(provider.call("fluid_waiting")):
		_leak()
	_place_game_view()
	_kiss_tick()


## The game camera (his rig's, not drawn while ours is) kept on his muzzle while the view is held: unfplap's kiss aims
## her lips at that camera's mouth point (7 cm below it, 2 cm ahead) and the game's kisser measures from it.
func _place_game_view() -> void:
	if _view_hold_before == null:
		return
	var view: Variant = rig.get("camera")
	if not (view is Camera3D) or not is_instance_valid(view):
		return
	var face := _face()
	(view as Camera3D).global_transform = Transform3D(face, _mouth() + face * Vector3(0.0, 0.07, 0.02))


## Her opening and its outward normal now: unfplap's once it has spoken (through _ease_opening), before that an
## estimate from her tail's root.
func _opening_now() -> Array:
	if tracked and opening.is_finite() and normal != Vector3.ZERO:
		if _open_local.is_finite() and is_instance_valid(mare):
			return [mare.global_transform * _open_local, normal]
		return [opening, normal]
	return _opening_estimate()


## unfplap's opening carried in her frame: followed exactly, except a jump past OPENING_JUMP, which is eased.
func _ease_opening(delta: float) -> void:
	if not tracked or not opening.is_finite() or not is_instance_valid(mare):
		_open_local = Vector3.INF
		return
	var want := mare.global_transform.affine_inverse() * opening
	if not _open_local.is_finite():
		_open_local = want
		return
	var jump := want.distance_to(_open_local)
	if oral_active or jump > OPENING_NEW:
		_open_local = want
		return
	opening_jump_max = maxf(opening_jump_max, jump)
	if jump > OPENING_JUMP:
		_open_local = _open_local.move_toward(want, OPENING_EASE * delta)
		opening_eased += 1
	else:
		_open_local = want


func _opening_estimate() -> Array:
	var back := -_her_forward()
	var at := mare.global_position + Vector3.UP * 0.7 * _her_scale() + back * 0.45 * _her_scale()
	if is_instance_valid(mare_skel) and _her_tail >= 0:
		at = mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_tail).origin + Vector3.DOWN * OPENING_BELOW_TAIL * _her_scale()
	elif is_instance_valid(mare_skel) and _her_hips >= 0:
		var hips := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_hips).origin
		at = hips + back * OPENING_BACK * _her_scale() + Vector3.DOWN * OPENING_DOWN * _her_scale()
	return [at, (back + Vector3.DOWN * 0.05).normalized()]


func _shaft_length() -> float:
	var length := float(provider.call("shaft_length_m"))
	if length < 0.02:
		# Still rising: the erect length Stallion Parts' stage table measured, so the placement does not jump when he gets
		# there.
		length = 0.16 * _scale()
	return length


## unfplap holds the player's look within a cone round the direction the act began in (camera/view.gd _clamp_look,
## its act facts' look_yaw): told the mount's facing through her act's facts (write_look, as its own frame does), so
## it holds him facing her.
func _tell_look() -> void:
	var session := _her_session()
	var context: Variant = session.get("context") if session != null else null
	var facts: Variant = (context as Object).get("facts") if context is Object else null
	if facts is Object and (facts as Object).has_method("write_look"):
		var pitch: Variant = rig.get("_pitch")
		(facts as Object).call("write_look", _yaw, float(pitch) if pitch != null else 0.0)


## His pony kept facing as placed: something in the game can turn his rig back to its old yaw after the placement
## (the rig back at its earlier heading, his pony 80 degrees off hers), so the yaw is put back on the rig and his pony
## (the game's own reset, as PonyForm does it) whenever it is off by 2 degrees.
func _hold_yaw() -> void:
	var facing := -avatar.global_basis.z
	facing.y = 0.0
	if facing.length_squared() < 1e-6:
		return
	if absf(angle_difference(float((rig.get("rotation") as Vector3).y), _yaw)) > 0.035:
		rig.set("rotation", Vector3(0.0, _yaw, 0.0))
	if absf(angle_difference(atan2(-facing.x, -facing.z), _yaw)) <= 0.035:
		return
	if avatar.has_method("reset_motion"):
		avatar.call("reset_motion", Transform3D(Basis(Vector3.UP, _yaw), avatar.global_position))
		avatar.reset_physics_interpolation()
	yaw_fixes += 1


## The lowest his root may sit for the shaft to reach the tip's place at most MAX_TILT up.
func _lowest_root(at: Vector3, out: Vector3, length: float, depth: float) -> float:
	return (at - out * depth).y - length * sin(MAX_TILT)


## Her squat's weight now (0 to 1; 0 without her squat).
func _squat_weight() -> float:
	return clampf(float(squat_node.get("weight")), 0.0, 1.0) if is_instance_valid(squat_node) else 0.0


## The rear for her opening: MOUNT_REAR (SQUAT_REAR as she squats; and SWELL_REAR more as he swells), more (to
## MOUNT_REAR_MAX) only when the shaft at MAX_TILT and that rear cannot reach from his root.
func _mount_rear(at: Vector3, out: Vector3, length: float, depth: float) -> float:
	var least_squat := SQUAT_REAR_SPREAD if is_instance_valid(squat_node) and str(squat_node.get("mode")) == "spread" else squat_rear
	var least := lerpf(MOUNT_REAR, least_squat, _squat_weight()) + SWELL_REAR * clampf(float(provider.call("stage")) - 2.0, 0.0, 1.0)
	return clampf(_rear_for(_lowest_root(at, out, length, depth) - avatar.global_position.y), least, MOUNT_REAR_MAX)


## Where his root should be: on her opening's normal, the shaft's length out less the depth, when the rear `theta` puts
## it that high; else at the rear's height (raised by up to MAX_LIFT only if the shaft cannot reach at MAX_TILT), the
## shaft tilted up to the tip's place.
func _root_want(at: Vector3, out: Vector3, length: float, depth: float, theta: float) -> Vector3:
	var on_line := at + out * (length - depth)
	var height := avatar.global_position.y + _local_root(theta).y * _scale()
	height += clampf(_lowest_root(at, out, length, depth) - height, 0.0, MAX_LIFT * _scale())
	if on_line.y <= height:
		return on_line
	var tip := at - out * depth
	var back := Vector3(out.x, 0.0, out.z)
	back = back.normalized() if back.length_squared() > 1e-6 else -_her_forward()
	var rise := tip.y - height
	var flat := sqrt(maxf(length * length - rise * rise, 0.0))
	return tip + back * flat + Vector3.UP * (height - tip.y)


## His rig behind her, facing as she faces, so that the rear brings his root to `root_want`.
func _place(root_want: Vector3, want: float) -> void:
	var forward := _her_forward()
	_yaw = atan2(-forward.x, -forward.z)
	var inv := avatar.global_transform.affine_inverse()
	var hinge := skeleton.global_transform * ((skeleton.get_bone_global_pose(_flank_l).origin + skeleton.get_bone_global_pose(_flank_r).origin) * 0.5)
	if pose != null and float(pose.get("weight")) > 0.001:
		# Placed again mid-act: the standing measures stay as first taken.
		pass
	else:
		_hinge_local = inv * hinge
		var root: Vector3 = provider.call("root_world")
		if not root.is_finite():
			return
		_root_local = inv * root
		var neck := skeleton.find_bone("pony_neck1")
		_chest_local = inv * (skeleton.global_transform * skeleton.get_bone_global_pose(neck).origin) if neck >= 0 else Vector3.INF
	var theta := rear if rear > 0.0 else MOUNT_REAR
	var basis := Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _scale())
	var place := root_want - basis * _local_root(theta)
	place.y = mare.global_position.y
	_placed_at = place
	_approach_dir = forward
	_clear_d = _clear_distance(place)
	approach = _clear_d * (1.0 - smoothstep(0.0, 1.0, clampf(rear / maxf(want, 0.1), 0.0, 1.0)))
	_approach_on = approach > 0.0005
	rig.set("rotation", Vector3(0.0, _yaw, 0.0))
	rig.global_position = place - forward * approach
	_tell_look()
	_plant_wait = PLANT_FRAMES
	offset = Vector3.ZERO
	_placed = true
	placed_count += 1


## His member's root in his body's space (as first measured) with the body reared by `theta`.
func _local_root(theta: float) -> Vector3:
	return _hinge_local + Basis(Vector3.RIGHT, theta) * (_root_local - _hinge_local)


## The root in the world with the body reared by `theta` at the mounting place (his step back and the pose's offset
## not counted).
func _root_at(theta: float) -> Vector3:
	return Transform3D(Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _scale()), avatar.global_position + _approach_dir * approach) * _local_root(theta)


## The rear angle that lifts his root `height` m above his feet (bisection; the root rises with it up to MAX_REAR).
func _rear_for(height: float) -> float:
	var s := _scale()
	var low := 0.0
	var high := MAX_REAR
	if _local_root(high).y * s <= height:
		return high
	if _local_root(low).y * s >= height:
		return low
	for i in 14:
		var mid := (low + high) * 0.5
		if _local_root(mid).y * s < height:
			low = mid
		else:
			high = mid
	return (low + high) * 0.5


func _clasp(side: float) -> Vector3:
	if not is_instance_valid(mare_skel) or _her_hips < 0:
		return Vector3.INF
	var s := _her_scale()
	var hips := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_hips).origin
	var forward := _her_forward()
	var right := forward.cross(Vector3.UP).normalized()
	var ahead := CLASP_AHEAD * maxf(s, _scale())
	var open := clasp_open * _lean_part()
	return hips + forward * ahead + right * side * (CLASP_SIDE + open) * s + Vector3.DOWN * (CLASP_DOWN - open) * s


## How much of the full lean he has now (0 to 1.5): the lean's easing scales with it.
func _lean_part() -> float:
	var nod := nod_override if not is_nan(nod_override) else his_nod
	return clampf(nod / LEAN_FULL, 0.0, 1.5)


## The camera's place and the point it looks at, for `mode` (act_camera.gd eases toward them).
func camera_targets(mode: String) -> Array:
	var s := _scale()
	if oral_active:
		var oral_view := _oral_camera(mode, s)
		if not oral_view.is_empty():
			return oral_view
	var forward := _her_forward()
	var right := forward.cross(Vector3.UP).normalized()
	if mode == "under":
		var at: Vector3 = opening if opening.is_finite() else _opening_now()[0]
		var root: Vector3 = provider.call("root_world")
		var look := at.lerp(root, 0.35) if root.is_finite() else at
		var where := at + (right * 0.6 - forward * 0.1 + Vector3.DOWN * 0.18) * s
		look = at.lerp(root, 0.35) if root.is_finite() else at
		where.y = maxf(where.y, mare.global_position.y + 0.16 * s)
		return [where, look]
	var head := _head_world().origin if _his_head >= 0 else avatar.global_position + Vector3.UP * 1.2 * s
	var hers := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_head).origin if is_instance_valid(mare_skel) and _her_head >= 0 else head + forward * 0.8 * s
	return [head + (forward * 0.15 + Vector3.UP * 0.12 + right * 0.78) * s, head.lerp(hers, 0.6) + Vector3.DOWN * 0.05 * s]


# The kiss and the nuzzle (F).

func _kiss_tick() -> void:
	var held := Input.is_physical_key_pressed(KEY_F) and camera_mode() == "head" \
		and str(provider.call("act_state")) in KISS_STATES and not _typing()
	var was_kissing := bool(kiss.get("active"))
	if held and not _kiss_held and Time.get_ticks_msec() >= _kiss_ready_at:
		# One press: the nuzzle, his muzzle on her neck or ear. No game kiss (the mouth kiss is the missionary's; in oral
		# it would turn her mouth off him), so her head stays forward. Her readiness takes one kiss touch for it, though
		# not in oral.
		kiss_mode = "nuzzle"
		nuzzle_side = 0.0
		nuzzle_pick = ""
		kiss_min_gap = -1.0
		if not oral_active and str(provider.call("act_state")) == "ACTIVE" and _kiss_touch():
			kiss_touches += 1
	elif not held and _kiss_held:
		kiss.call("stop")
		kiss_mode = ""
	_kiss_held = held
	kiss.call("tick")
	kiss_gap = -1.0
	var hers := _her_mouth()
	if held and hers.is_finite():
		kiss_gap = hers.distance_to(_mouth())
		kiss_min_gap = kiss_gap if kiss_min_gap < 0.0 else minf(kiss_min_gap, kiss_gap)
		if kiss_mode == "nuzzle" and bool(kiss.get("active")) and kiss_gap <= KISS_REACH * _scale():
			kiss_mode = "kiss"
		elif kiss_mode == "kiss" and (kiss_gap > KISS_LEAVE * _scale() or not bool(kiss.get("active"))):
			kiss_mode = "nuzzle"
	if was_kissing and not bool(kiss.get("active")):
		_kiss_ready_at = Time.get_ticks_msec() + KISS_COOLDOWN_MS
	if not is_instance_valid(pose):
		return
	if hold_v4:
		pose.set("head_goal", Vector3.INF)
		pose.call("reach_toward", 0.0, 1.0)
		return
	# Oral: his head as his standing bend leaves it, bowed; with HEAD_LOW and F, to her crest beside him (the nuzzle,
	# turning his neck toward her as well).
	if oral_active:
		pose.set("head_yaw", held)
		if HEAD_LOW and held and _crest_ok and _eye_in_head.is_finite():
			var aim := _her_mane()
			var ease_o := 1.0 - exp(-get_process_delta_time() / GOAL_TAU)
			_head_goal = aim if not _head_goal.is_finite() else _head_goal.lerp(aim, ease_o)
			pose.set("head_goal", _head_goal)
			pose.set("face_pitch", FACE_PITCH)
			pose.set("mouth_local", _mouth_in_head)
			pose.set("eye_local", _eye_in_head)
		else:
			_head_goal = Vector3.INF
			pose.set("head_goal", Vector3.INF)
			pose.call("reach_toward", 0.0, 1.0)
		return
	# With HEAD_LOW his neck turns aside only for the nuzzle: its place is on the side of her neck (in his midline plane
	# alone his muzzle stops about 11 cm short of it).
	var caress_show := caressing() and not held
	pose.set("head_yaw", (held and kiss_mode == "nuzzle") or caress_show)
	# HEAD_LOW: his head lowered over her neck all act; to her crest for the nuzzle, to her mouth for the kiss.
	if HEAD_LOW and _crest_ok and _eye_in_head.is_finite():
		var goal := _rest_goal()
		var pitch := lerpf(FACE_PITCH, SQUAT_FACE_PITCH, _squat_weight())
		if held and kiss_mode == "kiss" and hers.is_finite():
			goal = hers
			pitch = KISS_FACE_PITCH
		elif held and kiss_mode == "nuzzle":
			goal = _her_neck_side()
		var ease := 1.0 - exp(-get_process_delta_time() / GOAL_TAU)
		_head_goal = goal if not _head_goal.is_finite() else _head_goal.lerp(goal, ease)
		_face_pitch = lerpf(_face_pitch, pitch, ease)
		pose.set("head_goal", _head_goal)
		pose.set("face_pitch", _face_pitch)
		pose.set("mouth_local", _mouth_in_head)
		pose.set("eye_local", _eye_in_head)
		return
	# Without HEAD_LOW his head leans in only with F (to her mouth while kissing, to the nuzzle's place) or for the caress.
	var target := Vector3.INF
	if held and kiss_mode == "kiss" and hers.is_finite():
		target = hers
	elif held and kiss_mode == "nuzzle":
		target = _nuzzle_goal()
	elif caress_show:
		# The caress: his muzzle to the side of her neck, bobbing gently in and out along it.
		var side_point := _her_neck_side()
		if side_point.is_finite():
			target = _mouth().lerp(side_point, lerpf(0.75, 1.0, _caress_bob())) if _mouth().is_finite() else side_point
	# She turns her head toward him, partway, once he is still short of the nuzzle's place with F held; back as F goes.
	var her_goal := 0.0
	if held and kiss_mode == "nuzzle" and target.is_finite():
		her_goal = 1.0 if her_turn > 0.0 or _mouth().distance_to(target) > HER_TURN_AT * _her_scale() else 0.0
	her_turn = move_toward(her_turn, her_goal, get_process_delta_time() / HER_TURN_S)
	if is_instance_valid(squat_node):
		var side := nuzzle_side
		if side == 0.0 and is_instance_valid(mare_skel) and _her_neck >= 0:
			var her_neck := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_neck).origin
			side = 1.0 if (_mouth() - her_neck).dot(_her_forward().cross(Vector3.UP)) >= 0.0 else -1.0
		squat_node.set("turn_side", side)
		squat_node.set("turn_amount", her_turn)
	pose.set("head_goal", Vector3.INF)
	pose.set("reach_target", target)
	pose.set("mouth_local", _mouth_in_head)
	pose.call("reach_toward", 1.0 if target.is_finite() else 0.0, get_process_delta_time() / 0.5)


func _her_mouth() -> Vector3:
	var affection := mare.get_node_or_null("Affection")
	if affection != null and affection.has_method("mouth_point"):
		var at: Variant = affection.call("mouth_point")
		if at is Vector3 and (at as Vector3).is_finite():
			return at
	return Vector3.INF


## Her mane: the point of her neck's crest nearest his muzzle, from the base of her neck over her withers to her head
## (so it follows her when she turns her head back toward him).
func _her_mane() -> Vector3:
	if _crest_ok:
		var near: Array = _crest_nearest(_mouth())
		return (near[0] as Vector3) + (near[1] as Vector3) * NUZZLE_CLEAR * _her_scale()
	if not is_instance_valid(mare_skel):
		return Vector3.INF
	var a := mare_skel.find_bone("pony_neck1")
	if a < 0 or _her_head < 0:
		return Vector3.INF
	var base := mare_skel.global_transform * mare_skel.get_bone_global_pose(a).origin
	var head := mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_head).origin
	var along := head - base
	var t := clampf((_mouth() - base).dot(along) / maxf(along.length_squared(), 1e-6), 0.0, 1.0)
	return base + along * t + Vector3.UP * 0.08 * _her_scale()


## Stallion Parts' tuning "mount" (optional): the dynamic squat's rear, most drop and spread, and her head's option.
func _read_tuning() -> void:
	var main_node: Variant = provider.get("main") if is_instance_valid(provider) else null
	var table: Variant = (main_node as Object).get("tuning") if main_node is Object else null
	var mount_table: Variant = (table as Dictionary).get("mount") if table is Dictionary else null
	if not (mount_table is Dictionary):
		return
	var t := mount_table as Dictionary
	if t.has("squat_rear_deg"):
		squat_rear = deg_to_rad(float(t.squat_rear_deg))
	if t.has("squat_drop_max"):
		squat_drop_max = float(t.squat_drop_max)
	if t.has("squat_spread_max_deg"):
		squat_spread_max = deg_to_rad(float(t.squat_spread_max_deg))
	if t.has("her_head"):
		her_head = str(t.her_head)
	if t.has("his_nod_deg"):
		his_nod = deg_to_rad(float(t.his_nod_deg))
	if t.has("lean_rear_deg"):
		lean_rear = deg_to_rad(float(t.lean_rear_deg))
	if t.has("clasp_open"):
		clasp_open = float(t.clasp_open)
	if t.get("his_face_deg") != null:
		face_keep = -deg_to_rad(float(t.his_face_deg))
	if t.has("his_reach"):
		his_reach = str(t.his_reach)


## Her drop for this pair (at his first placement, she still standing): her opening's line, where his root would sit with
## the shaft along her opening's normal, above his root as he would rear `squat_rear`; none if it is not above.
func _set_drop(at: Vector3, out: Vector3, length: float, depth: float) -> void:
	if not is_instance_valid(squat_node):
		return
	var line_h := (at + out * (length - depth)).y
	var root_h := avatar.global_position.y + _local_root(squat_rear).y * _scale()
	dyn_need = line_h - root_h
	dyn_drop = clampf(dyn_need, 0.0, squat_drop_max * _her_scale())
	squat_node.set("total_drop", dyn_drop)


## The nuzzle's place (chosen when F goes down, kept while it is held): her ear or the side of her neck below her mane,
## whichever is nearer the base of his neck (his reach runs from there).
func _nuzzle_goal() -> Vector3:
	var side_point := _her_neck_side()
	var ear := _her_ear()
	if nuzzle_pick.is_empty():
		var neck1 := skeleton.find_bone("pony_neck1")
		var base := skeleton.global_transform * skeleton.get_bone_global_pose(neck1).origin if neck1 >= 0 else _mouth()
		nuzzle_pick = "ear" if ear.is_finite() and (not side_point.is_finite() or base.distance_to(ear) < base.distance_to(side_point)) else "neck"
	return ear if nuzzle_pick == "ear" and ear.is_finite() else side_point


## Her ear on the side his muzzle is on: EAR_UP above her head joint along her head's own up (from her standing rest),
## EAR_SIDE out and EAR_BACK back (m, times her size).
func _her_ear() -> Vector3:
	if not is_instance_valid(mare_skel):
		return Vector3.INF
	var head := mare_skel.find_bone("pony_head")
	if head < 0:
		return Vector3.INF
	var rest := mare_skel.get_bone_global_rest(head).basis.inverse()
	var up_l := (rest * Vector3.UP).normalized()
	var fwd_l := (rest * _rest_forward()).normalized()
	var side_l := up_l.cross(fwd_l).normalized()
	var pose_b := mare_skel.get_bone_global_pose(head)
	var g := mare_skel.global_transform * pose_b
	var origin := g.origin
	var up_w := (g.basis * up_l).normalized()
	var side_w := (g.basis * side_l).normalized()
	var back_w := -(g.basis * fwd_l).normalized()
	if (_mouth() - origin).dot(side_w) < 0.0:
		side_w = -side_w
	var k := _her_scale()
	return origin + (up_w * EAR_UP + side_w * EAR_SIDE + back_w * EAR_BACK) * k


## Her facing in her skeleton's rest space (hips to the base of her neck, level).
func _rest_forward() -> Vector3:
	if _her_hips < 0 or _her_neck < 0:
		return Vector3.FORWARD
	var d := mare_skel.get_bone_global_rest(_her_neck).origin - mare_skel.get_bone_global_rest(_her_hips).origin
	d.y = 0.0
	return d.normalized() if d.length_squared() > 1e-8 else Vector3.FORWARD


## His nuzzle's place: the side of her neck below her mane, on the side his muzzle is (NUZZLE_*); her crest's nearest
## point without a crest.
func _her_neck_side() -> Vector3:
	if not _crest_ok or _crest_world.size() < 2:
		return _her_mane()
	var n := _crest_world.size()
	var x := clampf(nuzzle_along, 0.0, 1.0) * float(n - 1)
	var i := mini(int(x), n - 2)
	var a := _crest_world[i]
	var b := _crest_world[i + 1]
	var at := a.lerp(b, x - float(i))
	var right := _her_forward().cross(Vector3.UP).normalized()
	if nuzzle_side == 0.0:
		nuzzle_side = 1.0 if (_mouth() - at).dot(right) >= 0.0 else -1.0
	return at - _crest_dorsal(a, b) * NUZZLE_BELOW * _her_scale() + right * nuzzle_side * NUZZLE_SIDE * _her_scale()


## The skeleton that carries her visible tail: the devkit hair rig (mTail1 to mTail6) or her body (a fitted tail,
## pony_tail_01 to pony_tail_05).
func _her_tail_skeleton() -> Skeleton3D:
	var hair: Variant = mare.get("hair_skeleton") if is_instance_valid(mare) else null
	if hair is Skeleton3D and is_instance_valid(hair) and (hair as Skeleton3D).find_bone("mTail1") >= 0:
		return hair as Skeleton3D
	if is_instance_valid(mare_skel) and mare_skel.find_bone("pony_tail_01") >= 0:
		return mare_skel
	return null


## His tail hung while mounted: Stallion Parts' tail layer on his tail's rig, after the game's tail motion.
func _tail_hang_begin() -> void:
	if not active or not ResourceLoader.exists(TAIL_SCRIPT) or not is_instance_valid(avatar):
		return
	var script: Variant = load(TAIL_SCRIPT)
	var motion: Variant = avatar.get("tail_motion")
	var rig_skel: Variant = (motion as SkeletonModifier3D).get_skeleton() if motion is SkeletonModifier3D else null
	if not (script is Script) or not (rig_skel is Skeleton3D):
		return
	tail_node = (script as Script).new()
	tail_node.name = "StallionMountTail"
	tail_node.set("side", -1.0 if TAIL_ASIDE < 0.0 else 1.0)
	tail_node.set("tail_side", TAIL_HANG_SIDE)
	tail_node.set("hang", TAIL_HANG)
	(rig_skel as Skeleton3D).add_child(tail_node)
	(rig_skel as Skeleton3D).move_child(tail_node, (rig_skel as Skeleton3D).get_child_count() - 1)


## One kiss touch on her act's facts, as unfplap's own kiss gives (the pose's controls must allow a kiss).
func _kiss_touch() -> bool:
	return _act_touch("kiss")


## A and D: the caress latches (as unfplap's), and its touches while one runs.
func _caress_tick(delta: float) -> void:
	var state := str(provider.call("act_state"))
	if not state in KISS_STATES:
		caress_on = [false, false]
		_caress_keys = [false, false]
		_caress_s = 0.0
		return
	# The keys are read every frame; only a press while X is up and no text field has focus toggles.
	var free := not _typing() and not Input.is_physical_key_pressed(KEY_X)
	var keys: Array[bool] = [Input.is_physical_key_pressed(KEY_A), Input.is_physical_key_pressed(KEY_D)]
	for i in 2:
		if free and keys[i] and not _caress_keys[i]:
			caress_on[i] = not caress_on[i]
		_caress_keys[i] = keys[i]
	if not caressing():
		_caress_s = 0.0
		return
	_caress_t += delta
	_caress_s += delta
	while _caress_s >= CARESS_TOUCH_S:
		_caress_s -= CARESS_TOUCH_S
		if state == "ACTIVE" and _act_touch("caress"):
			caress_touches += 1


## A swing unfplap's smack began this frame: land it with its own instant impact.
func _smack_tick() -> void:
	var session := _her_session()
	var context: Variant = session.get("context") if session != null else null
	var hands: Variant = (context as Object).get("hands") if context is Object else null
	var ctl: Variant = (hands as Object).get("_controller") if hands is Object else null
	var smack: Variant = (ctl as Object).get("_smack") if ctl is Object else null
	if not (smack is Object) or not (smack as Object).has_method("instant"):
		return
	var last := int((smack as Object).get("_last_ms"))
	if not _smack_known or last == _smack_seen:
		_smack_known = true
		_smack_seen = last
		return
	_smack_seen = last
	if str(provider.call("act_state")) in ["ACTIVE", "CLIMAX"]:
		(smack as Object).call("instant", int((smack as Object).get("_index")), (smack as Object).get("_at"))
		smacks_landed += 1


func caressing() -> bool:
	return caress_on[0] or caress_on[1]


## The caress's slow bob, 0 to 1 (his head nearer her at 1).
func _caress_bob() -> float:
	return 0.5 - 0.5 * cos(_caress_t * TAU * CARESS_BOB_HZ)


## One touch of `kind` on her act's facts, as unfplap's own gives (the pose's controls must allow it).
func _act_touch(kind: String) -> bool:
	var session := _her_session()
	if session == null:
		return false
	var input: Variant = session.get("input")
	if input is Object and (input as Object).has_method("request_command") and not bool((input as Object).call("request_command", kind)):
		return false
	var context: Variant = session.get("context")
	var facts: Variant = (context as Object).get("facts") if context is Object else null
	if not (facts is Object) or not (facts as Object).has_method("touch"):
		return false
	(facts as Object).call("touch", kind)
	return true


## Whether Stallion Parts' last scan (consent.gd, its result: hide_failed) found a young pony near her or him who could
## not be hidden. No scan of its own.
func _young_failed() -> bool:
	return is_instance_valid(_consent) and bool((_consent as Object).call("hide_failed", mare))


## Her act ended through unfplap's own stop (her session's exit: its memory note, then its one restore, which ends the
## anatomy's encounter and this mount with it), as its running checks end an interrupted act. Asked again it does
## nothing more (its restore under way). False when there is no exit to ask.
func _stop_her_act(why: String) -> bool:
	var session := _her_session()
	var exit: Variant = session.get("exit") if session != null else null
	if is_instance_valid(exit) and exit is Object and (exit as Object).has_method("stop"):
		print("[unfplap_stallion] unfplap's act stopped: %s" % why)
		(exit as Object).call("stop", "interrupted")
		return true
	push_warning("[unfplap_stallion] %s, but unfplap's act could not be stopped (no session exit)" % why)
	return false


## Her unfplap act session (her runtime's public act handle), or null.
func _her_session() -> Object:
	if _session != null and is_instance_valid(_session):
		return _session
	_session = null
	if not is_instance_valid(mare):
		return null
	for child: Node in mare.get_children():
		var script := child.get_script() as Script
		if script != null and script.resource_path == RUNTIME_SCRIPT:
			var act: Variant = child.get("act")
			if act is Object:
				_session = act
			break
	return _session


## His muzzle as drawn, carried in his head bone's frame as measured when the mount began (_measure_mouth), so it rides
## the pose; when that measure finds nothing, the game's own mouth point (PonyForm's), or a point ahead of the head bone.
var _mouth_in_head := Vector3.INF


## His drawn muzzle and eye in his body's head bone frame. PonyForm's own mouth point will not do for the muzzle: it sits
## behind his head (its InnerMouth centre is read from the mesh's own space, not as the skin draws it, about 0.44 m off),
## so a lean toward her would bring that point to her mane and throw his face back. So: the InnerMouth mesh's centre as
## the skin draws it at rest (the head skeleton's rest poses times the skin's bind poses times the vertices), and
## PonyForm's eye centre (right as drawn), each carried from the head rig's mHead into pony_head's frame by the rest
## relation the game's neck link pins them with (hybrid_neck_link.gd link(): mHead's world motion is pony_head's
## relative to rest).
var _eye_in_head := Vector3.INF


func _measure_mouth() -> void:
	_mouth_in_head = Vector3.INF
	_eye_in_head = Vector3.INF
	# Measured with or without HEAD_LOW: the nuzzle's reach turns his head by this muzzle.
	if _his_head < 0:
		return
	_mouth_in_head = mouth_rest_in_head(avatar, skeleton, _his_head)
	var head: Variant = avatar.get("head")
	var head_skel: Variant = (head as Object).get("skeleton") if head is Object and is_instance_valid(head) else null
	var form: Node = rig.get_node_or_null("PonyForm")
	var eye: Variant = form.get("_eye_center") if is_instance_valid(form) else null
	if head_skel is Skeleton3D and eye is Vector3 and (eye as Vector3) != Vector3.ZERO:
		var hs := head_skel as Skeleton3D
		var m_head := hs.find_bone("mHead")
		if m_head >= 0:
			var link := (skeleton.global_transform * skeleton.get_bone_global_rest(_his_head)).affine_inverse() \
				* (hs.global_transform * hs.get_bone_global_rest(m_head))
			_eye_in_head = link * (eye as Vector3)


## A body's mouth in its head bone's frame (`head_bone` on `skel`): its head rig's InnerMouth mesh centre as the skin draws
## it at rest (the head skeleton's rest poses times the skin's bind poses times every 8th vertex), carried from the head
## rig's mHead into the body's head bone by the rest relation the game's neck link pins them with. INF without one.
static func mouth_rest_in_head(body: Node3D, skel: Skeleton3D, head_bone: int) -> Vector3:
	var head: Variant = body.get("head") if is_instance_valid(body) else null
	var head_skel: Variant = (head as Object).get("skeleton") if head is Object and is_instance_valid(head) else null
	var model: Variant = (head as Object).get("model") if head is Object and is_instance_valid(head) else null
	if not (head_skel is Skeleton3D) or not (model is Node) or head_bone < 0:
		return Vector3.INF
	var hs := head_skel as Skeleton3D
	var m_head := hs.find_bone("mHead")
	var inner := (model as Node).find_child("InnerMouth", true, false) as MeshInstance3D
	if m_head < 0 or inner == null or inner.skin == null or not (inner.mesh is ArrayMesh):
		return Vector3.INF
	var arrays := (inner.mesh as ArrayMesh).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.is_empty() or arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
		return Vector3.INF
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var sum := Vector3.ZERO
	var n := 0
	for i in range(0, verts.size(), 8):
		var at := Vector3.ZERO
		for j in per:
			var w := weights[i * per + j]
			if w <= 0.0:
				continue
			var b := bones[i * per + j]
			var bone := inner.skin.get_bind_bone(b)
			if bone < 0:
				bone = hs.find_bone(String(inner.skin.get_bind_name(b)))
			if bone >= 0:
				at += (hs.get_bone_global_rest(bone) * (inner.skin.get_bind_pose(b) * verts[i])) * w
		sum += at
		n += 1
	if n == 0:
		return Vector3.INF
	var head_rest := hs.get_bone_global_rest(m_head)
	var link := (skel.global_transform * skel.get_bone_global_rest(head_bone)).affine_inverse() * (hs.global_transform * head_rest)
	return link * (head_rest.affine_inverse() * (sum / n))


func _mouth() -> Vector3:
	var head := _head_world()
	if not _mouth_in_head.is_finite():
		var form: Node = rig.get_node_or_null("PonyForm")
		var at: Variant = form.call("mouth_world") if is_instance_valid(form) and form.has_method("mouth_world") else null
		var bone_now := skeleton.global_transform * skeleton.get_bone_global_pose(_his_head)
		_mouth_in_head = bone_now.affine_inverse() * (at as Vector3) if at is Vector3 and (at as Vector3).is_finite() \
			else Vector3(0.0, -0.05, -0.2) / maxf(_scale(), 0.01)
	return head * _mouth_in_head


func _face() -> Basis:
	var head := _head_world()
	var forward := (_mouth() - head.origin)
	if forward.length_squared() < 1e-6:
		return Basis(Vector3.UP, _yaw)
	return Basis.looking_at(forward.normalized(), Vector3.UP)


func _typing() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


# Helpers.

## Her facing: her body's, from her skeleton (hips to the base of her neck), not her root node's, which unfplap's
## presentation can leave turned away from her body; the root's only when the skeleton cannot say.
func _her_forward() -> Vector3:
	if is_instance_valid(mare_skel) and _her_hips >= 0 and _her_neck >= 0:
		var d := mare_skel.global_transform.basis * (mare_skel.get_bone_global_pose(_her_neck).origin - mare_skel.get_bone_global_pose(_her_hips).origin)
		d.y = 0.0
		if d.length_squared() > 0.0001:
			return d.normalized()
	return _root_forward()


func _root_forward() -> Vector3:
	var forward := -mare.global_basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD


func _scale() -> float:
	return skeleton.global_transform.basis.get_scale().x if is_instance_valid(skeleton) else 1.0


func _her_scale() -> float:
	return mare_skel.global_transform.basis.get_scale().x if is_instance_valid(mare_skel) else 1.0


func _seated_vr() -> bool:
	var game: Node = Mods.game if is_instance_valid(Mods.game) else null
	return (game != null and game.get("seated_vr") == true) or rig.get("headset_view") == true


## The pony unfplap marks for its act (start.gd sets "sex_active" on her body before the part is shown).
func _find_mare() -> Node3D:
	var root: Node = Mods.game if is_instance_valid(Mods.game) else get_tree().current_scene
	if root == null:
		return null
	for node: Node in root.find_children("*", "CharacterBody3D", true, false):
		if node != avatar and node != rig and bool(node.get_meta("sex_active", false)):
			return node as Node3D
	return null


func _body_above(node: Node) -> Node3D:
	var at := node
	while at != null and not (at is CharacterBody3D):
		at = at.get_parent()
	return at as Node3D


## His tail laid aside for the act, through the game's own tail motion (hybrid_tail_motion.gd on his hair rig: the
## springs and floor contacts that draw it; its aside swing, eased by the game), and put back exactly after.
var _aside_before: Variant = null


func _tail_aside(on: bool) -> void:
	var motion: Variant = avatar.get("tail_motion") if is_instance_valid(avatar) else null
	if not (motion is Object) or (motion as Object).get("aside_goal") == null:
		return
	if on:
		_aside_before = (motion as Object).get("aside_goal")
		(motion as Object).set("aside_goal", TAIL_ASIDE)
	elif _aside_before != null:
		(motion as Object).set("aside_goal", _aside_before)
		_aside_before = null


static func _skeleton_of(body: Node) -> Skeleton3D:
	var value: Variant = body.get("skeleton")
	if value is Skeleton3D:
		return value
	var found := body.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## Their bodies ignore each other's collision for the act (his pony and his rig against hers), and again after.
func _except(on: bool) -> void:
	if on:
		_excepted.clear()
		for mine: Variant in [avatar, rig]:
			if mine is PhysicsBody3D and mare is PhysicsBody3D and mine != mare:
				(mine as PhysicsBody3D).add_collision_exception_with(mare)
				_excepted.append(mine)
		return
	for mine: Variant in _excepted:
		if is_instance_valid(mine) and is_instance_valid(mare):
			(mine as PhysicsBody3D).remove_collision_exception_with(mare)
	_excepted.clear()


# Her crest (HEAD_LOW).

## Her crest: her body mesh's topmost points along her neck at rest, as [bone, point in that bone's rest frame] pairs from
## her withers toward her poll: the vertices mostly weighted to her two neck bones, in CREST_BINS bins along the line from
## her neck1 to her head, in each the one farthest out on the neck's dorsal side. Found once per body mesh in a session
## (a few ms at the first act with that mare's body).
const CREST_BINS := 10
static var _crest_cache := {}
var _crest: Array = []
var _crest_world := PackedVector3Array()
var _crest_ok := false
var _head_goal := Vector3.INF
var _face_pitch := FACE_PITCH
## The scan's time at this act's start (ms; 0 when cached), for tests and debugging.
var crest_ms := 0.0


static func crest_of(body: Node, skel: Skeleton3D) -> Array:
	var neck1 := skel.find_bone("pony_neck1")
	var neck2 := skel.find_bone("pony_neck2")
	var head := skel.find_bone("pony_head")
	var hips := skel.find_bone("pony_hips")
	if neck1 < 0 or neck2 < 0 or head < 0 or hips < 0:
		return []
	var meshes: Array[MeshInstance3D] = []
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin != null and mi.mesh is ArrayMesh and mi.get_node_or_null(mi.skeleton) == skel:
			meshes.append(mi)
	if meshes.is_empty():
		return []
	var ids := PackedStringArray()
	for mi in meshes:
		ids.append(str(mi.mesh.get_instance_id()))
	var key := ",".join(ids)
	if _crest_cache.has(key):
		return _crest_cache[key]
	var r1 := skel.get_bone_global_rest(neck1).origin
	var line := skel.get_bone_global_rest(head).origin - r1
	var fwd := r1 - skel.get_bone_global_rest(hips).origin
	fwd.y = 0.0
	var dorsal := fwd.normalized().cross(Vector3.UP).normalized().cross(line.normalized()).normalized()
	if dorsal.y < 0.0:
		dorsal = -dorsal
	var best: Array = []
	best.resize(CREST_BINS)
	var best_d := PackedFloat32Array()
	best_d.resize(CREST_BINS)
	best_d.fill(-INF)
	for mi in meshes:
		var bind_bone := PackedInt32Array()
		for b in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(b)
			bind_bone.append(bone if bone >= 0 else skel.find_bone(String(mi.skin.get_bind_name(b))))
		var mesh := mi.mesh as ArrayMesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty() or arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / verts.size()
			for i in verts.size():
				var on_neck := 0.0
				var top_w := 0.0
				var top_bind := -1
				for j in per:
					var b := bones[i * per + j]
					var bone := bind_bone[b] if b < bind_bone.size() else -1
					if bone == neck1 or bone == neck2:
						var w := weights[i * per + j]
						on_neck += w
						if w > top_w:
							top_w = w
							top_bind = b
				if on_neck < 0.6:
					continue
				var local := mi.skin.get_bind_pose(top_bind) * verts[i]
				var at := skel.get_bone_global_rest(bind_bone[top_bind]) * local
				var t := (at - r1).dot(line) / line.length_squared()
				if t < 0.0 or t >= 1.0:
					continue
				var k := int(t * CREST_BINS)
				var d := (at - (r1 + line * t)).dot(dorsal)
				if d > best_d[k]:
					best_d[k] = d
					best[k] = [bind_bone[top_bind], local]
	var out: Array = []
	for row: Variant in best:
		if row is Array:
			out.append(row)
	_crest_cache[key] = out
	return out


func _crest_begin() -> void:
	_crest_ok = false
	_crest = []
	crest_ms = 0.0
	if not HEAD_LOW or not is_instance_valid(mare) or not is_instance_valid(mare_skel):
		return
	var t0 := Time.get_ticks_usec()
	_crest = crest_of(mare, mare_skel)
	crest_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	if _crest.size() < 3:
		return
	_crest_world.resize(_crest.size())
	if not mare_skel.skeleton_updated.is_connected(_on_her_updated):
		mare_skel.skeleton_updated.connect(_on_her_updated)


func _crest_end() -> void:
	_crest_ok = false
	if is_instance_valid(mare_skel) and mare_skel.skeleton_updated.is_connected(_on_her_updated):
		mare_skel.skeleton_updated.disconnect(_on_her_updated)


## Her update (after her modifiers: her act pose, her kiss turn): her crest as drawn.
func _on_her_updated() -> void:
	if not is_instance_valid(mare_skel) or _crest_world.size() != _crest.size():
		return
	var to_world := mare_skel.global_transform
	for i in _crest.size():
		var row: Array = _crest[i]
		_crest_world[i] = to_world * mare_skel.get_bone_global_pose(int(row[0])) * (row[1] as Vector3)
	_crest_ok = true


## Her neck's dorsal side at the crest segment from a to b (up and back, in her midline plane).
func _crest_dorsal(a: Vector3, b: Vector3) -> Vector3:
	var dorsal := _her_forward().cross(Vector3.UP).normalized().cross((b - a).normalized())
	return (-dorsal if dorsal.y < 0.0 else dorsal).normalized()


## The resting place for his muzzle: REST_ALONG of the way along her crest, REST_CLEAR out from it.
func _rest_goal() -> Vector3:
	var n := _crest_world.size()
	var x := clampf(REST_ALONG, 0.0, 1.0) * float(n - 1)
	var i := mini(int(x), n - 2)
	var a := _crest_world[i]
	var b := _crest_world[i + 1]
	return a.lerp(b, x - float(i)) + _crest_dorsal(a, b) * REST_CLEAR * _her_scale()


## The point of her crest nearest `at` and the dorsal side there.
func _crest_nearest(at: Vector3) -> Array:
	var best := _crest_world[0]
	var side := _crest_dorsal(_crest_world[0], _crest_world[1])
	var best_d := INF
	for i in range(1, _crest_world.size()):
		var a := _crest_world[i - 1]
		var ab := _crest_world[i] - a
		var p := a + ab * clampf((at - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
		if at.distance_squared_to(p) < best_d:
			best_d = at.distance_squared_to(p)
			best = p
			side = _crest_dorsal(a, _crest_world[i])
	return [best, side]


# Oral (unfplap's STANDING_ORAL).

## Oral, unfplap's own opt-in (its Poses tab "Enable Oral"; N toggles its STANDING_ORAL edge in a standing act): its
## oral turn turns her about and brings her mouth where her opening was, its contact becomes her mouth, kept on his
## shaft (track() then reports her mouth, so the leak of what he held runs from her mouth). Meanwhile he comes down off
## her back and stands (the rear and the stroke's offset to nothing, his forelegs off her), his head bowed as his standing
## bend leaves it, turned ORAL_ANGLE (40 degrees) off square to her so her head comes under his belly from the side, and
## stepped (an ORAL_STEP_TAU ease) until his member's tip is over her mouth. F is never the game's kiss then (with
## HEAD_LOW, a nuzzle of her crest). N again: her turn back, and he is placed and mounts again as at the act's start.
const POSE_ORAL := "standing_oral"
const ORAL_ANGLE := 0.698132
const ORAL_STEP_TAU := 0.35
## His stepping stops within this of her mouth (m, the tip over it in the ground plane).
const ORAL_SETTLE := 0.03
## The oral pose is live (or its edge), and how far he has come off her back (0 to 1, for tests and debugging).
var oral_active := false
var oral := 0.0
## His tip to her mouth in the ground plane (m), and the angle between their bodies (degrees, for tests and debugging).
var oral_miss := -1.0
var oral_angle_deg := -1.0
var oral_count := 0
var _oral_yaw := NAN
## Her head brought down to him (oral_reach.gd on her skeleton while oral holds), her mouth in her head bone's frame, and
## her mouth's distance to his tip as that pose left it (m), for tests and debugging.
const ORAL_REACH := preload("res://mods/unfplap_stallion/oral_reach.gd")
var _reach: Node
var _her_mouth_in_head := Vector3.INF
var oral_reach_gap := -1.0


## unfplap's live pose view for her act (its id and edge, the contact's kind and target, her oral turn), or null.
func _pose_view() -> Object:
	var session := _her_session()
	var context: Variant = session.get("context") if session != null else null
	var poses: Variant = (context as Object).get("pose") if context is Object else null
	if not (poses is Object) or not (poses as Object).has_method("view"):
		return null
	var view: Variant = (poses as Object).call("view")
	return view as Object if view is Object else null


func _oral_switch(on: bool) -> void:
	if not on and oral_active and is_instance_valid(provider) and bool(provider.call("fluid_waiting")):
		# Out of her mouth with what he held: it runs from her mouth now (oral_active still says so to _leak).
		_leak()
	oral_active = on
	_oral_yaw = NAN
	if is_instance_valid(_reach):
		_reach.call("fade_out", BLEND_S)
	_reach = null
	if on:
		oral_count += 1
		if is_instance_valid(mare_skel):
			if not _her_mouth_in_head.is_finite():
				_her_mouth_in_head = mouth_rest_in_head(mare, mare_skel, _her_head)
			_reach = ORAL_REACH.new()
			_reach.name = "StallionOralReach"
			_reach.set("mouth_local", _her_mouth_in_head)
			mare_skel.add_child(_reach)
			mare_skel.move_child(_reach, mare_skel.get_child_count() - 1)
		if is_instance_valid(provider) and "act_pose" in provider:
			provider.set("act_pose", POSE_ORAL)
		return
	# Back to the mount: placed behind her again once her turn back has settled, as at the start.
	oral = 0.0
	_placed = false
	_still_t = 0.0
	_yaw_seen = NAN
	_approach_on = false
	if is_instance_valid(provider) and "act_pose" in provider:
		provider.set("act_pose", "")


func _oral_frame(delta: float, view: Object, ready: bool) -> void:
	oral = move_toward(oral, 1.0, delta / BLEND_S)
	_hold_yaw()
	# Down off her back: the rear and the offset to nothing (eased as the rear always is), his forelegs off her.
	var change := rear
	var decay := exp(-REAR_OMEGA * delta)
	var temp := (rear_speed + REAR_OMEGA * change) * delta
	rear_speed = (rear_speed - REAR_OMEGA * temp) * decay
	rear = (change + temp) * decay
	offset = offset.lerp(Vector3.ZERO, 1.0 - exp(-delta / 0.2))
	var posed := is_instance_valid(pose)
	if posed:
		pose.set("rear", rear)
		pose.set("offset", offset)
		pose.set("clasp_l", Vector3.INF)
		pose.set("clasp_r", Vector3.INF)
		pose.set("nod", NOD_HEAD)
		pose.call("blend_toward", 1.0, delta / BLEND_S)
	# Her mouth: unfplap's contact once it is her mouth, else her mouth point.
	var mouth := _her_mouth()
	if view != null and str(view.get("contact_kind")) == "mouth":
		var target: Variant = view.get("contact_target")
		if target is Vector3 and (target as Vector3).is_finite():
			mouth = target
	# Turned and stepped once her turn has come half way.
	var turn := clampf(float(view.get("facing_amount")), 0.0, 1.0) if view != null else 0.0
	oral_miss = -1.0
	if turn > 0.5 and mouth.is_finite():
		_oral_step(delta, mouth)
		if posed:
			pose.call("reset_plants")
	# Her head down to his tip once her turn is nearly done and he stands over her mouth.
	if is_instance_valid(_reach):
		# Kept last (unfplap can add modifiers of its own to her skeleton mid-act), but for her tail's clearing when that is
		# last on this skeleton: the two turn different bones.
		var last := mare_skel.get_child_count() - 1
		var behind_tail: bool = is_instance_valid(tail_clear_node) and tail_clear_node.get_parent() == mare_skel and tail_clear_node.get_index() == last
		if _reach.get_index() != (last - 1 if behind_tail else last):
			mare_skel.move_child(_reach, last)
		# The guide when Stallion Parts has one (0.3.7 and later): the tip as the sliders shape it at erect, not the live
		# flare, so her head follows a steady goal.
		var tip_now: Vector3 = provider.call("guide_tip_world") if provider.has_method("guide_tip_world") else Vector3.INF
		if not tip_now.is_finite():
			tip_now = provider.call("tip_world")
		_reach.set("goal", tip_now)
		_reach.set("forward", _her_forward())
		var settled := turn > 0.9 and oral_miss >= 0.0 and oral_miss < 0.1
		_reach.set("weight", move_toward(float(_reach.get("weight")), 1.0 if settled else 0.0, delta / BLEND_S))
		oral_reach_gap = float(_reach.get("reached"))
	# The member toward her mouth; her mouth's depth to the contact keys; what he held leaks when he comes out.
	var root_world: Vector3 = provider.call("root_world")
	if root_world.is_finite() and mouth.is_finite():
		provider.call("act_aim", (mouth - root_world).normalized(), aim_weight)
	provider.call("act_contact", penetration if ready else 0.0)
	if depth_used <= 0.0 and bool(provider.call("fluid_waiting")):
		_leak()
	_place_game_view()
	_kiss_tick()


## His yaw ORAL_ANGLE off square to her (facing back along her, the side nearer his facing now), and his rig stepped so
## his member's tip comes over her mouth.
func _oral_step(delta: float, mouth: Vector3) -> void:
	var back := -_her_forward()
	var square := atan2(-back.x, -back.z)
	if is_nan(_oral_yaw):
		var plus := square + ORAL_ANGLE
		var minus := square - ORAL_ANGLE
		_oral_yaw = plus if absf(angle_difference(plus, _yaw)) <= absf(angle_difference(minus, _yaw)) else minus
	var k := 1.0 - exp(-delta / ORAL_STEP_TAU)
	_yaw = lerp_angle(_yaw, _oral_yaw, k)
	rig.set("rotation", Vector3(0.0, _yaw, 0.0))
	_tell_look()
	var tip: Vector3 = provider.call("tip_world")
	if not tip.is_finite():
		return
	var miss := mouth - tip
	miss.y = 0.0
	oral_miss = miss.length()
	oral_angle_deg = rad_to_deg(absf(angle_difference(_yaw, square)))
	if oral_miss > ORAL_SETTLE:
		var to := rig.global_position + miss * k
		rig.global_position = Vector3(to.x, rig.global_position.y, to.z)



## The act camera in oral (the mounted framings are aimed at her opening and would sit in her head now): "under", square
## to his side away from her body (her body is before him, diagonally), at the height of his tip, looking in under his
## belly between his near legs at her mouth on him; "head", above his withers on that side, looking down at her head
## under him. [] before he has a tip.
func _oral_camera(mode: String, s: float) -> Array:
	var tip: Vector3 = provider.call("tip_world")
	if not tip.is_finite():
		return []
	# His facing is his rig's yaw (his body model faces the other way in its own frame); her body by her hips.
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var rgt := fwd.cross(Vector3.UP).normalized()
	var her_body := mare.global_position
	if is_instance_valid(mare_skel) and _her_hips >= 0:
		her_body = mare_skel.global_transform * mare_skel.get_bone_global_pose(_her_hips).origin
	var away := -1.0 if (her_body - tip).dot(rgt) > 0.0 else 1.0
	if mode == "under":
		var where := tip + (rgt * away * 1.1 + fwd * 0.05) * s
		where.y = maxf(tip.y, avatar.global_position.y + 0.12 * s)
		return [where, tip + Vector3.UP * 0.03 * s]
	var head := _head_world().origin
	return [head + (rgt * away * 0.7 + Vector3.UP * 0.25 - fwd * 0.1) * s, tip.lerp(head, 0.25)]
