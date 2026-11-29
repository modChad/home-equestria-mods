extends Node
## Cloudominium Debug: once a second while Rainbow Dash and Anon are both aboard the Cloudominium,
## prints a [cdbg] line with her support/rest state and how far she slid in the HOUSE'S frame.
## Two probes sample her each physics tick: one first (priority -1000), one last (+1000).
##   phys  = slide during the physics tick (her own step, drift step, recovery...)
##   idle  = slide between ticks (something in _process / an animation / a tween)
## A tick with > 2 cm of slide prints a [cdbg] JUMP line at once.

const DRIFT := "res://world/buildings/cloudominium/cloud_drift.gd"
const PONY_ID := "rainbow_dash"
const JUMP_CM := 2.0

var drift: Node
var pony: Node3D
var _early: Node
var _late: Node
var _last_late := Transform3D()
var _have_late := false
var _early_local := Transform3D()
var _last_frame := Transform3D()
var _phys_cm := 0.0
var _idle_cm := 0.0
var _frame_moves := 0
var _start_local := Vector3.INF
var _timer := 0.0
var _seek := 0.0
## Anchors taken when she settles into a rest (frame-local): root, skeleton bone 0 (her body), pivot.
var _rest_root := Vector3.INF
var _rest_body := Vector3.INF
var _rest_pivot := Vector3.INF
var _body_max := 0.0
var _rest_head := Vector3.INF
var _last_body := Vector3.INF
var _jit_max := 0.0
var _jit_sum := 0.0


class Probe extends Node:
	var run: Callable
	func _physics_process(_d: float) -> void: run.call()


func _ready() -> void:
	Mods.on_node(DRIFT, func(n: Node) -> void: drift = n; print("[cdbg] found CloudDrift"))
	_early = Probe.new(); _early.process_physics_priority = -1001; _early.run = _on_early; add_child(_early)
	_late = Probe.new(); _late.process_physics_priority = 1000; _late.run = _on_late; add_child(_late)


func _find_pony() -> void:
	for nav: Node in get_tree().get_nodes_in_group("pony_navigators"):
		var p: Node3D = nav.get("pony") as Node3D
		if is_instance_valid(p) and str(p.get_meta("relationship_id", "")) == PONY_ID:
			pony = p; print("[cdbg] found ", PONY_ID); return


func _ready_to_log() -> bool:
	if not is_instance_valid(drift) or not is_instance_valid(drift.get("frame")): return false
	if not is_instance_valid(pony):
		_seek -= get_physics_process_delta_time()
		if _seek <= 0.0: _seek = 2.0; _find_pony()
		return false
	return drift.holds(pony.global_position)


func _local() -> Transform3D:
	return (drift.frame as Node3D).global_transform.affine_inverse() * pony.global_transform


## Load check: runs before CloudDrift's step. When the house is about to jump (the clock was
## restored by a load), says where Anon and Dash are in the house's OLD and NEW frames and whether
## the step will drag Anon (aboard), then follows both for 10 s.
var _after_jump := 0.0
func _jump_check() -> void:
	if not is_instance_valid(drift) or not is_instance_valid(drift.get("frame")): return
	var clock := get_node_or_null("/root/TimeOfDay")
	if clock == null: return
	var next: Transform3D = drift.motion(float(clock.active_seconds), drift.pivot)
	var applied: Transform3D = drift.get("_applied")
	var metres := next.origin.distance_to(applied.origin)
	var degrees := rad_to_deg(next.basis.get_rotation_quaternion().angle_to(applied.basis.get_rotation_quaternion()))
	if metres < 0.5 and degrees < 1.0: return
	var frame: Node3D = drift.frame
	var new_frame: Transform3D = next * drift.get("_frame_rest")
	var player: Node3D = drift._player()
	var line := "[cdbg] BIG STEP %.1f m %.1f deg (clock %.0f s)" % [metres, degrees, float(clock.active_seconds)]
	if player != null:
		var feet: Vector3 = drift._feet(player)
		line += " | anon aboard_old=%s aboard_new=%s local_old=%s local_new=%s" % [drift.holds(feet),
			drift.ABOARD.has_point(new_frame.affine_inverse() * feet), frame.to_local(feet), new_frame.affine_inverse() * feet]
	if is_instance_valid(pony):
		line += " | dash support=%s local_old=%s local_new=%s" % ["frame" if pony.get("moving_support") == frame else str(pony.get("moving_support")),
			frame.to_local(pony.global_position), new_frame.affine_inverse() * pony.global_position]
	print(line)
	_dash_save_line(new_frame)
	_after_jump = 10.0
	_spawn_logged = false


