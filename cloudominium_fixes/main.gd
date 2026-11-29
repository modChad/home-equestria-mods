extends Node
## Cloudominium Fixes (modChad). No game files replaced.
##
## Load fix: the Cloudominium's pose is a function of the game clock (cloud_drift.gd motion()).
## Loading a save restores the clock and puts Anon (and later the ponies) at their saved world spots,
## which already match the house's saved pose; but the house itself only moves on CloudDrift's next
## step, and that step carries whoever stood inside the house's OLD pose. Anon usually did (its box
## is 57 x 73 m), so he was carried by the whole jump (a 101 degree turn in the test) and landed out
## on the cloud. Here, just before that step, a jump that comes with a restored clock and a moved
## Anon is a load: the house goes straight to its pose and nothing is carried.
## A sleep / fast-forward (the clock runs, Anon stays put) and a teleport into the house (Anon moves,
## the clock doesn't jump) are left to the game, which carries him correctly there.
##
## Dash after a load: a pony saved out in the world comes back at her saved spot (pony_population
## "resume"), but a sky-home pony whose spot is inside her Cloudominium always spawns at its door
## (night_rest.gd sky_spawn_at: right when she streams back in, as the house has moved since; not
## after a load, which brings the house back to its saved pose). Her saved spot is read while the
## save's "resume" is still there, kept in the house's frame, and when she spawns she is put back on
## it and her resume (lying, sitting, following) is asked for again.
##
## Smooth steps: the house moves in ~1-2 cm steps every 0.1 s (STEP_SECONDS). Things drawn with
## physics interpolation hide them, but Anon's body poses itself in _process from his camera's
## un-interpolated transform, so his lying legs jumped against the bed ten times a second (and a
## sleeping pony twitched). While Anon is aboard the house steps every physics tick instead (steps of
## a few mm); its once-a-second rider/loose-item refresh keeps its own cadence.
##
## Frozen ponies: "Ponies freeze while I talk or type" (world/ai/talk_freeze.gd) disables the pony's
## node, and with it her _follow_moving_support(), so she stayed put in the world while the house
## floated on. After each step, a frozen pony riding the house is carried by that same function
## (feet, hoof plants and stance too); it records the frame, so nothing is carried twice when she
## thaws.
##
## Anon's feet and menus (from Better Balloon, copied, not shared): his desktop body plants its feet
## in the world and steps when his hips leave them, so he walked on the spot; and the briefcase, a
## pony's card, the clothes menu, the Tab menu and the map are panels placed in the world, so they
## stayed behind. While he is aboard, each frame before his body plans its steps, they move with
## the house.

const DRIFT := "res://world/buildings/cloudominium/cloud_drift.gd"
const CLOCK := "/root/TimeOfDay"
const TAG := "[cloudominium_fixes]"
## The house is about to move more than an ordinary step (~6 cm, 0.01 deg per 0.1 s).
const JUMP_METRES := 0.5
const JUMP_DEGREES := 1.0
## Clock seconds in one physics tick that only a restore makes (a 60x fast-forward is 1 s a tick).
const CLOCK_JUMP := 30.0
## Anon moved this far in the house's frame since the last tick: placed by the load.
const MOVED_METRES := 2.0
const NIGHT_REST := preload("res://world/life/night_rest.gd")
## Seconds a remembered spot waits for her to spawn.
const SPAWN_WAIT := 180.0

var drift: Node
var _bodies: Array[Node] = []    # Anon's bodies (player/anon_body.gd), desktop and couch rest
var _feet_last := Transform3D()
var _feet_frame: Node3D
var _early: Node
var _late: Node
var _last_clock := NAN
var _last_feet := Vector3.INF   # Anon's feet in the house's frame after the last step
var _restores: Dictionary = {}  # id -> {"local": Transform3D in the house frame, "resume": Dictionary, "until": float}


class Probe extends Node:
	var run: Callable
	func _physics_process(_d: float) -> void: run.call()


class FrameProbe extends Node:
	var run: Callable
	func _process(_d: float) -> void: run.call()


func _ready() -> void:
	Mods.on_node(DRIFT, func(n: Node) -> void: drift = n; _last_feet = Vector3.INF)
	# Before CloudDrift's step (priority 0) and after everything.
	_early = Probe.new(); _early.process_physics_priority = -1000; _early.run = _before_drift; add_child(_early)
	_late = Probe.new(); _late.process_physics_priority = 1000; _late.run = _after_drift; add_child(_late)
	# Before Anon's body plans its feet (its _process, priority 0).
	var frame_probe := FrameProbe.new(); frame_probe.process_priority = -1000; frame_probe.run = _carry_anon; add_child(frame_probe)
	Mods.on_node("res://player/anon_body.gd", _add_body)


