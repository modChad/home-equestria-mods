extends SkeletonModifier3D
## Lively Manes and Tails' layer on one pony's tail: a SkeletonModifier3D on her hair skeleton, after the
## game's own tail (hybrid_tail_motion.gd, "NativeTailMotion"), so it runs on the pose the game's
## springs and contacts just wrote and turns the six tail joints further.
##
## The tail model (approved in the Blender bend test, 2026-11-28; see the notes):
## - the first DOCK joints are the dock, the bone and muscle: they follow the motion exactly;
## - the rest are hair: each a soft, lightly damped spring toward the motion's target, pushed the
##   other way whenever the joints above it speed up or slow down. They lag, overshoot and whip.
## Angles are in degrees, Vector2(yaw, pitch) in her own frame, each joint relative to the one
## above. They are added on top of the game's pose, so the game's springs keep doing gravity,
## walking and floor contact underneath, and when the layer fades out the tail is simply the
## game's again (nothing to hand back).
##
## Not clipping: every frame the turned tail is tested against her floor and her body (hips and
## hind legs). If a point of it would go in where the game's own pose did not, the layer's turn is
## scaled down for that frame (halving up to three times, then nothing) and eases back up after.
##
## main.gd adds this node to her hair skeleton only while a motion plays or the hair is still
## moving, and takes it off again after, so the game's own "settled tail" saving still works.

const MOTIONS := preload("res://mods/lively_manes_and_tails/motions.gd")
const DOCK := 2
## Hair springs, joints 3..6 (index 2..5). Stiffness 1/s², damping 1/s, inertia: how hard the hair
## resists the joint above. Approved values (first try with less damping ran away).
const HAIR_STIFFNESS := [0.0, 0.0, 90.0, 60.0, 40.0, 28.0]
const HAIR_DAMPING := [0.0, 0.0, 8.0, 7.0, 6.5, 6.0]
const HAIR_INERTIA := [0.0, 0.0, 1.0, 0.9, 0.8, 0.7]
## Simulation step (s): the bend test ran at 240 Hz; at most MAX_SUBSTEPS per frame.
const SUBSTEP := 1.0 / 240.0
const MAX_SUBSTEPS := 6
## Seconds a motion takes to fade in when another is playing, and to fade out when replaced.
const CROSSFADE := 0.25
## How fast the whole layer fades (1/s) when she becomes busy or free.
const WEIGHT_RATE := 4.0
## Below these (degrees, degrees/s) with nothing playing, the hair counts as still.
const STILL_ANGLE := 0.3
const STILL_SPEED := 1.5
## Body shapes for the clipping test, metres at body scale 1: her hips to chest (the game's own
## tail capsule, hybrid_tail_motion.gd) and each hind leg (femur to hock to hoof).
const BODY_RADIUS := 0.11
const LEG_RADIUS := 0.06
const LEGS := [["pony_femur_L", "pony_tarsal_L", "pony_hoof_L"], ["pony_femur_R", "pony_tarsal_R", "pony_hoof_R"]]
## How fast the clipping scale climbs back (1/s) once nothing would clip.
const CLEAR_RATE := 2.5
## Floor probe: one ray under her rump, refreshed this often (s), when her own floor plane
## (clip_floor_hit) isn't measured.
const FLOOR_EVERY := 0.25

## Seated tail (sitting, lying, asleep, on the spa table, bed or couch): the game's tail can't
## bend far enough at the root to clear what she sits on (its limits are 60° there), so it goes
## through. From the root down, each joint whose end would go under the surface (plus the tail's
## radius there) is bent up about her side axis, in the plane of her back and the surface's up,
## just enough to rest on it: the tail is laid out behind her, never forward between her legs.
## "curl" then turns the joints lying on the surface round to one side. Approved in the Blender
## sitting test (renders/lively_manes_and_tails/blender/tail_seat_test.py, 2026-11-29).
## 0 off, 1 lay, 2 curl: main.gd sets it while she's seated and the setting allows.
var seat_mode := 0
## Most each joint may be bent up by the fix (degrees), past the game's 60/75/80° limits.
const SEAT_LIMIT := [100.0, 85.0, 80.0, 80.0, 75.0, 70.0]
## Curl: each joint lying on the surface turns this much about the surface's up (degrees).
const CURL := [0.0, 12.0, 18.0, 22.0, 26.0, 26.0]
## How fast the curl comes and goes (degrees/s), so it never pops.
const CURL_RATE := 60.0
## The surface under each joint's end: one ray each, this often (s), but only while she's
## settling (her dock moved in the last SEAT_FREEZE seconds) or once it has moved SEAT_MOVE
## metres from where it was last looked at. Once she's still the surfaces are kept: re-looking at
## a still pony fed back into the fix on the edge of a couch (rainbow asleep, 2026-11-29: the
## tail's end swapped between cushion and floor under it, so it laid out, dropped, laid out...).
const SEAT_EVERY := 0.25
const SEAT_FREEZE := 0.6
const SEAT_MOVE := 0.03
const SEAT_STILL := 0.004
## Drape (user, 2026-11-29): past the end of a couch, bed or table the tail bends down over the
## edge instead of sticking straight out: the first joint past it tips to DRAPE[0], the rest to
## DRAPE[1] (degrees in her back/up plane, 0 straight back, -90 straight down; a little short of
## straight down so it leans away from the side it hangs over). A surface more than DRAPE_DROP
## metres below the one under a joint's head counts as an edge (as does nothing at all).
const DRAPE := [-70.0, -85.0]
const DRAPE_DROP := 0.10
## How fast each joint's lift comes and goes (degrees/s), so a change of surface never snaps.
const LIFT_RATE := 150.0
## Seated, the tail's final pose is smoothed toward the target at this rate (1/s), so jitter from
## the game's own tail contacts (it fights its bend limits against the floor when she sits) or a
## sitting idle moving her hips doesn't come through as a spasm. ~50 ms to settle.
const SEAT_SMOOTH := 20.0
## Seated, the game's own tail flickers: its floor contact pushes the tail up at each 20 Hz
## integration and its bend limits and gravity pull it back, ~10 Hz (seen in game, 2026-11-29,
## references/twitchy tail.webm). Seated, the layer works from a held copy of the game's pose,
## following it slowly (this rate, 1/s; ~0.4 s) so the flicker is filtered out, and fades between
## that and the live pose over SEAT_BASE_FADE seconds as she sits down and gets up.
const SEAT_BASE_RATE := 2.5
const SEAT_BASE_FADE := 0.4
## A surface found above the dock (the top of her tail) isn't one she's sitting on.
const SEAT_ABOVE_DOCK := 0.02