## What the loaded save holds for Dash, and where the game will spawn her.
func _dash_save_line(new_frame: Transform3D) -> void:
	var pop: Node = Mods.game.get("population") as Node if Mods.game != null else null
	if pop == null: print("[cdbg] DASH SAVE: no population"); return
	var saved: Dictionary = pop.get("saved")
	if not saved.has(PONY_ID): print("[cdbg] DASH SAVE: no saved row"); return
	var row: Dictionary = saved[PONY_ID]
	var spot: Vector3 = row.get("position", Vector3.INF)
	var candidate: Vector3 = pop.candidate_position(PONY_ID)
	print("[cdbg] DASH SAVE region=%s residence=%s resume=%s resuming=%s live_now=%s | saved local=%s | candidate local=%s | home local=%s" % [
		row.get("region", "?"), pop.residence_region(PONY_ID), row.has("resume"), pop.resuming(PONY_ID),
		(pop.get("live") as Dictionary).has(PONY_ID), new_frame.affine_inverse() * spot,
		new_frame.affine_inverse() * candidate, new_frame.affine_inverse() * pop.home_position(PONY_ID)])
	if row.get("resume") is Dictionary: print("[cdbg] DASH SAVE resume state: ", row.resume)


var _spawn_logged := true


func _after_jump_log() -> void:
	if _after_jump <= 0.0 or not is_instance_valid(drift): return
	var before := int(_after_jump)
	_after_jump -= get_physics_process_delta_time()
	if int(_after_jump) == before: return
	var frame: Node3D = drift.frame
	var player: Node3D = drift._player()
	var line := "[cdbg] after load %ds:" % (10 - before)
	if player != null: line += " anon local=%s aboard=%s" % [frame.to_local(drift._feet(player)), drift.holds(drift._feet(player))]
	if not is_instance_valid(pony): _find_pony()
	if is_instance_valid(pony):
		line += " | dash local=%s support=%s" % [frame.to_local(pony.global_position), "frame" if pony.get("moving_support") == frame else str(pony.get("moving_support"))]
		if not _spawn_logged:
			_spawn_logged = true
			var pop: Node = Mods.game.get("population") as Node if Mods.game != null else null
			var saved: Dictionary = pop.get("saved") if pop != null else {}
			print("[cdbg] DASH SPAWNED local=%s | saved row still has resume=%s" % [frame.to_local(pony.global_position),
				saved.has(PONY_ID) and (saved[PONY_ID] as Dictionary).has("resume")])
	else: line += " | dash not spawned"
	print(line)


func _on_early() -> void:
	_jump_check()
	if not _ready_to_log(): _have_late = false; return
	_early_local = _local()
	if _have_late:
		var cm := _last_late.origin.distance_to(_early_local.origin) * 100.0
		_idle_cm += cm
		if cm > JUMP_CM: print("[cdbg] JUMP idle %.1f cm" % cm)


func _on_late() -> void:
	_after_jump_log()
	if not _ready_to_log(): _have_late = false; return
	var frame: Node3D = drift.frame
	var moved := frame.global_transform != _last_frame
	if moved: _frame_moves += 1
	_last_frame = frame.global_transform
	var now := _local()
	var cm := _early_local.origin.distance_to(now.origin) * 100.0
	_phys_cm += cm
	if cm > JUMP_CM: print("[cdbg] JUMP phys %.1f cm (frame moved this tick: %s)" % [cm, moved])
	_last_late = now
	_have_late = true
	var body := _body_local()
	if body.is_finite() and _last_body.is_finite():
		var j := body.distance_to(_last_body) * 100.0
		_jit_max = maxf(_jit_max, j); _jit_sum += j
	_last_body = body
	if not _start_local.is_finite(): _start_local = now.origin
	_timer += get_physics_process_delta_time()
	if _timer >= 1.0:
		_timer = 0.0
		_report(now)


func _to_frame(p: Vector3) -> Vector3:
	return (drift.frame as Node3D).global_transform.affine_inverse() * p


## Her drawn body: the average of every bone's final world position (frame-local), INF when
## there's no skeleton. Bone 0 is the armature at her root, so it can't show the body sliding.
func _body_local() -> Vector3:
	var sk: Skeleton3D = pony.get("skeleton") as Skeleton3D
	if sk == null or sk.get_bone_count() < 2: return Vector3.INF
	var sum := Vector3.ZERO
	for b in sk.get_bone_count(): sum += sk.get_bone_global_pose(b).origin
	return _to_frame(sk.global_transform * (sum / sk.get_bone_count()))