func _add_body(body: Node) -> void:
	if body not in _bodies: _bodies.append(body)


func _drift_ok() -> bool:
	return is_instance_valid(drift) and is_instance_valid(drift.get("frame")) and is_instance_valid(drift.get("shell"))


func _clock() -> float:
	var clock := get_node_or_null(CLOCK)
	return float(clock.active_seconds) if clock != null else NAN


func _before_drift() -> void:
	_load_check()
	_smooth_steps()


func _anon_aboard() -> bool:
	if not _drift_ok(): return false
	var player: Node3D = drift._player()
	return player != null and drift.holds(drift._feet(player))


## A step this tick instead of in up to 0.1 s; the rider refresh still counts real time.
func _smooth_steps() -> void:
	if not _anon_aboard(): return
	var left: Variant = drift.get("_step_left")
	if not (left is float) or float(left) <= 0.0: return
	var delta := get_physics_process_delta_time()
	drift.set("_step_left", 0.0)
	var riders: Variant = drift.get("_riders_left")
	if riders is float: drift.set("_riders_left", float(riders) + float(drift.STEP_SECONDS) - delta)


func _load_check() -> void:
	var t := _clock()
	var clock_jumped := is_finite(t) and is_finite(_last_clock) and absf(t - _last_clock) > CLOCK_JUMP
	_last_clock = t
	if not clock_jumped or not _drift_ok(): return
	var next: Transform3D = drift.motion(t, drift.pivot)
	var applied: Transform3D = drift.get("_applied")
	var metres := next.origin.distance_to(applied.origin)
	var degrees := rad_to_deg(next.basis.get_rotation_quaternion().angle_to(applied.basis.get_rotation_quaternion()))
	if metres < JUMP_METRES and degrees < JUMP_DEGREES: return
	var player: Node3D = drift._player()
	if player != null and _last_feet.is_finite():
		var feet: Vector3 = (drift.frame as Node3D).to_local(drift._feet(player))
		if feet.distance_to(_last_feet) < MOVED_METRES: return   # he stayed put: a time skip
	_place_house(next)
	print("%s load: house set to its saved pose (%.0f m, %.0f deg), nothing carried" % [TAG, metres, degrees])


## What CloudDrift._move() does, without carrying anyone or anything: everyone was placed for
## this pose already. Ponies on the house forget the old frame so they don't follow the jump.
func _place_house(next: Transform3D) -> void:
	_restores.clear()
	drift.set("_applied", next)
	(drift.shell as Node3D).global_transform = next * (drift.get("_shell_rest") as Transform3D)
	var frame: Node3D = drift.frame
	frame.global_transform = next * (drift.get("_frame_rest") as Transform3D)
	for navigator: Node in get_tree().get_nodes_in_group("pony_navigators"):
		var pony: Node = navigator.get("pony")
		if is_instance_valid(pony) and pony.get("moving_support") == frame:
			pony.set("_support_transform", frame.global_transform)
	var moved: Variant = drift.get("on_moved")
	if moved is Callable and (moved as Callable).is_valid(): (moved as Callable).call(frame.global_transform)


func _after_drift() -> void:
	if not _drift_ok(): _last_feet = Vector3.INF; return
	_watch_sky_resumes()
	_carry_frozen()
	var player: Node3D = drift._player()
	_last_feet = (drift.frame as Node3D).to_local(drift._feet(player)) if player != null else Vector3.INF


func _population() -> Node:
	var game: Node = Mods.game
	return game.get("population") as Node if is_instance_valid(game) else null


## Remembers each sky-home pony's saved spot inside her Cloudominium while the load's "resume" is
## there, and puts her back on it once she has spawned at the door.
func _watch_sky_resumes() -> void:
	var population := _population()
	if population == null: return
	var frame: Node3D = drift.frame
	var now := Time.get_ticks_msec() * 0.001
	var saved: Dictionary = population.get("saved")
	var live: Dictionary = population.get("live")
	for id: String in NIGHT_REST.SKY_HOMES:
		var row: Dictionary = saved.get(id, {})
		if row.get("resume") is Dictionary and not _restores.has(id) and not live.has(id):
			var spot: Vector3 = row.get("position", Vector3.INF)
			var house := _sky_house(id)
			if spot.is_finite() and house != null and house.contains(spot):
				var rot: Vector3 = row.get("rotation", Vector3.ZERO)
				var world := Transform3D(Basis.from_euler(rot), spot)
				_restores[id] = {"local": frame.global_transform.affine_inverse() * world,
					"resume": (row.resume as Dictionary).duplicate(true), "until": now + SPAWN_WAIT}
		if not _restores.has(id): continue
		var entry: Dictionary = _restores[id]
		if now > float(entry.until): _restores.erase(id); continue
		var actor: Variant = live.get(id, {}).get("actor")
		if not (actor is Node3D and is_instance_valid(actor)): continue
		_restores.erase(id)
		_put_back(id, actor as Node3D, frame.global_transform * (entry.local as Transform3D), entry.resume, population)