## Running (user, 2026-12-30, from the show: Fluttershy's tail streams level behind her, Pinkie's
## bounces): on top of the motions, by the style main.gd gives her (TAIL_FLOW). Two parts, both nothing
## while she stands, walks or trots slowly:
## - the stream: from a fast trot each stretch of tail turns toward a line straight back off her
##   rump, with a slow wave running down it. The dock goes first, the tip last.
## - the swing: the tail is left behind when she sets off, swings on when she stops, swings wide as
##   she turns, and flies up as her rump drops (each landing), down as it rises.
## "from"/"full": the speeds (m/s at body scale 1) the stream starts and is whole at; "stream": how
## much of it; "kick": how hard landings throw it; "wave"; "quick": how fast the dock and tip answer (rad/s);
## "lift": how much of the "gallop" motion she keeps under it.
const FLOWS := {
	"ribbon": {"from": 1.8, "full": 3.8, "stream": 0.95, "kick": 0.25, "wave": 0.13, "quick": Vector2(16.0, 5.0), "lift": 1.0},
	"bouncy": {"from": 1.8, "full": 3.8, "stream": 0.1, "kick": 2.0, "wave": 0.03, "quick": Vector2(22.0, 11.0), "lift": 0.45},
	# Tied, plaited, dreadlocks: a weight on the end, so it lifts less and swings slower.
	"heavy": {"from": 2.0, "full": 4.2, "stream": 0.6, "kick": 0.9, "wave": 0.05, "quick": Vector2(14.0, 6.0), "lift": 0.6},
	# Broad and all one piece, or arched out off the bones: creases when bent far, so it leans back
	# about half way ("swing": less of every push as well).
	"broad": {"from": 1.8, "full": 3.8, "stream": 0.5, "kick": 0.35, "wave": 0.03, "quick": Vector2(16.0, 8.0), "lift": 0.35, "swing": 0.55},
	# Short and stubby: lifts, but stiffly, with hardly a wave.
	"short": {"from": 1.8, "full": 3.8, "stream": 0.6, "kick": 0.5, "wave": 0.03, "quick": Vector2(24.0, 14.0), "lift": 0.8},
}
## The streaming line, per joint: up against straight back.
const FLOW_LINE := [0.30, 0.12, 0.0, -0.05, -0.08, -0.05]
const FLOW_PUSH := 0.07    # setting off and stopping (per m/s²)
const FLOW_TURN := 0.16    # turning (per rad/s)
const FLOW_DAMP := 0.6     # share of critical damping: swings on once or twice, then hangs
const FLOW_MOST := 0.8     # most of any push
const FLOW_AHEAD := 0.5    # share of a push forward, toward her legs
const FLOW_BEHIND := 0.15  # and the tail stays this far (m, plus its radius) behind her dock
## Pace (m/s) from which the swing answers, and is whole: none at a walk or slow trot.
const FLOW_LIVELY := Vector2(1.0, 2.4)
var flow := ""             # style, "" for none
var flow_on := false       # main.gd: on her hooves and free
var _flow_at := Vector3.INF
var _flow_yaw := 0.0
var _flow_rump := 0.0
var _flow_climb := 0.0
var _flow_pace := Vector3.ZERO
var _flow_push := Vector3.ZERO
var _flow_spin := 0.0
var _flow_bounce := 0.0
var _flow_lively := 0.0
var _flow_time := 0.0
var _rest_back := PackedFloat32Array()
var _flow_share := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _swing: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _swing_rate: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

var pony: Node3D
var bones := PackedInt32Array()
var mount := -1
var limits := PackedFloat32Array()     # degrees per joint
var radii := PackedFloat32Array()
var terminal := 0.17
## 0..1.5: Settings' strength.
var strength := 1.0
## 1 free, .5 resting (sway only, small), 0 busy (nothing): main.gd sets it.
var target_weight := 1.0
var weight := 0.0

