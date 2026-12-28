extends Node
## Milky Way's visits to town (modChad). She doesn't live in Horseville: she comes in from
## Trottingham on VISIT_DAYS (the game's own day names), appears on the station platform at ARRIVE,
## does her milk round (delivery.gd), spends the day in town and goes home at LEAVE.
##
## In and out of town: the game's population keeps a roster of who lives where and streams ponies
## in near the player. She is put on that roster (region REGION) for the visit and taken off it
## after; the game then adds and removes her itself (never in view, as for any resident). Her row
## is never written to the player's population file (ext/pony_population_config.gd strips it).
##
## Going home: at LEAVE she walks back to the station and is taken off the roster once she is there
## or Anon is no longer about. If Anon is in earshot she says she has to go home first.
## Staying over: if Anon offers her his bed (STAY, in chat, any time during a visit) and her
## answer is a yes, she stays the night when they are good enough friends (milking.gd's trust
## tiers: a friend she half trusts, or closer) and leaves the next morning at ARRIVE instead.
## The Debug tab's "Summon delivery" on any other day brings her in for the rest of that day.

const ID := "milky_way"
const REGION := "horseville"
const VISIT_DAYS := ["Monday", "Wednesday", "Friday"]
const ROUND_DAYS := ["Monday", "Wednesday", "Friday"]   # the visit days she also does a milk round on
const ARRIVE := 9.0                 # game hours
const LEAVE := 23.0
const ROUND_UNTIL := 17.0           # no round is started after this
const DAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]   # the game's order, if its script can't be asked
const STATION := "Zones/HorsevilleTown/RNLScenery/West/Station/Platform"   # as world/express/concourse.gd
const OWNER := "errand:milky_way_home"
const EVERY := 2.0                  # seconds between looks
const EARSHOT := 18.0               # metres: the game speaks generated lines only this near Anon
const AT_STATION := 5.0             # metres from the platform that counts as there
const GONE_AFTER := 600.0           # seconds: taken off the roster this long after setting off, wherever she is
const STAY_WINDOW := 40.0           # seconds her answer may follow Anon's offer
const STAY_TIER := 2                # milking.gd _tier(): 2 = a friend she half trusts
## Anon offering a bed for the night.
const STAY := "\\b(stay (the|for the|to)?\\s*night|stay over|sleep ?over|spend the night|sleep (here|with me|at my|in my)|(my|the|a|spare) bed|stay (with me|here|at (my|mine))|crash (here|at)|don'?t (go|leave)|you (can|could|should) stay)\\b"

var host: Node                      # main.gd
var milking: Node
var delivery: Node
var _wait := 0.0
var _director: Node
var _offered_at := -1000.0
var _left_at := -1.0                # when she set off for the station (seconds), -1 not leaving
var _aim := 0.0
var _nav: Node
var _previous := {}
var _warned := false


func _ready() -> void:
	Mods.on_node("res://world/ai/conversation_director.gd", _on_director)


func _on_director(director: Node) -> void:
	_director = director
	if director.has_signal("transcript") and not director.transcript.is_connected(_on_transcript):
		director.transcript.connect(_on_transcript)
	if director.has_signal("reply") and not director.reply.is_connected(_on_reply):
		director.reply.connect(_on_reply)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0: return
	_wait = EVERY
	if not is_instance_valid(Mods.game) or _population() == null: return
	var clock := get_node_or_null("/root/TimeOfDay")
	if clock == null or clock.get("day") == null or clock.get("hours") == null: return
	_look(int(clock.get("day")), float(clock.get("hours")))


# --- the visit -----------------------------------------------------------------------------

func in_town() -> bool:
	return int(_state().get("visit_day", -1)) >= 0


func _look(day: int, hours: float) -> void:
	var st := _state()
	if not in_town():
		_off_roster()
		if _day_name(day) in VISIT_DAYS and hours >= ARRIVE and hours < LEAVE and int(st.get("visited_day", -1)) != day:
			_arrive(day, true)
		return
	_on_roster()
	var her: Node3D = host.her() if host != null else null
	var visit_day := int(st.visit_day)
	# Time to go: LEAVE on the day she came, or the morning after a night she was asked to stay.
	var stay_day := int(st.get("stay_day", -1))
	var due := day > visit_day or hours >= LEAVE
	if stay_day >= visit_day: due = (day > stay_day and hours >= ARRIVE) or day > stay_day + 1
	if her == null:
		# Not streamed in (Anon is far away): she simply isn't here any more once it's time.
		if due: _gone(day)
		return
	if not bool(st.get("arrived", false)):
		st.arrived = true
		Mods.save_changed()
		if not bool(st.get("summoned", false)): _to_platform(her)
	if bool(st.get("summoned", false)) and is_instance_valid(delivery) and not bool(delivery.call("active")):
		st.summoned = false; st.round_day = day; Mods.save_changed()
		print("[milky_way] visit: summoned round (%s)" % str(delivery.call("summon")))
	if due:
		_go_home(her, day)
		return
	if _left_at >= 0.0: _stop_leaving()
	if is_instance_valid(delivery) and not bool(delivery.call("active")) and int(st.get("round_day", -1)) != day \
			and day == visit_day and hours < ROUND_UNTIL and _day_name(day) in ROUND_DAYS:
		var note := str(delivery.call("summon", true))
		if bool(delivery.call("active")):
			st.round_day = day; Mods.save_changed()
			print("[milky_way] visit: milk round (%s)" % note)