func _sky_house(id: String) -> Node3D:
	var game: Node = Mods.game
	var rest: Node = game.get_node_or_null("NightRest") if is_instance_valid(game) else null
	return rest.call("_sky_house", id) as Node3D if rest != null and rest.has_method("_sky_house") else null


func _put_back(id: String, actor: Node3D, at: Transform3D, resume: Dictionary, population: Node) -> void:
	if actor.get("_held") == true: return
	if actor.has_method("reset_motion"): actor.reset_motion(at)
	else: actor.global_transform = at
	var frame: Node3D = drift.frame
	if actor.has_method("set_moving_support"):
		actor.set_moving_support(frame)
		var riders: Variant = drift.get("_riders")
		if riders is Array and not (riders as Array).has(actor): (riders as Array).append(actor)
	if not resume.is_empty() and population.has_method("_resume"): population.call("_resume", id, actor, resume)
	print("%s load: %s put back at her saved spot in the Cloudominium (resume %s)" % [TAG, id, resume])


## Frozen (process-disabled) ponies riding the house follow it as their own step would have.
func _carry_frozen() -> void:
	var frame: Node3D = drift.frame
	var riders: Variant = drift.get("_riders")
	if not riders is Array: return
	for pony: Variant in riders:
		if not (pony is Node3D and is_instance_valid(pony)): continue
		var node := pony as Node3D
		if node.can_process() or node.get("moving_support") != frame: continue
		if node.has_method("_follow_moving_support"): node.call("_follow_moving_support")


## Each frame, before Anon's body plans its steps: his planted feet and open panels move with the
## house while he is aboard.
func _carry_anon() -> void:
	if not _anon_aboard(): _feet_frame = null; return
	var frame: Node3D = drift.frame
	var now := frame.global_transform
	if frame != _feet_frame:
		_feet_frame = frame; _feet_last = now
		return
	if now == _feet_last: return
	var motion := now * _feet_last.affine_inverse()
	_feet_last = now
	_carry_panels(motion)
	var turn := motion.basis.get_euler().y
	for index: int in range(_bodies.size() - 1, -1, -1):
		var avatar: Node = _bodies[index]
		if not is_instance_valid(avatar): _bodies.remove_at(index); continue
		if not avatar.is_inside_tree(): continue
		var feet: Variant = avatar.get("_feet")
		if not feet is Array: continue
		for foot: Variant in feet:
			if not foot is Dictionary: continue
			for key: String in ["planted", "from", "to"]:
				var p: Variant = (foot as Dictionary).get(key)
				if p is Vector3 and (p as Vector3).is_finite(): foot[key] = motion * (p as Vector3)
			if (foot as Dictionary).get("yaw") is float: foot.yaw = float(foot.yaw) + turn
		var last_hip: Variant = avatar.get("_last_hip")
		if last_hip is Vector3 and (last_hip as Vector3).is_finite(): avatar.set("_last_hip", motion * (last_hip as Vector3))


## The briefcase (not in his hand or being moved), a pony's card, the clothes menu, the desktop Tab
## strip and the map, while open.
func _carry_panels(motion: Transform3D) -> void:
	var game: Node = Mods.game
	var inventory: Variant = game.get("inventory") if is_instance_valid(game) else null
	if not is_instance_valid(inventory): return
	var panels: Array[Node3D] = []
	var case: Variant = inventory.get("case")
	if case is Node3D and (case as Node3D).visible and str(inventory.get("holding_case")) == "" and inventory.get("_moving_case") != true:
		panels.append(case)
	var inspector: Variant = inventory.get("inspector")
	if is_instance_valid(inspector) and inspector.get("active") == true:
		var card: Variant = inspector.get("panel")
		if card is Node3D and (card as Node3D).visible: panels.append(card)
	var customizer: Variant = inventory.get("customizer")
	if customizer is Node3D and customizer.get("opened") == true: panels.append(customizer)
	var wrist: Variant = inventory.get("wrist")
	if wrist is Node3D and inventory.get("_desktop_wrist") == true and (wrist as Node3D).visible: panels.append(wrist)
	var map: Variant = inventory.get("map_menu")
	if map is Node3D and (map as Node3D).is_visible_in_tree() and inventory.has_method("_map_open") and bool(inventory.call("_map_open")): panels.append(map)
	for panel: Node3D in panels: panel.global_transform = motion * panel.global_transform