## Playing motions: {name, t, dur, held, w, out, scale, side, forced}
var playing: Array[Dictionary] = []
var _ang := PackedVector2Array()
var _vel := PackedVector2Array()
var _acc := PackedVector2Array()
var _clip_scale := 1.0
var _floor_point := Vector3.INF
var _floor_normal := Vector3.UP
var _floor_wait := 0.0
var _body_bones := PackedInt32Array()
## Per joint end: [point, normal] of the surface under it (world), or [] when nothing is close below.
var _seat_floor: Array = []
var _seat_wait := 0.0
## The surface under her dock (see _probe).
var _seat_dock: Dictionary = {}
var _seat_anchor := Vector3.INF
var _seat_last := Vector3.INF
var _seat_still := 0.0
## Per joint: the lift being applied (radians, eased) and the axis it turns about (skeleton space).
var _lift := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _lift_axis: Array[Vector3] = [Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT]
var _curl := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _curl_side := 1.0
## Seated smoothing: the last written local rotation of each joint (empty when not smoothing).
var _smoothed: Array[Quaternion] = []
## Seated base pose: each joint's held local rotation, and how much of it is used (0 live .. 1 held).
var _base: Array[Quaternion] = []
var _base_mix := 0.0
## Her own colliders (body, boop snout...), never taken for a surface.
var _exclude: Array[RID] = []


func bind(owner_pony: Node3D, springs: Object) -> bool:
	pony = owner_pony
	var sk := get_skeleton()
	if sk == null or springs == null: return false
	var list: Variant = springs.get("bones")
	if not list is Array or (list as Array).size() < 6: return false
	# Six joints, as the motions and hair spring tables are written for: a longer tail (a mod's rig)
	# keeps its extra bones on the game's own physics (2026-12-21, security review finding 1).
	# Every one a real bone of this skeleton, else her tail stays the game's (2026-12-30, security
	# review of 2.1.0, finding 2: a broken rig from another mod).
	for k in 6:
		var b: Variant = (list as Array)[k]
		if not b is int or int(b) < 0 or int(b) >= sk.get_bone_count(): return false
	bones = PackedInt32Array((list as Array).slice(0, 6))
	mount = sk.get_bone_parent(bones[0])
	limits.resize(bones.size())
	var lim: Variant = springs.get("angle_limits")
	for k in bones.size():
		var most: Variant = (lim as Array)[mini(k, (lim as Array).size() - 1)] if lim is Array and not (lim as Array).is_empty() else null
		limits[k] = rad_to_deg(float(most)) if _usable(most) else 70.0
	var r: Variant = springs.get("segment_radii")
	radii = PackedFloat32Array([.045, .065, .085, .075, .05, .016])
	if r is PackedFloat32Array and not (r as PackedFloat32Array).is_empty() and Array(r).all(_usable): radii = PackedFloat32Array(r)
	terminal = float(springs.get("terminal_length")) if _usable(springs.get("terminal_length")) else 0.17
	# How far behind her dock each joint's end hangs as modelled.
	_rest_back.resize(bones.size())
	var rest0 := sk.get_bone_global_rest(bones[0]).origin
	var rest_back := sk.global_basis.orthonormalized().inverse() * pony.global_basis.z.normalized()
	for k in bones.size():
		var g := sk.get_bone_global_rest(bones[k])
		var end := sk.get_bone_global_rest(bones[k + 1]).origin if k + 1 < bones.size() else g * Vector3(0.0, terminal, 0.0)
		_rest_back[k] = maxf((end - rest0).dot(rest_back), 0.0)
	_ang.resize(bones.size()); _vel.resize(bones.size()); _acc.resize(bones.size())
	_ang.fill(Vector2.ZERO); _vel.fill(Vector2.ZERO); _acc.fill(Vector2.ZERO)
	_curl_side = -1.0 if randf() < 0.5 else 1.0
	_exclude.clear()
	if pony is CollisionObject3D: _exclude.append((pony as CollisionObject3D).get_rid())
	for n: Node in pony.find_children("*", "CollisionObject3D", true, false):
		_exclude.append((n as CollisionObject3D).get_rid())
	_seat_floor.clear()
	_seat_dock = {}
	_body_bones.clear()
	var body: Variant = pony.get("skeleton")
	if body is Skeleton3D:
		for name in ["pony_hips", "pony_spine3"] + LEGS[0] + LEGS[1]:
			_body_bones.append((body as Skeleton3D).find_bone(name))
	return true


## A size or angle that can be worked with: a number, finite, not negative.
static func _usable(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v) >= 0.0


## Starts `name` (or keeps it going, if it's a held motion already playing). Anything else
## playing fades out over CROSSFADE while this fades in, so the dock never jumps and the hair
## keeps its swing.
func play(name: String, scale := 1.0, forced := false) -> void:
	if not MOTIONS.MOTIONS.has(name): return
	var spec: Array = MOTIONS.MOTIONS[name]
	for row: Dictionary in playing:
		if row.name == name and not row.out and bool(row.held):
			hold(name)
			row.scale = scale
			return
	for row: Dictionary in playing: row.out = true
	playing.append({"name": name, "t": 0.0, "dur": float(spec[0]), "held": bool(spec[1]), "w": 0.0 if not playing.is_empty() else 1.0,
		"out": false, "scale": scale, "side": -1.0 if randf() < 0.5 else 1.0, "forced": forced})


## Keeps a held motion going: its end (and so its fade-out) is pushed back.
func hold(name: String) -> void:
	for row: Dictionary in playing:
		if row.name == name and not row.out:
			row.dur = maxf(float(row.dur), float(row.t) + 1.2)


func stop_all() -> void:
	for row: Dictionary in playing: row.out = true


## The motion she's doing now ("" none).
func current() -> String:
	for i in range(playing.size() - 1, -1, -1):
		if not playing[i].out: return str(playing[i].name)
	return ""


func forced_playing() -> bool:
	for row: Dictionary in playing:
		if not row.out and bool(row.forced): return true
	return false


