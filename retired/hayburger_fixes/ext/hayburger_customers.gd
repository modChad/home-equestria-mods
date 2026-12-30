extends "res://world/minigames/hayburger/hayburger_customers.gd"
## Hayburger Fixes (modChad), v1.0.0. Changes to the game's Hayburger customers:
## - Doorway floor: the wall pieces over the door no longer hide the doorway from the walk grid,
##   so customers can route inside (_hf_fix_doorway).
## - Doorway: a customer already inside skips the outside spot and walks straight to the counter
##   (or the kiosk); coming in from the street she goes through the middle of the doorway first.
## - Door priority: ponies coming in give way to fed ponies waiting to leave; a leaving pony waits
##   at most HF_EXIT_WAIT seconds for incoming traffic.
## - Carried: picking a customer up (or throwing her) pauses her visit instead of ending it. Set
##   down, she carries on from where she is: inside, straight back to the counter.
## - Queue: three customers order side by side at the counter as before; up to three more wait in
##   single file behind (HF_QUEUE_*), and the front one steps up when a counter place frees.
## - Repeat orders: a pony served at the counter isn't a counter customer again for
##   HF_COUNTER_COOLDOWN_HOURS game hours (kiosk and day-plan meals unaffected).
## - Stuck customers: after HF_RESPAWN_AFTER route failures in a row she goes back to her spawn point.
## - Bell: a short ding (synthesised here, no sound file) when a pony places her order.
## - Tray: when a customer leaves and no remaining ticket starts with the tray's burger, the tray
##   is cleared (it took no new bun until the shift was restarted).
## Log lines start with "[hayburger_fixes]": the doorway fix at load, and any respawn.

const HF_LOG := "[hayburger_fixes]"
const HF_COUNTER_SLOTS := 3
const HF_CAPACITY := 6
## The line, room-local (before the room's 0.87 depth scale): right half of the 3 m centre aisle,
## leaving the left half free for ponies walking out and for the kiosk. First place behind the
## counter row, then a place every HF_QUEUE_STEP_Z towards the door.
const HF_QUEUE_X := 0.9
const HF_QUEUE_START_Z := 1.2
const HF_QUEUE_STEP_Z := 1.45
const HF_QUEUE_TIMEOUT := 240.0
const HF_ENTRY_REACH := 1.6
## Room-local point just inside the door, on its centre line. Coming in from the street, the walk
## to a counter place or a place in line goes through here first: a straight search from outside
## to a spot off the door's axis cut the jamb and ran out of search budget ("Search budget reached").
const HF_DOOR_VIA := Vector3(0.0, 0.0, 3.4)
## Room-local box counted as inside (the door wall stands at z 5.0).
const HF_INSIDE_X := 5.9
const HF_INSIDE_Z := Vector2(-5.4, 4.8)
## Set down further than this from the restaurant, the visit ends.
const HF_FAR := 40.0

static var _hf_ding_stream: AudioStreamWAV
var _hf_bell: AudioStreamPlayer3D
var _hf_tidy_pending := false
var _hf_tidy_clock := 0.0

# --- Setup, bell, tray -------------------------------------------------------------------------

func setup(game: Node, restaurant: Node3D) -> void:
	super(game, restaurant)
	if not customer_arrived.is_connected(_hf_on_arrived): customer_arrived.connect(_hf_on_arrived)
	if not customer_departed.is_connected(_hf_on_departed): customer_departed.connect(_hf_on_departed)
	_hf_build_bell()
	# The shell and doors are built by now, but give the leaves time to swing open first.
	get_tree().create_timer(3.0).timeout.connect(_hf_fix_doorway)
	print("%s ready: %d at the counter, %d in all" % [HF_LOG, HF_COUNTER_SLOTS, HF_CAPACITY])

func _hf_runtime() -> Node:
	var parent := get_parent()
	return parent if is_instance_valid(parent) and parent.get("shift") != null else null

