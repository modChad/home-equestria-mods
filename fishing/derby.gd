extends Node
## Fishing: the derby. One day a season, 10:00 to 16:00 at the fishing pier (four rows merged into
## the town calendar, merge/world/mechanics/data/events.json; the winter one is on the ice). The
## longest fish wins. What you and the ponies land at the pier counts as it is caught; hosts who
## are off somewhere you can't see land one now and then too, so there is always somepony to beat.
## First place pays 100 bits and a trophy. The record board (board.gd) shows the standings.
const TABLE := preload("res://mods/fishing/catch_table.gd")
const LEDGER := preload("res://world/mechanics/ledger.gd")
const PREFIX := "fishing_derby_"
const PRIZE := 100
const TROPHY := "food:derby-trophy"
var host: Node
var calendar_override: Node     # labs
var _in := 0.0

func calendar() -> Node:
	return calendar_override if is_instance_valid(calendar_override) else get_tree().get_first_node_in_group("town_calendar")

func st() -> Dictionary:
	var s: Dictionary = host.state()
	if not s.get("derby") is Dictionary: s["derby"] = {"key": "", "over": true, "entries": {}, "hour": -1, "owed": false}
	return s.derby

func running() -> bool: return not bool(st().get("over", true))

func _physics_process(delta: float) -> void:
	_in -= delta
	if _in > 0.0: return
	_in = 1.0
	tick()

func _live() -> String:
	var cal := calendar()
	if cal == null: return ""
	for id: Variant in cal.call("active_events"): if str(id).begins_with(PREFIX): return str(id)
	return ""

func tick() -> void:
	var cal := calendar()
	if cal == null or (is_instance_valid(Mods.get("game")) and host.tanks.inventory() == null): return
	var clock: Node = get_node("/root/TimeOfDay"); var id := _live(); var s := st()
	if id != "":
		var key := "%s:%d" % [id, int(clock.get("day"))]
		if s.key != key:
			if running(): _finish()
			host.state()["derby"] = {"key": key, "over": false, "entries": {}, "hour": int(clock.get("hours")), "owed": bool(s.get("owed", false))}
			_say("The fishing derby is on at the pier until 16:00. The longest fish wins!"); Mods.save_changed()
		elif running(): _elsewhere(cal, id, int(clock.get("hours")))
	elif running(): _finish()
	if bool(st().get("owed", false)): _give_trophy()

## One roll per host for every hour that passes, unless she landed one at the pier herself.
func _elsewhere(cal: Node, id: String, hour: int) -> void:
	var s := st()
	while int(s.hour) < hour:
		s.hour = int(s.hour) + 1
		for pony: Variant in (cal.call("row", id) as Dictionary).get("hosts", []):
			if bool((s.entries.get(pony, {}) as Dictionary).get("seen", false)): continue
			var rng := RandomNumberGenerator.new(); rng.seed = hash("%s:%s:%d" % [s.key, pony, s.hour])
			if rng.randf() > .6: continue
			var fish := TABLE.pick("lake", 2.0, float(s.hour), rng, 0.0, str(cal.call("season_name")))
			if not fish.is_empty() and not fish.get("junk", false): _enter(str(pony), fish, false)

## A fish landed at the pier while the derby runs. True when it is that angler's best so far.
func caught(who: String, fish: Dictionary) -> bool:
	return running() and _live() != "" and who != "" and _enter(who, fish, who != "player")

func _enter(who: String, fish: Dictionary, seen: bool) -> bool:
	var s := st(); var old: Dictionary = s.entries.get(who, {})
	var better := float(fish.length) > float(old.get("length", 0.0))
	var row := {"id": str(fish.id), "length": snappedf(float(fish.length), .001)} if better else old.duplicate()
	if seen or bool(old.get("seen", false)): row["seen"] = true
	s.entries[who] = row; Mods.save_changed()
	return better

## [[who, length, id]] longest first; the player wins a tie.
func standings() -> Array:
	var rows := []
	for who: String in st().entries: rows.append([who, float(st().entries[who].length), str(st().entries[who].id)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] or (a[1] == b[1] and a[0] == "player" and b[0] != "player"))
	return rows

func _finish() -> void:
	var rows := standings(); var s := st(); s.over = true
	s["last"] = rows.slice(0, 5)
	if rows.is_empty(): Mods.save_changed(); return
	var place := -1
	for i in rows.size(): if rows[i][0] == "player": place = i
	var win: Array = rows[0]
	var text := "%s won the fishing derby with a %d cm %s." % ["Anon" if place == 0 else name_of(win[0]), roundi(win[1] * 100.0), TABLE.name_of(win[2]).to_lower()]
	if place == 0:
		var inv: Node = host.tanks.inventory()
		if inv != null: inv.inventory.credit_bits(PRIZE)
		s.owed = true; _give_trophy()
		_say("You won the fishing derby! %d bits and the trophy are yours." % PRIZE)
		preload("res://mods/fishing/sounds.gd").play_ui(host, "jingle_best", -4.0)
	elif place > 0: _say("%s You came %s with %d cm." % [text, ["", "second", "third", "fourth", "fifth"][mini(place, 4)], roundi(rows[place][1] * 100.0)])
	var game: Variant = Mods.get("game")
	if is_instance_valid(game) and is_instance_valid(game.get("world_context")) and game.world_context.has_method("record"):
		var who: Array = rows.map(func(r: Array) -> String: return r[0])
		if not "player" in who: who.append("player")
		game.world_context.call("record", "fishing", text, who, ["player"])
	print("[fishing] derby: ", text); Mods.save_changed()

func _give_trophy() -> void:
	var inv: Node = host.tanks.inventory()
	if inv != null and int(inv.inventory.grant(TROPHY)) >= 0: st().owed = false; Mods.save_changed()

static func name_of(id: String) -> String: return "You" if id == "player" else id.replace("_", " ").capitalize()

func _say(text: String) -> void:
	var inv: Node = host.tanks.inventory()
	if inv != null: LEDGER.say(inv, text)