## True while a motion plays, the hair still moves, or the layer is fading.
func busy() -> bool:
	return not playing.is_empty() or not _still() or seat_mode > 0 or _curl_moving() or _base_mix > 0.001 or _flow_moving()


func _enter_tree() -> void:
	_flow_at = Vector3.INF   # off her a while: no speed read across the gap


func _flow_moving() -> bool:
	if flow == "": return false
	for k in _flow_share.size():
		if _flow_share[k] > 0.002 or _swing[k].length_squared() > 0.00002: return true
	return false


func _curl_moving() -> bool:
	for c in _curl:
		if absf(c) > 0.05: return true
	for l in _lift:
		if absf(l) > 0.001: return true
	return false


func _still() -> bool:
	for k in _ang.size():
		if absf(_ang[k].x) > STILL_ANGLE or absf(_ang[k].y) > STILL_ANGLE: return false
		if absf(_vel[k].x) > STILL_SPEED or absf(_vel[k].y) > STILL_SPEED: return false
	return true


## Set by main.gd while `tail perf` measures: {"rows": {name: {frames, total, max}}, "frames": {frame: µs}}.
var profile: Variant = null


func _process_modification_with_delta(delta: float) -> void:
	if profile == null:
		_step(delta)
		return
	var started := Time.get_ticks_usec()
	_step(delta)
	var spent := Time.get_ticks_usec() - started
	var rows: Dictionary = profile.rows
	var key := str(pony.get("identity").get("display_name")) if is_instance_valid(pony) and pony.get("identity") != null else str(name)
	if not rows.has(key): rows[key] = {"frames": 0, "total": 0, "max": 0}
	var row: Dictionary = rows[key]
	row.frames = int(row.frames) + 1
	row.total = int(row.total) + spent
	row.max = maxi(int(row.max), spent)
	var frame := Engine.get_physics_frames()
	profile.frames[frame] = int(profile.frames.get(frame, 0)) + spent


func _step(delta: float) -> void:
	if not is_instance_valid(pony) or bones.size() < 6: return
	var sk := get_skeleton()
	if sk == null: return
	if delta <= 0.0: return
	delta = minf(delta, 0.1)
	_advance(delta)
	weight = move_toward(weight, target_weight, delta * WEIGHT_RATE)
	if weight <= 0.0005 and _still() and seat_mode == 0 and not _curl_moving() and _base_mix <= 0.001 and not _flow_moving(): return
	_apply(sk, delta)


## Motions' clocks and fades, then the tail's angles: dock exact, hair simulated.
func _advance(delta: float) -> void:
	for row: Dictionary in playing:
		row.t = float(row.t) + delta
		if bool(row.out): row.w = move_toward(float(row.w), 0.0, delta / CROSSFADE)
		else: row.w = move_toward(float(row.w), 1.0, delta / CROSSFADE)
	for i in range(playing.size() - 1, -1, -1):
		var row: Dictionary = playing[i]
		if (bool(row.out) and float(row.w) <= 0.0) or float(row.t) >= float(row.dur): playing.remove_at(i)
	var steps := clampi(ceili(delta / SUBSTEP), 1, MAX_SUBSTEPS)
	var dt := delta / steps
	for s in steps:
		var back := float(steps - 1 - s) * dt   # this substep's time before the frame's end
		for i in bones.size():
			var goal := Vector2.ZERO
			for row: Dictionary in playing:
				goal += MOTIONS.target(str(row.name), float(row.t) - back, float(row.dur), i, float(row.side)) * float(row.w) * float(row.scale)
			goal *= strength
			if i < DOCK:
				var v := (goal - _ang[i]) / dt
				_acc[i] = (v - _vel[i]) / dt
				_vel[i] = v
				_ang[i] = goal
			else:
				var above := Vector2.ZERO
				for j in i: above += _acc[j]
				var a: Vector2 = (goal - _ang[i]) * float(HAIR_STIFFNESS[i]) - _vel[i] * float(HAIR_DAMPING[i]) - above * float(HAIR_INERTIA[i])
				_vel[i] += a * dt
				var lim := limits[i]
				_ang[i] = (_ang[i] + _vel[i] * dt).clamp(Vector2(-lim, -lim), Vector2(lim, lim))
				_acc[i] = a


