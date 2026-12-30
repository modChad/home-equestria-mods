extends Node
## Fishing: Flustershy asks for fish for her animals, about every third day (the game's own favours,
## world/mechanics/asks/asks.gd, so they are in the notebook and pay on hand-over). She only
## asks for what can be caught in the season, and only once she knows you.
const TABLE := preload("res://mods/fishing/catch_table.gd")
const WHO := "flustershy"
const WANTS := [["trout", 1, "the otters are so hungry"], ["perch", 2, "my otters had pups"], ["carp", 1, "the bear woke up grumpy"],
	["catfish", 1, "the bear has been so good"], ["sunfish", 2, "a little heron with a sore wing"], ["mackerel", 1, "a lost seagull is staying with me"]]
const EVERY := 3
var host: Node
var asks_override: Node
var _in := 5.0

func _physics_process(delta: float) -> void:
	_in -= delta
	if _in > 0.0: return
	_in = 10.0
	tick()

func tick() -> void:
	var clock: Node = get_node("/root/TimeOfDay"); var day := int(clock.get("day")); var hour := float(clock.get("hours"))
	if hour < 8.0 or hour > 18.0 or day < int(host.state().get("next_request", 0)): return
	var asks: Node = asks_override if is_instance_valid(asks_override) else get_tree().get_first_node_in_group("mechanics_asks")
	if asks == null or str(asks.call("can_ask", WHO)) != "": return
	var season := ""; var node: Node = get_tree().get_first_node_in_group("season_state")
	if node != null: season = str(node.call("season"))
	var open := WANTS.filter(func(w: Array) -> bool: return float((TABLE.row(w[0]).get("season", {}) as Dictionary).get(season, 1.0)) >= .5)
	var w: Array = open[randi() % open.size()]
	var item := "food:fish-" + str(w[0])
	var pay := maxi(5, roundi(float(preload("res://world/inventory/item_catalog.gd").value(item)) * int(w[1]) * 1.5))
	var made: Dictionary = asks.call("create", WHO, "item:%s:%d" % [item, w[1]], "bits:%d" % pay, w[2], "day_plan", 48.0)
	if made.get("ok", false): host.state()["next_request"] = day + EVERY; Mods.save_changed(); print("[fishing] request: ", WHO, " wants ", w[1], " ", w[0], " for ", pay, " bits")
	else: print("[fishing] request: not made: ", made.get("error", "")); _in = 120.0
