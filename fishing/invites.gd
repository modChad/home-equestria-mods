extends Node
## Fishing: now and then a close friend asks you to go fishing with her. She says so when you are
## beside her, it goes in the notebook, and she walks to the pier, takes a rod and fishes there:
## coming to the pier is your yes. She stays a while; if you never come she goes back to her day
## and nothing is held against you (the favour is withdrawn, not failed). Fishing beside her counts
## as an outing in her diary, through the game's own shared activity (main.gd _bookkeeping).
const PLACE := "landmark:horseville_river_fishing"
const CLOSE := ["good_friend", "best_friend", "blood_brothers", "kindred_soul", "close_friend", "dating", "engaged", "married"]
const NEAR := 6.0
const HOURS := Vector2(7.5, 17.0)
const STAY := 150.0            # game minutes at the pier; once you come she stays as long again
const GAP := Vector2i(3, 5)    # days between invitations, from anypony
const LINES := ["Want to go fishing with me? I'll be at the pier!", "I'm off to the pier to fish. Come with me?", "It's a good day for fishing. Meet me at the pier?"]
const HELLO := ["You came! Grab a rod.", "There you are! They're biting.", "I saved you a spot!"]
var host: Node
var now: Dictionary = {}       # {who, ask, met, seconds, sent, fished}
var asks_override: Node; var runner_override: Node; var bonds_override: Node; var companions_override: Node
var _in := 8.0

func _game() -> Node: return host.tanks._game if is_instance_valid(host.tanks._game) else null
func _asks() -> Node: return asks_override if is_instance_valid(asks_override) else get_tree().get_first_node_in_group("mechanics_asks")
func _runner() -> Node: return runner_override if is_instance_valid(runner_override) else (_game().get_node_or_null("DayRunner") if _game() != null else null)
func _companions() -> Node: return companions_override if is_instance_valid(companions_override) else host.pier_companions
func _bonds() -> Node:
	if is_instance_valid(bonds_override): return bonds_override
	var context: Variant = _game().get("world_context") if _game() != null else null
	var found: Variant = context.get("player_bonds") if is_instance_valid(context) else null
	return found if is_instance_valid(found) else null

func close(id: String) -> bool:
	var bonds := _bonds()
	if bonds == null: return false
	var state: Dictionary = bonds.call("bond_state", id)
	return str(state.get("closeness", state.get("stage", ""))) in CLOSE or str(state.get("stage", "")) in CLOSE

func _physics_process(delta: float) -> void:
	_in -= delta
	if _in > 0.0: return
	_in = 2.0
	if host.tanks.inventory() == null: now = {}; return
	if now.is_empty(): look()
	else: follow(2.0)

func _actor(id: String) -> Node3D:
	var people: Variant = _game().get("population") if _game() != null else null
	var live: Variant = people.get("live") if is_instance_valid(people) else null
	var actor: Variant = (live as Dictionary).get(id, {}).get("actor") if live is Dictionary else null
	return actor if is_instance_valid(actor) else null

## Somepony close, near you and free, at a sensible time of day?
func look() -> bool:
	var clock: Node = get_node("/root/TimeOfDay"); var day := int(clock.get("day")); var hour := float(clock.get("hours"))
	var st: Dictionary = host.state()
	if not st.has("next_invite"): st["next_invite"] = day + 1
	if day < int(st.next_invite) or hour < HOURS.x or hour > HOURS.y or host.derby.running(): return false
	var asks := _asks(); var runner := _runner(); var company := _companions(); var inv: Node = host.tanks.inventory()
	if asks == null or runner == null or company == null or not bool(company.call("day_spot_free")): return false
	var cam: Camera3D = inv.get("camera")
	if not is_instance_valid(cam) or host.at_pier(cam.global_position, 30.0) or _raining(cam.global_position): return false
	var game := _game(); var director: Variant = game.get("director")
	if is_instance_valid(director) and str(director.get("state")) not in ["idle", "", "<null>"]: return false
	var live: Variant = game.get("population").get("live") if is_instance_valid(game.get("population")) else null
	if not live is Dictionary: return false
	for id: String in live:
		var pony := _actor(id)
		if pony == null or not pony.is_visible_in_tree() or pony.get("sleeping") == true or pony.global_position.distance_to(cam.global_position) > NEAR: continue
		if not close(id) or not bool(runner.call("can_inject", id, true)): continue
		return invite(id, pony)
	return false

func _raining(at: Vector3) -> bool:
	var weather: Node = get_tree().get_first_node_in_group("weather")
	var falling: Variant = weather.call("precipitation_at", at) if weather != null and weather.has_method("precipitation_at") else Vector3.ZERO
	return falling is Vector3 and (falling as Vector3).length() > .3

func invite(id: String, pony: Node3D) -> bool:
	var made: Dictionary = _asks().call("create", id, "place:" + PLACE, "thanks", "go fishing together", "invite", 12.0)
	if not made.get("ok", false): _in = 60.0; return false
	now = {"who": id, "ask": str(made.get("id", "")), "met": false, "seconds": 0.0, "sent": false, "fished": false}
	host.state()["next_invite"] = int(get_node("/root/TimeOfDay").get("day")) + randi_range(GAP.x, GAP.y); Mods.save_changed()
	host.reactions._say(pony, LINES.pick_random())
	print("[fishing] invite: ", id, " asks Anon to go fishing")
	return true

func _send() -> bool:
	return bool(_runner().call("inject_now", now.who, {"action": "fish", "handler": "fish_at_dock", "target": "station:fishing_dock", "minutes": STAY, "hours": 4.0,
		"phrase": "go fishing at the pier with Anon", "reason": "fish"}))

## Until she is done: send her off once her line is said, greet you, stay on while you are there.
func follow(delta: float) -> void:
	now.seconds += delta
	if _runner() == null or _companions() == null: end("the pier or the day plans went away"); return
	if not now.sent:
		if now.seconds < 4.0: return
		now.sent = _send()
		if not now.sent and now.seconds > 40.0: end("she could not get away")
		return
	var fishing := bool(_companions().call("has_day_lease", now.who)); var cam: Camera3D = host.tanks.inventory().get("camera")
	var here: bool = is_instance_valid(cam) and host.at_pier(cam.global_position, 12.0)
	if fishing: now.fished = true
	if here and fishing and not now.met:
		now.met = true; now.seconds = 5.0
		var pony := _actor(now.who)
		if pony != null: host.reactions._say(pony, HELLO.pick_random())
	# Her step ran out or was cut short. While you are with her she carries on, once.
	if now.fished and not fishing:
		if now.met and here and not now.get("again", false) and _send(): now["again"] = true; now.fished = false; now.seconds = 5.0
		else: end("she is done fishing")
	elif not now.fished and now.seconds > 330.0: end("she never got to the pier")

func end(why: String) -> void:
	# Your coming has already ticked it off; otherwise it is withdrawn, never failed.
	if not now.met and _asks() != null: _asks().call("cancel", now.ask, "She went on with her day")
	print("[fishing] invite: ", now.who, ": ", why, " (Anon came: ", now.met, ")"); now = {}