## Turns the joints on top of the game's pose, scaled down if the tail would clip.
func _apply(sk: Skeleton3D, delta: float) -> void:
	# The game's pose of the chain, read before any write.
	var mount_pose := sk.get_bone_global_pose(mount) if mount >= 0 else Transform3D.IDENTITY
	# Seated: the held, slowly following copy of the game's pose stands in for it (see SEAT_BASE_RATE).
	_base_mix = move_toward(_base_mix, 1.0 if seat_mode > 0 else 0.0, delta / SEAT_BASE_FADE)
	if _base_mix <= 0.0: _base.clear()
	var follow := 1.0 - exp(-SEAT_BASE_RATE * delta)
	var game: Array[Transform3D] = []
	var parent := mount_pose
	for k in bones.size():
		var pose := sk.get_bone_pose(bones[k])
		if _base_mix > 0.0:
			var live := pose.basis.get_rotation_quaternion()
			if _base.size() != bones.size():
				_base.resize(bones.size())
				for j in bones.size(): _base[j] = Quaternion(0, 0, 0, 0)
			var held: Quaternion = _base[k]
			held = live if held.length_squared() < 0.5 else held.slerp(live, follow).normalized()
			_base[k] = held
			var scale := pose.basis.get_scale()
			pose.basis = Basis(live.slerp(held, _base_mix).normalized()).scaled(scale)
		parent = parent * pose
		game.append(parent)
	var to_sk := sk.global_basis.orthonormalized().inverse()
	var up := (to_sk * pony.global_basis.y).normalized()
	var back := (to_sk * pony.global_basis.z)
	back = (back - up * back.dot(up)).normalized()
	var side := back.cross(up).normalized()
	if not up.is_normalized() or not side.is_normalized(): return
	_refresh_floor(sk.global_transform * game[0].origin)
	var shapes := _body_shapes()
	var want := 1.0
	# A running style keeps itself clear point by point (_flow), so it never snaps back all at once.
	if flow == "" and not _clear(sk, game, up, side, 1.0, shapes):
		want = 0.0
		var scale := 0.5
		for i in 3:
			if _clear(sk, game, up, side, scale, shapes): want = scale; break
			scale *= 0.5
	_clip_scale = want if want < _clip_scale else move_toward(_clip_scale, want, delta * CLEAR_RATE)
	var turns := _turns(up, side, weight * _clip_scale)
	if seat_mode == 0 and not _seat_floor.is_empty():
		_seat_floor.clear(); _seat_dock = {}; _seat_anchor = Vector3.INF; _seat_last = Vector3.INF; _seat_still = 0.0
	if seat_mode > 0 or _curl_moving(): turns = _seat_fix(sk, game, turns, delta)
	if flow != "": turns = _flow(sk, game, turns, up, back, side, shapes, delta)
	var parent_rot := mount_pose.basis.get_rotation_quaternion()
	var new_parent_rot := parent_rot
	var smooth := seat_mode > 0
	if not smooth: _smoothed.clear()
	var a := 1.0 - exp(-SEAT_SMOOTH * delta)
	for k in bones.size():
		var game_rot := game[k].basis.get_rotation_quaternion()
		var new_rot: Quaternion = turns[k] * game_rot
		var local := (new_parent_rot.inverse() * new_rot).normalized()
		if smooth:
			if _smoothed.size() != bones.size():
				_smoothed.resize(bones.size())
				for j in bones.size(): _smoothed[j] = Quaternion(0, 0, 0, 0)
			var was: Quaternion = _smoothed[k]
			local = local if was.length_squared() < 0.5 else was.slerp(local, a).normalized()
			_smoothed[k] = local
		sk.set_bone_pose_rotation(bones[k], local)
		new_parent_rot = new_parent_rot * local