## Her head bone (first bone named *head*), frame-local.
var _head_bone := -2
func _head_local() -> Vector3:
	var sk: Skeleton3D = pony.get("skeleton") as Skeleton3D
	if sk == null: return Vector3.INF
	if _head_bone == -2:
		_head_bone = -1
		for b in sk.get_bone_count():
			if sk.get_bone_name(b).to_lower().contains("head"): _head_bone = b; break
		print("[cdbg] head bone: %s" % (sk.get_bone_name(_head_bone) if _head_bone >= 0 else "none"))
	if _head_bone < 0: return Vector3.INF
	return _to_frame(sk.global_transform * sk.get_bone_global_pose(_head_bone).origin)


func _pivot_local() -> Vector3:
	var pv: Node3D = pony.get("pivot") as Node3D
	return _to_frame(pv.global_position) if pv != null else Vector3.INF


func _rest_line(now: Transform3D) -> String:
	if not pony.resting_hold():
		if _rest_root.is_finite(): print("[cdbg] REST END")
		_rest_root = Vector3.INF; return ""
	var body := _body_local(); var piv := _pivot_local(); var head := _head_local()
	if not _rest_root.is_finite():
		_rest_root = now.origin; _rest_body = body; _rest_pivot = piv; _body_max = 0.0; _rest_head = head
		var sk: Skeleton3D = pony.get("skeleton") as Skeleton3D
		print("[cdbg] REST START bone0=%s" % (sk.get_bone_name(0) if sk != null and sk.get_bone_count() > 0 else "none"))
	var b := body.distance_to(_rest_body) * 100.0 if body.is_finite() else -1.0
	_body_max = maxf(_body_max, b)
	var line := " || since rest: root=%.1f cm body=%.1f cm (max %.1f) head=%.1f cm pivot=%.1f cm | 1s body jitter: max %.2f cm/tick sum %.1f cm | body_off_root=(%.2f, %.2f, %.2f)" % [
		now.origin.distance_to(_rest_root) * 100.0, b, _body_max,
		head.distance_to(_rest_head) * 100.0 if head.is_finite() and _rest_head.is_finite() else -1.0,
		piv.distance_to(_rest_pivot) * 100.0 if piv.is_finite() else -1.0, _jit_max, _jit_sum,
		(body - now.origin).x if body.is_finite() else 0.0, (body - now.origin).y if body.is_finite() else 0.0, (body - now.origin).z if body.is_finite() else 0.0]
	_jit_max = 0.0; _jit_sum = 0.0
	return line


func _report(now: Transform3D) -> void:
	var player: Node3D = drift._player()
	var anon_aboard: bool = player != null and drift.holds(drift._feet(player))
	var support: Variant = pony.get("moving_support")
	var sup := "frame" if support == drift.frame else ("null" if not is_instance_valid(support) else str(support.name))
	var posture: Variant = pony.get("posture")
	var post := "none"
	if posture != null:
		post = "%s active=%s settled=%s" % [posture.phase, posture.active(), posture.settled()]
	var thrown: Variant = pony.get("thrown"); var flight: Variant = pony.get("flight")
	print("[cdbg] anon_aboard=%s support=%s rider=%s held=%s thrown=%s flight=%s | posture %s rest_hold=%s sleeping=%s paused=%s | tier=%d far_div=%d clock_asleep=%s full_rate=%s | local=(%.2f, %.2f, %.2f) yaw=%.1f total_slide=%.1f cm | 1s: phys=%.1f cm idle=%.1f cm frame_moves=%d" % [
		anon_aboard, sup, pony in drift.get("_riders"), pony.get("_held"),
		thrown != null and thrown.active(), flight != null and flight.active(),
		post, pony.resting_hold(), pony.get("sleeping"), pony.get("motion_paused"),
		int(pony.get("sim_tier")), int(pony.get("far_tick_divisor")), pony.get("_clock_asleep"), pony.needs_full_rate(),
		now.origin.x, now.origin.y, now.origin.z, rad_to_deg(now.basis.get_euler().y),
		_start_local.distance_to(now.origin) * 100.0, _phys_cm, _idle_cm, _frame_moves] + _rest_line(now))
	_phys_cm = 0.0; _idle_cm = 0.0; _frame_moves = 0