func _arrive(day: int, at_station: bool) -> void:
	var st := _state()
	st.visit_day = day; st.arrived = not at_station; st.stay_day = -1
	Mods.save_changed()
	# Where the game should stream her in: the platform.
	var spot := _platform()
	var population := _population()
	if at_station and spot.is_finite() and population.get("saved") is Dictionary:
		(population.get("saved") as Dictionary)[ID] = {"region": REGION, "position": spot, "rotation": Vector3.ZERO}
	_on_roster()
	print("[milky_way] visit: in town (%s, day %d)" % [_day_name(day), day])


## The Debug tab's "Summon delivery": a round now. Brings her into town first if she isn't.
func summon_round() -> String:
	if not is_instance_valid(Mods.game) or _population() == null: return "Not in a world"
	var her: Node3D = host.her() if host != null else null
	if in_town() and her != null: return str(delivery.call("summon"))
	var clock := get_node_or_null("/root/TimeOfDay")
	var day := int(clock.get("day")) if clock != null and clock.get("day") != null else 0
	var st := _state()
	if not in_town(): _arrive(day, false)
	# Streamed in beside Anon, then the round starts (_look).
	var population := _population()
	var anchor: Variant = population.get("anchor")
	if anchor is Node3D and population.get("saved") is Dictionary:
		(population.get("saved") as Dictionary)[ID] = {"region": REGION, "position": (anchor as Node3D).global_position, "rotation": Vector3.ZERO}
	st.summoned = true
	Mods.save_changed()
	return "She's on her way: a few seconds"


func _to_platform(her: Node3D) -> void:
	var spot := _platform()
	if not spot.is_finite(): return
	var nav: Node = her.get_node_or_null("Navigator")
	var ground: Vector3 = nav.command_support(spot) if nav != null and nav.has_method("command_support") else spot
	if not ground.is_finite(): ground = spot
	her.global_position = ground + Vector3.UP * 0.05
	print("[milky_way] visit: on the platform")


## The station platform in the world, or Vector3.INF when this town has none.
func _platform() -> Vector3:
	var node := Mods.game.get_node_or_null(STATION) as Node3D if is_instance_valid(Mods.game) else null
	if node == null:
		if not _warned: print("[milky_way] visit: no station platform found; she arrives where the game puts her")
		_warned = true
		return Vector3.INF
	return node.global_position


# --- going home ----------------------------------------------------------------------------

func _go_home(her: Node3D, day: int) -> void:
	var eye := _anon()
	var near := eye.is_finite() and eye.distance_to(her.global_position) <= EARSHOT
	if _left_at < 0.0:
		_left_at = _now(); _aim = 0.0
		if is_instance_valid(delivery) and bool(delivery.call("active")): delivery.call("_finish", "going home")
		_nav = her.get_node_or_null("Navigator")
		if _nav != null:
			_previous = {"owner": str(_nav.get("command_owner")), "wander": _nav.get("wander_enabled")}
			_nav.set("command_owner", OWNER)
			if _nav.get("wander_enabled") != null: _nav.set("wander_enabled", false)
		if near and is_instance_valid(delivery):
			var stayed := int(_state().get("stay_day", -1)) >= int(_state().visit_day)
			delivery.call("_say", ("It's morning after the night you stayed over with Anon: you have to catch the train home to Trottingham now. Thank him and say goodbye in a line or two; you'll be back in town on your next delivery day." if stayed \
				else "It's late and you don't live in this town: you have to go home now, the last train to Trottingham is leaving. Tell whoever you're with that you need to go home, in a line or two, and say goodbye. %s" % _stay_hint()), "home", ID, her)
		print("[milky_way] visit: going home")
	var spot := _platform()
	var there := spot.is_finite() and her.global_position.distance_to(spot) <= AT_STATION
	var away := not eye.is_finite() or eye.distance_to(her.global_position) > 30.0
	if there or _now() - _left_at > GONE_AFTER or (away and _now() - _left_at > 20.0):
		_gone(day)
		return
	# Keep walking to the station; a chat holds her until it's over.
	_aim -= EVERY
	if _aim > 0.0 or not is_instance_valid(_nav) or not spot.is_finite(): return
	_aim = 4.0
	if (her.has_method("is_held") and her.is_held()) or her.get("sleeping") == true: return
	if is_instance_valid(_director) and _director.has_method("engaged") and bool(_director.call("engaged", ID)): return
	if str(_nav.get("command_owner")) != OWNER:
		_nav.set("command_owner", OWNER)
		if _nav.get("wander_enabled") != null: _nav.set("wander_enabled", false)
	var goal: Vector3 = _nav.command_support(spot)
	if goal.is_finite(): _nav.command_destination(goal, "walk")