## The stream and the swing (see FLOWS), on top of `turns`; returns the new turns. `up`, `back` and
## `side` are hers, in skeleton space.
func _flow(sk: Skeleton3D, game: Array[Transform3D], turns: Array[Quaternion], up: Vector3, back: Vector3, side: Vector3, shapes: Array, delta: float) -> Array[Quaternion]:
	var style: Dictionary = FLOWS[flow]
	var n := bones.size()
	var size := maxf(float(pony.get("body_scale")) if pony.get("body_scale") != null else 1.0, 0.01)
	var at := pony.global_position
	var yaw := atan2(pony.global_basis.z.x, pony.global_basis.z.z)
	var rump := (sk.global_transform * game[0].origin).y
	if not _flow_at.is_finite() or at.distance_to(_flow_at) / delta > 25.0 * size:
		_flow_at = at; _flow_yaw = yaw; _flow_rump = rump
		_flow_pace = Vector3.ZERO; _flow_push = Vector3.ZERO; _flow_spin = 0.0; _flow_bounce = 0.0; _flow_climb = 0.0; _flow_lively = 0.0
	# Her own travel, how it changes, how fast she turns and how her rump goes up and down (less the
	# slow part: a slope isn't a bounce).
	var was := _flow_pace
	_flow_pace = was.lerp((at - _flow_at) / delta / size, 1.0 - exp(-delta * 8.0))
	_flow_push = _flow_push.lerp(((_flow_pace - was) / delta).limit_length(9.0), 1.0 - exp(-delta * 12.0))
	_flow_spin = lerpf(_flow_spin, clampf(wrapf(yaw - _flow_yaw, -PI, PI) / delta, -6.0, 6.0), 1.0 - exp(-delta * 8.0))
	var climb := clampf((rump - _flow_rump) / delta / size, -4.0, 4.0)
	_flow_climb = lerpf(_flow_climb, climb, 1.0 - exp(-delta * 1.5))
	_flow_bounce = lerpf(_flow_bounce, climb - _flow_climb, 1.0 - exp(-delta * 30.0))
	_flow_at = at; _flow_yaw = yaw; _flow_rump = rump
	_flow_time = fmod(_flow_time + delta, 1000.0)
	var pace := Vector2(_flow_pace.x, _flow_pace.z).length()
	var free := 1.0 if flow_on and seat_mode == 0 else 0.0
	var amount := minf(strength, 1.0)
	# Lively while she runs and for a moment after, so the stop swings too.
	var lively := smoothstep(FLOW_LIVELY.x, FLOW_LIVELY.y, pace) * free
	_flow_lively = lively if lively > _flow_lively else move_toward(_flow_lively, lively, delta * (1.2 if free > 0.0 else 4.0))
	var share := smoothstep(float(style.from), float(style.full), pace) * float(style.stream) * free * amount
	var to_sk := sk.global_basis.orthonormalized().inverse()
	var push := to_sk * _flow_push
	push -= up * push.dot(up)
	var pull := -push * FLOW_PUSH - _flow_spin * FLOW_TURN * up.cross(back) - up * (_flow_bounce * float(style.kick))
	# Forward (a stop) less than back: her hind legs are there.
	var ahead := pull.dot(back)
	if ahead < 0.0: pull -= back * (ahead * (1.0 - FLOW_AHEAD))
	pull = pull.limit_length(FLOW_MOST) * (_flow_lively * strength * float(style.get("swing", 1.0)))
	var quick: Vector2 = style.quick
	var steps := clampi(ceili(delta * 120.0), 1, 8)
	var h := delta / steps
	var from_world := sk.global_transform.affine_inverse()
	var per_metre := _sk_per_metre(sk)
	var floor_up := (to_sk * _floor_normal).normalized()
	var floor_at := from_world * _floor_point if _floor_point.is_finite() else Vector3.INF
	var out: Array[Quaternion] = []
	var base := game[0].origin; var pos := base
	for k in n:
		var down := float(k + 1) / n
		var w := lerpf(quick.x, quick.y, down)
		for s in steps:
			_swing_rate[k] += ((pull * down - _swing[k]) * (w * w) - _swing_rate[k] * (2.0 * FLOW_DAMP * w)) * h
			_swing[k] += _swing_rate[k] * h
		_flow_share[k] = lerpf(_flow_share[k], share, 1.0 - exp(-delta * w * 0.5))
		var end := game[k + 1].origin if k + 1 < n else game[k].origin + game[k].basis * Vector3(0.0, terminal, 0.0)
		var seg := turns[k] * (end - game[k].origin)
		var length := seg.length()
		base = end
		if length < 0.0001: out.append(turns[k]); continue
		var dir := seg / length
		var wave := sin(TAU * 1.5 * _flow_time - k * 1.0) * float(style.wave) * down
		var sway := sin(TAU * 0.8 * _flow_time - k * 0.8) * float(style.wave) * 0.7 * down
		var line := (back + up * (float(FLOW_LINE[k]) + wave) + side * sway).normalized()
		var s_k := _flow_share[k] * weight
		var aim := dir * (1.0 - s_k) + line * s_k + _swing[k] * weight
		aim = aim.normalized() if aim.length() > 0.05 else dir
		# Out of her body, hind legs and the floor, never nearer than the game's own pose is.
		var p := pos + aim * length
		var r := float(radii[mini(k, radii.size() - 1)])
		for again in 2:
			for shape: Array in shapes:
				var a := from_world * (shape[0] as Vector3); var b := from_world * (shape[1] as Vector3)
				var c := Geometry3D.get_closest_point_to_segment(p, a, b)
				var need := minf(float(shape[2]) * per_metre + r * 0.5, Geometry3D.get_closest_point_to_segment(base, a, b).distance_to(base))
				var d := p.distance_to(c)
				if d < need and d > 0.0001: p = c + (p - c) * (need / d)
			var b_p := (p - game[0].origin).dot(back)
			# The game's own tail swings forward on a hard stop too: while she's lively, held to where
			# it hangs standing instead of where the game has it now.
			var b_keep := (FLOW_BEHIND * per_metre + r) * minf(down * 2.0, 1.0)
			var b_need := lerpf(minf(b_keep, (base - game[0].origin).dot(back)), minf(b_keep, _rest_back[k]), minf(_flow_lively, weight))
			if b_p < b_need: p += back * (b_need - b_p)
			if floor_at.is_finite():
				var h_p := (p - floor_at).dot(floor_up); var h_need := minf(r, (base - floor_at).dot(floor_up))
				if h_p < h_need: p += floor_up * (h_need - h_p)
			if p.distance_to(pos) > 0.0001: p = pos + (p - pos).normalized() * length
		var new_dir := (p - pos) / length
		out.append((Quaternion(dir, new_dir.normalized()) * turns[k]).normalized() if dir.dot(new_dir) > -0.999 else turns[k])
		pos = p
	return out