func _hf_build_bell() -> void:
	if is_instance_valid(_hf_bell) or not is_instance_valid(_restaurant): return
	if _hf_ding_stream == null: _hf_ding_stream = _hf_ding()
	_hf_bell = AudioStreamPlayer3D.new()
	_hf_bell.name = "HayburgerFixesBell"
	_hf_bell.stream = _hf_ding_stream
	_hf_bell.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_hf_bell.volume_db = -10.0  # half the loudness of the first test build (-4 dB)
	_hf_bell.max_distance = 30.0
	_restaurant.add_child(_hf_bell)
	var spot: Node3D = _restaurant.find_child("ServicePoint", true, false) as Node3D
	_hf_bell.position = _restaurant.to_local(spot.global_position) if spot != null else Vector3(1.65, 1.06, -1.4)

## A small counter bell: inharmonic partials with their own decays, 0.7 s, 16-bit mono, fading out
## over its last 60 ms.
static func _hf_ding() -> AudioStreamWAV:
	var rate := 44100
	var count := int(rate * 0.7)
	var data := PackedByteArray()
	data.resize(count * 2)
	var base := 1318.5
	# [frequency ratio, amplitude, decay seconds]
	var partials: Array = [[1.0, 1.0, 0.45], [2.0, 0.25, 0.25], [2.76, 0.4, 0.22], [5.4, 0.2, 0.11], [8.93, 0.1, 0.06]]
	for i in count:
		var t := float(i) / rate
		var s := 0.0
		for p: Array in partials:
			s += float(p[1]) * sin(TAU * base * float(p[0]) * t) * exp(-t / float(p[2]))
		s *= minf(1.0, t / 0.002) * minf(1.0, (float(count - i) / rate) / 0.06)
		data.encode_s16(i * 2, int(clampf(s * 0.42, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav

## Runs after the restaurant's own handler (connected before setup), so the ticket exists by now.
func _hf_on_arrived(id: String, display_name: String) -> void:
	var runtime := _hf_runtime()
	if runtime == null: return
	for order: Dictionary in runtime.shift.snapshot().orders:
		if str(order.get("customer_id", "")) == id:
			if is_instance_valid(_hf_bell): _hf_bell.play()
			return

func _hf_on_departed(_id: String) -> void:
	_hf_tidy_pending = true
	call_deferred("_hf_tidy_tray")

## Clears a burger nobody's ticket can take. Waits while the burger is in a hand (the scraps bin
## still works then), and retries every second until it is done or a ticket fits again.
func _hf_tidy_tray() -> void:
	if not _hf_tidy_pending: return
	var runtime := _hf_runtime()
	if runtime == null: _hf_tidy_pending = false; return
	var data: Dictionary = runtime.shift.snapshot()
	var tray: Array = data.tray
	if data.state != "playing" or tray.is_empty(): _hf_tidy_pending = false; return
	for order: Dictionary in data.orders:
		var recipe: Array = order.get("recipe", [])
		if recipe.size() >= tray.size() and recipe.slice(0, tray.size()) == tray:
			_hf_tidy_pending = false; return
	var bench: Node = runtime.get("bench")
	if is_instance_valid(bench) and bench.get("held") is Dictionary:
		for item: Variant in (bench.held as Dictionary).values():
			if is_instance_valid(item) and str((item as Node).get_meta("kitchen_role", "")) == "burger": return
	if runtime.shift.act("clear"):
		if is_instance_valid(bench) and bench.has_method("refresh"): bench.refresh()
	_hf_tidy_pending = false

func _physics_process(delta: float) -> void:
	super(delta)
	if not _hf_tidy_pending: return
	_hf_tidy_clock += delta
	if _hf_tidy_clock < 1.0: return
	_hf_tidy_clock = 0.0
	_hf_tidy_tray()

# --- Where she is ------------------------------------------------------------------------------

func _hf_inside(actor: Variant) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(_restaurant): return false
	var local: Vector3 = _restaurant.to_local((actor as Node3D).global_position)
	return absf(local.x) < HF_INSIDE_X and local.z > HF_INSIDE_Z.x and local.z < HF_INSIDE_Z.y and local.y > -1.0 and local.y < 3.0

func _hf_far(actor: Variant) -> bool:
	return not is_instance_valid(actor) or (actor as Node3D).global_position.distance_to(_restaurant.global_position) > HF_FAR

func _hf_target(visit: Dictionary) -> String:
	return "SelfServePoint" if visit.self_service else "CustomerPoint"

# --- Queue -------------------------------------------------------------------------------------

func _hf_line(visit: Dictionary) -> int:
	return int(visit.get("hf_line", -1))

## Headed for, or standing at, a counter place.
func _hf_counter_bound(visit: Dictionary) -> bool:
	return not visit.self_service and _hf_line(visit) < 0 and str(visit.phase) in ["", "entry", "service", "counter"]

func _hf_counter_count() -> int:
	var n := 0
	for visit: Dictionary in _visitors.values():
		if _hf_counter_bound(visit): n += 1
	return n

func _hf_queue_length() -> int:
	var n := 0
	for visit: Dictionary in _visitors.values():
		if _hf_line(visit) >= 0: n += 1
	return n

func _hf_used_slots() -> Array:
	var used := []
	for visit: Dictionary in _visitors.values():
		if _hf_line(visit) < 0 and str(visit.phase) in ["", "entry", "service", "counter", "kiosk"]: used.append(visit.slot)
	return used

func _hf_queue_spot(visit: Dictionary, place: int, ponies: bool) -> Vector3:
	var marker: Node3D = _markers.get("CustomerPoint")
	if not is_instance_valid(marker) or not marker.is_inside_tree(): return Vector3.INF
	var y: float = _restaurant.to_local(marker.global_position).y
	var local := Vector3(HF_QUEUE_X, y, HF_QUEUE_START_Z + HF_QUEUE_STEP_Z * place)
	return _supported(visit.actor, _restaurant.to_global(local), 0.0, ponies)

func _destination(visit: Dictionary, marker_name: String, ponies := true) -> Vector3:
	if marker_name == "CustomerPoint" and _hf_line(visit) >= 0:
		return _hf_queue_spot(visit, _hf_line(visit), ponies)
	return super(visit, marker_name, ponies)

## Keeps the line gap-free after someone leaves it; a pony whose place changed walks up.
func _hf_compact(visit: Dictionary) -> void:
	var rank := 0
	for other: Dictionary in _visitors.values():
		if other != visit and _hf_line(other) >= 0 and _hf_line(other) < _hf_line(visit): rank += 1
	if rank == _hf_line(visit): return
	visit.hf_line = rank
	if str(visit.phase) in ["service", "queued"]: _route(visit, "service", "CustomerPoint")

## The front of the line takes a free counter place.
func _hf_try_promote(visit: Dictionary) -> bool:
	if _hf_line(visit) != 0 or not _working or visit.self_service: return false
	if _hf_counter_count() >= HF_COUNTER_SLOTS: return false
	var used := _hf_used_slots()
	for slot in HF_COUNTER_SLOTS:
		if slot in used: continue
		var old_slot: int = visit.slot
		visit.slot = slot
		visit.hf_line = -1
		if _destination(visit, "CustomerPoint", false).is_finite():
			for other: Dictionary in _visitors.values():
				if other != visit and _hf_line(other) > 0:
					other.hf_line = _hf_line(other) - 1
					if str(other.phase) in ["service", "queued"]: _route(other, "service", "CustomerPoint")
			_route(visit, "service", "CustomerPoint")
			return true
		visit.slot = old_slot
		visit.hf_line = 0
	return false

func set_working(value: bool) -> void:
	# Clocking out sends everyone to the kiosk; nopony queues for a counter that is closed.
	if not value:
		for visit: Dictionary in _visitors.values(): visit.hf_line = -1
	super(value)

func _leave(visit: Dictionary, reason: String) -> void:
	visit.hf_line = -1
	super(visit, reason)

# --- Visits ------------------------------------------------------------------------------------

func _route(visit: Dictionary, phase: String, marker: String) -> void:
	# Already inside: no walk back out to the street spot.
	if phase == "entry" and marker == "EntrySpawn" and _hf_inside(visit.actor):
		super(visit, "service", _hf_target(visit))
		return
	super(visit, phase, marker)
	if phase == "service" and marker == "CustomerPoint" and _visitors.has(visit.id): _hf_door_via(visit)

## Outside, headed for the counter or the line: walk to the inside-door point first. The game's
## _advance takes her on from there to visit.goal.
func _hf_door_via(visit: Dictionary) -> void:
	if not str(visit.pending).is_empty() or not (visit.goal as Vector3).is_finite() or _hf_inside(visit.actor): return
	if (visit.get("via", Vector3.INF) as Vector3).is_finite(): return
	var marker: Node3D = _markers.get("CustomerPoint")
	var y: float = _restaurant.to_local(marker.global_position).y if is_instance_valid(marker) else 0.0
	var wanted: Vector3 = _restaurant.to_global(Vector3(HF_DOOR_VIA.x, y, HF_DOOR_VIA.z))
	var via := _supported(visit.actor, wanted)
	if not via.is_finite(): via = _supported(visit.actor, wanted, 0.0, false)
	if not via.is_finite() or _at_position(visit, via): return
	visit.via = via
	if not visit.nav.command_destination(via, "trot"): _release(visit.id, "Navigator refused destination")

func _advance(id: String) -> void:
	if not _visitors.has(id): return
	var visit: Dictionary = _visitors[id]
	if _hf_handle_carry(visit) or not _visitors.has(id): return
	if _hf_line(visit) >= 0:
		_hf_compact(visit)
		if visit.phase == "queued":
			if _clock >= float(visit.deadline):
				_leave(visit, "Queue wait expired"); return
			if _hf_try_promote(visit): return
		elif visit.phase == "service" and str(visit.pending).is_empty() and not (visit.get("via", Vector3.INF) as Vector3).is_finite():
			if _at_goal(visit) or (_stopped_short(visit) and _near(visit, visit.goal, 1.0)):
				visit.nav.stay()
				visit.phase = "queued"
				visit.deadline = _clock + HF_QUEUE_TIMEOUT
				return
	if visit.phase == "entry" and _hf_entry_shortcut(visit): return
	super(id)

## Inside already, or close enough to the street spot with nopony walking out: on to the counter.
func _hf_entry_shortcut(visit: Dictionary) -> bool:
	var pending := str(visit.pending)
	if (not pending.is_empty() and pending != "EntrySpawn") or visit.get("door_hold", false): return false
	if _hf_inside(visit.actor):
		_route(visit, "service", _hf_target(visit)); return true
	var marker: Node3D = _markers.get("EntrySpawn")
	if not is_instance_valid(marker): return false
	if _near(visit, marker.global_position, HF_ENTRY_REACH) and not _crossing(visit, false):
		_route(visit, "service", _hf_target(visit)); return true
	return false

func _hf_handled(actor: Variant) -> bool:
	if not is_instance_valid(actor): return false
	if actor.has_method("is_held") and actor.is_held(): return true
	var why := str(actor.action_interruption_reason()) if actor.has_method("action_interruption_reason") else ""
	return why in ["Being held", "Recovering from a throw"]

## True while the visit is paused for a carry (the rest of _advance is skipped).
func _hf_handle_carry(visit: Dictionary) -> bool:
	var actor: Variant = visit.actor
	if _hf_handled(actor):
		if not visit.get("hf_carried", false):
			visit.hf_carried = true
		visit.deadline = maxf(float(visit.deadline), _clock + 5.0)
		return true
	if not visit.get("hf_carried", false): return false
	if is_instance_valid(actor) and actor.has_method("grounded") and not actor.grounded():
		visit.deadline = maxf(float(visit.deadline), _clock + 5.0)
		return true
	visit.hf_carried = false
	_hf_resume(visit)
	return true

func _hf_resume(visit: Dictionary) -> void:
	var id: String = visit.id
	var nav: Node = visit.nav
	if is_instance_valid(nav) and str(nav.command_owner) != str(visit.owner):
		var current := str(nav.command_owner)
		if current.is_empty() or current == "life:" + id: nav.command_owner = visit.owner
	if not _owned(visit): _release(id, "Navigation ownership changed while carried"); return
	if _hf_far(visit.actor): _release(id, "Carried away from the Hayburger"); return
	var inside := _hf_inside(visit.actor)
	visit.pending = ""
	visit.door_hold = false
	match str(visit.phase):
		"", "entry", "service", "queued":
			_route(visit, "entry", "EntrySpawn")
		"counter", "kiosk":
			visit.returning = true
			if not visit.goal.is_finite() or not nav.command_destination(visit.goal, "trot"):
				_release(id, "Navigator refused destination")
		"eating", "rising":
			_left_booth(visit)
			_leave(visit, "Carried away from her meal")
		_:
			if inside: _route(visit, "exiting", "EntryClearance" if is_instance_valid(_markers.get("EntryClearance")) else "EntrySpawn")
			elif is_instance_valid(_markers.get("DeparturePoint")): _route(visit, "leaving", "DeparturePoint")
			else: _release(id, "Back to the daily routine")

# --- Capacity (the game's MAX_VISITORS is 3; these copies use HF_CAPACITY) -----------------------

func _lease_queue() -> RefCounted:
	var queue := super()
	queue.max_customers = HF_CAPACITY
	return queue

func request_day_visit(id: String, actor: Node3D, owner: String, eat_seconds: float) -> String:
	if not _open: return "The Hayburger is closed"
	if not is_instance_valid(_restaurant) or not _restaurant.is_inside_tree(): return "No Hayburger here"
	if _visitors.size() >= HF_CAPACITY: return "The Hayburger is full"
	var why := _eligibility_reason(id, actor, owner)
	if not why.is_empty(): return why
	if not _claim(id, actor, not _working, owner): return _last_reason if not _last_reason.is_empty() else "No room inside"
	var visit: Dictionary = _visitors[id]
	visit.day = true
	visit.eat_seconds = maxf(10.0, eat_seconds)
	return ""

func _recruit(self_service: bool) -> bool:
	if not _open: return false
	_last_recruit = {"time": _clock, "live": 0, "scanned": 0, "rejected": {}, "result": "full"}
	if _visitors.size() >= HF_CAPACITY: return false
	if not self_service and _hf_counter_count() >= HF_COUNTER_SLOTS and _hf_queue_length() >= HF_CAPACITY - HF_COUNTER_SLOTS: return false
	var population := _population()
	if not is_instance_valid(population):
		_last_recruit.result = "population unavailable"
		return false
	var live: Dictionary = population.get("live")
	var ids: Array = live.keys()
	_last_recruit.live = ids.size()
	_last_recruit.result = "no eligible resident"
	if ids.is_empty(): return false
	var candidate := ""
	var nearest := INF
	for n in mini(CANDIDATE_BUDGET, ids.size()):
		var id := str(ids[(_cursor + n) % ids.size()])
		var actor: Node3D = live[id].get("actor") as Node3D
		_last_recruit.scanned += 1
		var rejection: String = _eligibility_reason(id, actor)
		if not rejection.is_empty():
			_last_recruit.rejected[rejection] = int(_last_recruit.rejected.get(rejection, 0)) + 1
			continue
		var distance := actor.global_position.distance_squared_to(_restaurant.global_position)
		if distance < nearest: candidate = id; nearest = distance
	_cursor = (_cursor + CANDIDATE_BUDGET) % ids.size()
	if candidate.is_empty(): return false
	return _claim(candidate, live[candidate].actor, self_service)

## The game's _claim, with counter places counted only for ponies still headed for the counter (an
## eating customer no longer holds one), and a place in the line once the counter is full.
func _claim(candidate: String, actor: Node3D, self_service: bool, owner := "") -> bool:
	var nav := actor.get_node("Navigator")
	var occupied := _hf_used_slots()
	var identity: Resource = actor.get("identity")
	var display_name := str(identity.get("display_name")) if identity != null else candidate.capitalize()
	if display_name.is_empty(): display_name = candidate.capitalize()
	var visit := {"id": candidate, "display_name": display_name, "actor": actor, "nav": nav,
		"owner": owner if not owner.is_empty() else "leisure:hayburger:%d:%s" % [get_instance_id(), candidate], "slot": 0,
		"previous_owner": nav.command_owner, "previous_wander": nav.wander_enabled,
		"previous_speed": nav.command_speed_limit, "previous_pace": nav.command_pace_target,
		"phase": "", "self_service": self_service, "order_id": "", "announced": false,
		"goal": Vector3.INF, "deadline": _clock + TRAVEL_TIMEOUT, "sat": false, "meal": false,
		"pending": "", "pending_phase": "", "door_hold": false, "hf_line": -1}
	var found_slot := false
	if not self_service and _hf_counter_count() >= HF_COUNTER_SLOTS:
		if _hf_queue_length() < HF_CAPACITY - HF_COUNTER_SLOTS:
			visit.hf_line = _hf_queue_length()
			found_slot = _destination(visit, "CustomerPoint", false).is_finite() \
				and (_hf_inside(actor) or _destination(visit, "EntrySpawn", false).is_finite())
	else:
		for slot in HF_COUNTER_SLOTS:
			if slot in occupied: continue
			visit.slot = slot
			if (_hf_inside(actor) or _destination(visit, "EntrySpawn", false).is_finite()) and _destination(visit, _hf_target(visit)).is_finite():
				found_slot = true
				break
	if not found_slot:
		_cooldowns[candidate] = _clock + FAILED_VISIT_COOLDOWN
		_last_reason = "Restaurant markers need supported, clear floor"
		_last_recruit.result = _last_reason
		return false
	_visitors[candidate] = visit
	if LEGACY.old_jobs():
		nav.stay()
		nav.command_owner = visit.owner
		nav.command_speed_limit = INF
		nav.command_pace_target = -1.0
		if not self_service: nav.set_meta("player_waiting_route",visit.owner)
		actor.set_meta("hayburger_customer", visit.owner)
	else:
		var opts := {"owner": visit.owner}
		if not self_service: opts["nav_metas"] = {"player_waiting_route": visit.owner}
		_lease_queue().claim(candidate, actor, {"hayburger_customer": visit.owner}, opts)
	_route(visit, "entry", "EntrySpawn")
	if not _last_recruit.is_empty(): _last_recruit.result = "recruited " + candidate if _visitors.has(candidate) else _last_reason
	return _visitors.has(candidate)

# --- Door priority --------------------------------------------------------------------------------

## The game lets one direction use the doorway at a time: a pony walking out waits, with no time
## limit, for any pony coming in, and a pony coming in only gives way to one already walking (a
## waiting one "does not count"). With a steady stream of customers, fed ponies never got out.
## Now a pony coming in also gives way to a fed pony waiting to leave, and a leaving (or seated,
## finished) pony waits at most HF_EXIT_WAIT seconds for incoming traffic before going anyway.
const HF_EXIT_WAIT := 5.0

func _crossing(visit: Dictionary, inward: bool) -> bool:
	if not inward:
		if super(visit, inward): return true
		for other: Dictionary in _visitors.values():
			if other != visit and is_instance_valid(other.actor) and other.phase == "exiting" and not str(other.get("pending", "")).is_empty(): return true
		return false
	if not super(visit, inward):
		visit.erase("hf_exit_since")
		return false
	if not visit.has("hf_exit_since"): visit.hf_exit_since = _clock
	return _clock - float(visit.hf_exit_since) < HF_EXIT_WAIT

# --- Counter order cooldown ---------------------------------------------------------------------

## A pony served at the counter isn't recruited as a counter customer again for this many game
## hours (the game allows it again 45 real seconds after her meal; with a long day length that was
## several burgers each in a few game minutes). Kiosk meals and day-plan visits are unaffected.
## Kept for the session (not saved).
const HF_COUNTER_COOLDOWN_HOURS := 4.0
static var _hf_last_counter_meal := {}  # pony id -> game hours (day * 24 + hours)

func _hf_game_hours() -> float:
	var clock := get_node_or_null("/root/TimeOfDay")
	if clock == null: return -1.0
	return float(clock.get("day")) * 24.0 + float(clock.get("hours"))

func _eat(visit: Dictionary) -> void:
	_hf_failures.erase(str(visit.id))
	if not visit.self_service and not visit.get("day", false) and not str(visit.order_id).is_empty():
		var now := _hf_game_hours()
		if now >= 0.0: _hf_last_counter_meal[str(visit.id)] = now
	super(visit)

func _eligibility_reason(id: String, actor: Node3D, day_owner := "") -> String:
	var why := super(id, actor, day_owner)
	if not why.is_empty() or not day_owner.is_empty() or not _working: return why
	if _hf_last_counter_meal.has(id):
		var now := _hf_game_hours()
		if now >= 0.0 and now - float(_hf_last_counter_meal[id]) < HF_COUNTER_COOLDOWN_HOURS: return "ate at the counter recently"
	return why

# --- Doorway floor -----------------------------------------------------------------------------

## The walk grid keeps the first two upward-facing surfaces a downward ray meets in each 0.25 m
## column (walk_grid_service.gd _sample_column, WalkGrid.SPANS), skipping bodies with the
## "navigation_ceiling" meta. Over the Hayburger's doorway a piece of the room's own collision
## (RoomCollision, top 3.40 m) took a slot, so the doorway had no floor and every route inside ran
## out of search budget (diag 2026-12-03: no cells from room z 4.8 to 5.5, doors open).
## RoomCollision also holds the floor, so the whole body can't be marked (test 4 lost the room's
## floor): each overhead shape found over the doorway moves to its own body with the meta (same
## place, same collision layer, so it still blocks and still limits headroom). Moving door leaves
## get the meta themselves. Then the doorway is resampled. Logged by name.
const HF_CEILING_Y := 1.4
const HF_DOOR_COLUMNS := Rect2(-1.25, 4.4, 2.5, 2.2)  # room-local x, z
var _hf_doorway_fixed := false
var _hf_ceilings := {}  # original body -> its HfDoorwayCeiling body

func _hf_fix_doorway() -> void:
	if _hf_doorway_fixed or not is_instance_valid(_restaurant) or not _restaurant.is_inside_tree(): return
	_hf_doorway_fixed = true
	var space := _restaurant.get_world_3d().direct_space_state
	var top_y: float = _restaurant.global_position.y + 30.0
	var bottom_y: float = _restaurant.global_position.y - 5.0
	var moved := 0
	var box := AABB()
	var first := true
	var x := HF_DOOR_COLUMNS.position.x
	while x <= HF_DOOR_COLUMNS.end.x + .001:
		var z := HF_DOOR_COLUMNS.position.y
		while z <= HF_DOOR_COLUMNS.end.y + .001:
			var column: Vector3 = _restaurant.to_global(Vector3(x, 0.0, z))
			var excludes: Array[RID] = []
			var height := top_y
			for attempt in 10:
				var query := PhysicsRayQueryParameters3D.create(Vector3(column.x, height, column.z), Vector3(column.x, bottom_y, column.z), 1, excludes)
				var hit := space.intersect_ray(query)
				if hit.is_empty(): break
				height = hit.position.y - .025
				var body: Object = hit.collider
				if body == null: break
				if body.get_meta("navigation_ceiling", false):
					excludes.append(hit.rid); continue
				if Vector3(hit.normal).y <= .01: continue
				var local_y: float = _restaurant.to_local(hit.position).y
				if local_y <= HF_CEILING_Y: break  # the floor (or threshold) itself
				if _hf_make_ceiling(body, int(hit.shape), local_y): moved += 1
			box = AABB(column, Vector3.ZERO) if first else box.expand(column)
			first = false
			z += WalkGrid_CELL
		x += WalkGrid_CELL
	if moved == 0:
		print("%s doorway: nothing above the doorway took a floor slot" % HF_LOG); return
	box = box.grow(1.0)
	box.position.y = bottom_y; box.size.y = top_y - bottom_y
	for service: Node in get_tree().get_nodes_in_group("pony_navigation"):
		if service.has_method("notify_geometry_changed"): service.notify_geometry_changed(box)
	print("%s doorway: resampled" % HF_LOG)

## True when something changed.
func _hf_make_ceiling(body: Object, shape_index: int, local_y: float) -> bool:
	if body is AnimatableBody3D or not body is StaticBody3D:
		(body as Node).set_meta("navigation_ceiling", true)
		print("%s doorway: %s (top %.2f m up) now counts as a ceiling" % [HF_LOG, (body as Node).get_path(), local_y])
		return true
	var owner_body := body as StaticBody3D
	var owner_id := owner_body.shape_find_owner(shape_index)
	var shape_node := owner_body.shape_owner_get_owner(owner_id) as Node3D
	if shape_node == null or not shape_node is CollisionShape3D: return false
	var ceiling: StaticBody3D = _hf_ceilings.get(owner_body)
	if not is_instance_valid(ceiling):
		ceiling = StaticBody3D.new()
		ceiling.name = "HfDoorwayCeiling"
		ceiling.collision_layer = owner_body.collision_layer
		ceiling.collision_mask = 0
		ceiling.set_meta("navigation_ceiling", true)
		owner_body.get_parent().add_child(ceiling)
		ceiling.global_transform = owner_body.global_transform
		_hf_ceilings[owner_body] = ceiling
	shape_node.reparent(ceiling, true)
	print("%s doorway: shape %s of %s (top %.2f m up) now counts as a ceiling" % [HF_LOG, shape_node.name, owner_body.get_path(), local_y])
	return true

const WalkGrid_CELL := 0.25

# --- Route failures -----------------------------------------------------------------------------

func _release(id: String, reason: String) -> void:
	var visit: Dictionary = _visitors.get(id, {})
	var stuck := not visit.is_empty() and (reason.begins_with("No safe route") or reason.begins_with("Destination is obstructed"))
	var where: Vector3 = _restaurant.to_local((visit.actor as Node3D).global_position) if stuck and is_instance_valid(visit.actor) and is_instance_valid(_restaurant) else Vector3.INF
	super(id, reason)
	if not stuck: return
	_hf_failures[id] = int(_hf_failures.get(id, 0)) + 1
	if int(_hf_failures[id]) >= HF_RESPAWN_AFTER:
		_hf_failures.erase(id)
		_hf_respawn(id, visit.actor, visit.nav, where, reason)

# --- Stuck customers ------------------------------------------------------------------------------

## A pony whose visit ends on a route failure this many times in a row (no successful meal between)
## is moved to her own spawn point from the town's navigation layers (the place the game puts her
## when the world starts), handed back to her day, and not recruited again for a while.
const HF_RESPAWN_AFTER := 3
const HF_RESPAWN_COOLDOWN := 180.0
var _hf_failures := {}  # pony id -> route failures since her last meal

func _hf_respawn(id: String, actor: Variant, nav: Variant, where: Vector3, reason: String) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(nav): return
	var pony := actor as Node3D
	if (pony.has_method("is_held") and pony.is_held()) or pony.get("sleeping") == true: return
	var service: Node = (nav as Node).get("_service") as Node
	if service == null or not service.has_method("spawn_world"): 
		print("%s %s is stuck but has no navigation to respawn with" % [HF_LOG, id]); return
	var spot: Vector3 = service.spawn_world(id, 0)
	if not spot.is_finite():
		print("%s %s is stuck but has no spawn point" % [HF_LOG, id]); return
	var hit := pony.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 60.0, spot - Vector3.UP * 60.0, 1))
	if hit.is_empty() or Vector3(hit.normal).y < .65:
		print("%s %s is stuck but her spawn point %s has no floor" % [HF_LOG, id, spot.snapped(Vector3.ONE * .1)]); return
	var point: Vector3 = hit.position + Vector3.UP * .03
	(nav as Node).call("stay")
	if (nav as Node).has_method("_native_clear"): (nav as Node).call("_native_clear")
	if pony.has_method("reset_motion"): pony.call("reset_motion", Transform3D(pony.global_basis.orthonormalized(), point))
	else: pony.global_position = point
	_cooldowns[id] = _clock + HF_RESPAWN_COOLDOWN
	_reissue_life_goal(id)
	print("%s respawned %s at her spawn point %s after %d failed visits (last: %s; stuck at room %s)" % [HF_LOG, id,
		point.snapped(Vector3.ONE * .1), HF_RESPAWN_AFTER, reason, where.snapped(Vector3.ONE * .01) if where.is_finite() else "unknown"])