func _stop_leaving() -> void:
	if is_instance_valid(_nav) and str(_nav.get("command_owner")) == OWNER:
		_nav.set("command_owner", str(_previous.get("owner", "")))
		if _previous.get("wander") != null: _nav.set("wander_enabled", _previous.wander)
	_left_at = -1.0; _nav = null; _previous = {}


## Off the roster: the game takes her out of the world itself (out of Anon's sight).
func _gone(day: int) -> void:
	_stop_leaving()
	var st := _state()
	st.visit_day = -1; st.visited_day = day; st.arrived = false; st.summoned = false; st.stay_day = -1
	Mods.save_changed()
	_off_roster()
	print("[milky_way] visit: gone home")


func _stay_hint() -> String:
	var tier := int(milking.call("_tier")) if is_instance_valid(milking) and milking.has_method("_tier") else 0
	if tier >= 3: return "If Anon offers you his bed for the night instead, you'd gladly accept: you trust him. Answer clearly with a yes."
	if tier >= STAY_TIER: return "If Anon offers you his bed for the night instead, you'd accept, a little shy about it. Answer clearly with a yes."
	return "If Anon offers you a bed for the night, decline kindly: you don't know him well enough to stay over. Answer clearly with a no."


# --- staying the night ---------------------------------------------------------------------

func _on_transcript(text: String) -> void:
	if not in_town(): return
	if RegEx.create_from_string(STAY).search(text.to_lower()) != null: _offered_at = _now()


func _on_reply(character_id: String, spoken: String) -> void:
	if character_id != ID or _now() - _offered_at > STAY_WINDOW or not in_town(): return
	_offered_at = -1000.0
	var answer := str(milking.call("answer_of", spoken)) if is_instance_valid(milking) else ""
	print("[milky_way] visit: stay answer: %s (%s)" % [answer, spoken.left(80)])
	if answer != "yes": return
	var tier := int(milking.call("_tier")) if milking.has_method("_tier") else 0
	if tier < STAY_TIER:
		if milking.has_method("_say"): milking.call("_say", "She'd like to, but she doesn't know you well enough to stay over yet")
		return
	var st := _state()
	var clock := get_node_or_null("/root/TimeOfDay")
	st.stay_day = int(clock.get("day")) if clock != null and clock.get("day") != null else int(st.visit_day)
	Mods.save_changed()
	if _left_at >= 0.0: _stop_leaving()
	if milking.has_method("_record"): milking.call("_record", "Anon offered you his bed for the night and you accepted: you're staying over in town tonight and will take the train home in the morning.")
	if milking.has_method("_say"): milking.call("_say", "Milky Way is staying the night: she goes home in the morning")
	print("[milky_way] visit: staying the night")


# --- helpers -------------------------------------------------------------------------------

func _population() -> Node:
	var game: Node = Mods.game
	var population: Variant = game.get("population") if is_instance_valid(game) else null
	return population as Node if population is Node and is_instance_valid(population) and (population as Node).get("config") != null else null


func _on_roster() -> void:
	var population := _population()
	if population == null: return
	var config: Object = population.get("config")
	if config.get("assignments") is Dictionary and str((config.get("assignments") as Dictionary).get(ID, "")) != REGION:
		config.call("assign", ID, REGION)


func _off_roster() -> void:
	var population := _population()
	if population == null: return
	var config: Object = population.get("config")
	if config.get("assignments") is Dictionary and (config.get("assignments") as Dictionary).has(ID):
		config.call("assign", ID, "")


func _day_name(day: int) -> String:
	var script: Variant = load("res://world/ai/pony_schedule.gd") if ResourceLoader.exists("res://world/ai/pony_schedule.gd") else null
	var names: Variant = (script as Script).get_script_constant_map().get("DAYS") if script is Script else null
	var list: Array = names if names is Array and (names as Array).size() == 7 else DAYS
	return str(list[posmod(day, 7)])


func _anon() -> Vector3:
	var game: Node = Mods.game
	if not is_instance_valid(game): return Vector3.INF
	var inv: Variant = game.get("inventory")
	var camera: Variant = inv.get("camera") if inv != null else null
	if camera is Camera3D: return (camera as Camera3D).global_position
	var player: Variant = game.get("player")
	return (player as Node3D).global_position if player is Node3D else Vector3.INF


func _state() -> Dictionary:
	return Mods.state(ID)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