## The seated tail fix (see seat_mode), on top of `turns`; returns the new turns.
## Each joint is laid on the surface under its end. Where that surface is more than DRAPE_DROP
## lower than the one under the joint's head (the end of a couch, bed or table), the joint lies
## along the higher surface instead and the joints after it drape down over the edge (DRAPE),
## never below what's under them. Draped joints don't curl.
func _seat_fix(sk: Skeleton3D, game: Array[Transform3D], turns: Array[Quaternion], delta: float) -> Array[Quaternion]:
	var to_world := sk.global_transform
	var from_world := to_world.affine_inverse()
	var to_sk := sk.global_basis.orthonormalized().inverse()
	var n_joints := bones.size()
	# The game's segment of each joint: head to the next head (or the tip).
	var seg: Array[Vector3] = []
	for k in n_joints:
		var end := game[k + 1].origin if k + 1 < n_joints else game[k].origin + game[k].basis * Vector3(0.0, terminal, 0.0)
		seg.append(end - game[k].origin)
	if seat_mode > 0: _refresh_seat(sk, game, turns, to_world)
	var on := PackedByteArray(); on.resize(n_joints); on.fill(0)
	var head := game[0].origin
	var under_head: Array = _surface_sk(_seat_dock, from_world, to_sk) if seat_mode > 0 else []
	var draped := 0          # joints draped so far
	var drape_next := false  # past an edge: every joint from here on drapes
	for k in n_joints:
		var e := head + turns[k] * seg[k]
		var under_end: Array = _surface_sk(_seat_floor[k], from_world, to_sk) if seat_mode > 0 and k < _seat_floor.size() else []
		var need := float(radii[mini(k, radii.size() - 1)])  # skeleton units: the mesh radius is in them
		var lift_goal := 0.0
		var rest_on: Array = under_end
		var drape := drape_next
		if not drape and not under_head.is_empty():
			var drop := INF if under_end.is_empty() else ((under_head[0] as Vector3) - (under_end[0] as Vector3)).dot(under_head[1] as Vector3)
			if drop > DRAPE_DROP * _sk_per_metre(sk):
				rest_on = under_head   # lie along the edge's top; the joints after drape
				drape_next = true
		var frame: Array = rest_on if not rest_on.is_empty() else under_head
		if not frame.is_empty():
			var n: Vector3 = frame[1]
			var back := to_sk * pony.global_basis.z
			back = (back - n * back.dot(n)).normalized()
			var side := back.cross(n).normalized()
			var d := e - head
			var b := d.dot(back)
			var z := d.dot(n)
			var lp := sqrt(b * b + z * z)
			if lp > 0.0001 and side.is_normalized():
				var now := atan2(z, b)
				var want := INF
				if drape:
					want = deg_to_rad(float(DRAPE[0] if draped == 0 else DRAPE[1]))
					if not under_end.is_empty():   # never through what's below
						var point: Vector3 = under_end[0]
						want = maxf(want, asin(clampf((need - (head - point).dot(n)) / lp, -1.0, 1.0)))
				elif not rest_on.is_empty() and (e - (rest_on[0] as Vector3)).dot(n) < need:
					# Toward the angle (in her back/up plane, 0 = straight back, 90° = up) where the
					# end just rests on the surface, on the back side; the shorter way round.
					var point: Vector3 = rest_on[0]
					want = asin(clampf((need - (head - point).dot(n)) / lp, -1.0, 1.0))
				if want != INF:
					var limit := deg_to_rad(float(SEAT_LIMIT[k]))
					lift_goal = clampf(wrapf(want - now, -PI, PI), -limit, limit)
					_lift_axis[k] = side
					if absf(lift_goal) > 0.0001 and not drape: on[k] = 1
		if drape: draped += 1
		_lift[k] = move_toward(_lift[k], lift_goal, deg_to_rad(LIFT_RATE) * delta)
		if absf(_lift[k]) > 0.0001:
			var r := Quaternion(_lift_axis[k], _lift[k])
			for j in range(k, n_joints): turns[j] = (r * turns[j]).normalized()
			e = head + turns[k] * seg[k]
		# Curl: eased in and out, about the surface's up (or hers, once off it); not while draped.
		var curl_goal := float(CURL[k]) if seat_mode == 2 and not drape and (on[k] == 1 or (k > 0 and on[k - 1] == 1)) else 0.0
		_curl[k] = move_toward(_curl[k], curl_goal, CURL_RATE * delta)
		if absf(_curl[k]) > 0.01:
			var axis: Vector3 = (frame[1] as Vector3) if not frame.is_empty() else (to_sk * pony.global_basis.y).normalized()
			var c := Quaternion(axis, deg_to_rad(_curl[k] * _curl_side))
			for j in range(k, n_joints): turns[j] = (c * turns[j]).normalized()
			e = head + turns[k] * seg[k]
		if not under_end.is_empty() and not drape: under_head = under_end
		head = e
	return turns


## Skeleton units per metre (the hair skeleton may be scaled with her).
func _sk_per_metre(sk: Skeleton3D) -> float:
	return 1.0 / maxf(sk.global_basis.get_scale().x, 0.0001)


## A remembered surface as [point, normal] in skeleton space, following whatever it was found on
## (a couch in a drifting cloud house moves with the house); [] when there's none.
func _surface_sk(f: Variant, from_world: Transform3D, to_sk: Basis) -> Array:
	if not f is Dictionary or (f as Dictionary).is_empty(): return []
	var node: Variant = f.get("node")
	var p: Vector3 = f.p
	var nrm: Vector3 = f.n
	if node is Node3D and is_instance_valid(node) and (node as Node3D).is_inside_tree():
		var t := (node as Node3D).global_transform
		p = t * p
		nrm = (t.basis * nrm).normalized()
	return [from_world * p, (to_sk * nrm).normalized()]


## One ray down under her dock and at each joint's end (as the tail is now), from a little above
## the dock, for the bed, couch, spa table or ground under it. Kept relative to what was hit, so a
## surface that moves (a drifting cloud house) carries its tail along. Re-looked at only while
## she's settling, or once she has moved, relative to what she lies on (SEAT_FREEZE, SEAT_MOVE).
func _refresh_seat(sk: Skeleton3D, game: Array[Transform3D], turns: Array[Quaternion], to_world: Transform3D) -> void:
	var dt := get_physics_process_delta_time()
	_seat_wait -= dt
	var dock_world := to_world * game[0].origin
	# Her dock measured on what she lies on, so a drifting house doesn't count as her moving.
	var ref: Variant = _seat_dock.get("node") if _seat_dock is Dictionary else null
	var dock_now := (ref as Node3D).global_transform.affine_inverse() * dock_world if ref is Node3D and is_instance_valid(ref) and (ref as Node3D).is_inside_tree() else dock_world
	_seat_still = _seat_still + dt if _seat_last.is_finite() and dock_now.distance_to(_seat_last) < SEAT_STILL else 0.0
	_seat_last = dock_now
	var have := _seat_floor.size() == bones.size()
	var moved := not _seat_anchor.is_finite() or dock_now.distance_to(_seat_anchor) > SEAT_MOVE
	if have and not moved and (_seat_wait > 0.0 or _seat_still >= SEAT_FREEZE): return
	_seat_wait = SEAT_EVERY
	var space := pony.get_world_3d().direct_space_state if pony.is_inside_tree() else null
	_seat_floor.clear()
	var top := dock_world.y + 0.05
	_seat_dock = _probe(space, dock_world, top, dock_world.y)
	var ref_now: Variant = _seat_dock.get("node")
	_seat_anchor = (ref_now as Node3D).global_transform.affine_inverse() * dock_world if ref_now is Node3D else dock_world
	_seat_last = _seat_anchor
	var head := game[0].origin
	for k in bones.size():
		var end := game[k + 1].origin if k + 1 < bones.size() else game[k].origin + game[k].basis * Vector3(0.0, terminal, 0.0)
		var e := head + turns[k] * (end - game[k].origin)
		head = e
		_seat_floor.append(_probe(space, to_world * e, top, dock_world.y))


## The surface straight under `at` ({} if none within reach): its point and normal in the local
## space of the collider it's on (when that's a Node3D), or in world space.
func _probe(space: PhysicsDirectSpaceState3D, at: Vector3, top: float, dock: float) -> Dictionary:
	if space == null: return {}
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, top, at.z), Vector3(at.x, top - 2.5, at.z))
	query.exclude = _exclude
	var hit := space.intersect_ray(query)
	if hit.is_empty() or (hit.position as Vector3).y > dock - SEAT_ABOVE_DOCK or (hit.normal as Vector3).y < 0.5: return {}
	var node: Variant = hit.get("collider")
	if node is Node3D:
		var inv := (node as Node3D).global_transform.affine_inverse()
		return {"node": node, "p": inv * (hit.position as Vector3), "n": (inv.basis * (hit.normal as Vector3)).normalized()}
	return {"node": null, "p": hit.position, "n": (hit.normal as Vector3).normalized()}


## The cumulative turn of each joint (skeleton space): joint k's own turn on top of all above it.
func _turns(up: Vector3, side: Vector3, scale: float) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	var c := Quaternion.IDENTITY
	for k in bones.size():
		var a := _ang[k] * scale
		c = Quaternion(up, deg_to_rad(a.x)) * Quaternion(side, deg_to_rad(a.y)) * c
		out.append(c.normalized())
	return out


## True when the tail, turned by `scale` of the layer, stays out of her floor and body (or goes no
## further in than the game's own pose does).
func _clear(sk: Skeleton3D, game: Array[Transform3D], up: Vector3, side: Vector3, scale: float, shapes: Array) -> bool:
	var turns := _turns(up, side, weight * scale)
	var to_world := sk.global_transform
	var ours: Array[Vector3] = []
	var theirs: Array[Vector3] = []
	var pos := game[0].origin
	ours.append(pos); theirs.append(game[0].origin)
	for k in range(1, bones.size() + 1):
		var game_point := game[k].origin if k < bones.size() else game[k - 1].origin + game[k - 1].basis * Vector3(0.0, terminal, 0.0)
		pos = pos + turns[k - 1] * (game_point - game[k - 1].origin)
		ours.append(pos); theirs.append(game_point)
	var scale_world := sk.global_basis.get_scale().x
	for k in range(1, ours.size()):
		var r := float(radii[mini(k, radii.size() - 1)]) * scale_world
		var p := to_world * ours[k]
		var q := to_world * theirs[k]
		if _floor_point.is_finite():
			var h := (p - _floor_point).dot(_floor_normal)
			if h < r and h < (q - _floor_point).dot(_floor_normal) - 0.002: return false
		for shape: Array in shapes:
			var need := float(shape[2]) + r * 0.5
			var d := _segment_distance(p, shape[0], shape[1])
			if d < need and d < _segment_distance(q, shape[0], shape[1]) - 0.002: return false
	return true


func _refresh_floor(rump: Vector3) -> void:
	if pony.has_method("clip_floor_hit"):
		var hit: Dictionary = pony.call("clip_floor_hit", rump)
		if not hit.is_empty():
			_floor_point = hit.position; _floor_normal = (hit.normal as Vector3).normalized()
			return
	_floor_wait -= get_physics_process_delta_time()
	if _floor_wait > 0.0: return
	_floor_wait = FLOOR_EVERY
	var space := pony.get_world_3d().direct_space_state if pony.is_inside_tree() else null
	if space == null: return
	var query := PhysicsRayQueryParameters3D.create(rump + Vector3.UP * 0.3, rump + Vector3.DOWN * 2.5)
	if pony is CollisionObject3D: query.exclude = [(pony as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty(): _floor_point = Vector3.INF
	else: _floor_point = hit.position; _floor_normal = (hit.normal as Vector3).normalized()


## [a, b, radius] in world space: hips to chest, and each hind leg's two segments.
func _body_shapes() -> Array:
	var body: Variant = pony.get("skeleton")
	if not body is Skeleton3D or _body_bones.size() < 8: return []
	var s := body as Skeleton3D
	for b in _body_bones:
		if b < 0: return []
	var scale := float(pony.get("body_scale")) if pony.get("body_scale") != null else 1.0
	var p := func(i: int) -> Vector3: return s.global_transform * s.get_bone_global_pose(_body_bones[i]).origin
	return [
		[p.call(0), p.call(1), BODY_RADIUS * scale],
		[p.call(2), p.call(3), LEG_RADIUS * scale], [p.call(3), p.call(4), LEG_RADIUS * scale * 0.8],
		[p.call(5), p.call(6), LEG_RADIUS * scale], [p.call(6), p.call(7), LEG_RADIUS * scale * 0.8],
	]


static func _segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
	return p.distance_to(a + ab * t)
