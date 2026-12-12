extends RefCounted
## Marry that Mare: shared data and helpers.
const MOD := "marry_that_mare"
const SHOVEL := "food:mtm-shovel"
const GEM_MAP := "food:mtm-gem-map"
const ROCK := "food:mtm-rock"
const GEM_PREFIX := "food:mtm-gem-"
const COMMON_GEMS := ["sapphire", "ruby", "emerald", "amethyst", "topaz"]
const GEMS := ["sapphire", "ruby", "emerald", "amethyst", "topaz", "diamond"]
## Dig zones (world x, z). gem = chance a dig turns up a gem (else a rock); diamond = share of gems.
const ZONES := [
	{"id": "everfree_edge", "name": "Everfree edge", "at": Vector2(90, 320), "radius": 60.0, "gem": 0.75, "diamond": 0.03},
	{"id": "acres_edge", "name": "East meadow", "at": Vector2(490, 20), "radius": 60.0, "gem": 0.75, "diamond": 0.03},
	{"id": "riverbank", "name": "Riverbank", "at": Vector2(380, -191), "radius": 50.0, "gem": 0.75, "diamond": 0.03},
	{"id": "rock_ridge", "name": "Rambling Rock Ridge", "at": Vector2(2617, 13), "radius": 80.0, "gem": 0.95, "diamond": 0.12},
]

static func gem_id(gem: String) -> String: return GEM_PREFIX + gem

static func today() -> int:
	var clock: Node = Engine.get_main_loop().root.get_node_or_null("/root/TimeOfDay") if Engine.get_main_loop() is SceneTree else null
	return int(clock.get("day")) if clock != null and clock.get("day") != null else 0

## What the player reads for a calendar day: "Sunday (Day 43)" (the game's own "Day N" is
## TimeOfDay.day_number(): calendar day - first day + 1; the weekday is pony_schedule.gd's).
## The mod keeps calendar days (TimeOfDay.day) inside; only text shown to anyone uses this.
const WEEKDAY_NAMES := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
static func day_label(calendar_day: int, weekday := true) -> String:
	var clock: Node = Engine.get_main_loop().root.get_node_or_null("/root/TimeOfDay") if Engine.get_main_loop() is SceneTree else null
	var n: int = int(clock.day_number(calendar_day)) if clock != null and clock.has_method("day_number") else calendar_day + 1
	return ("%s (Day %d)" % [WEEKDAY_NAMES[posmod(calendar_day, 7)], n]) if weekday else "Day %d" % n

static var _fallback := {}
## This mod's part of the world save (or a stand-in in labs).
static func state() -> Dictionary:
	var mods: Node = Engine.get_main_loop().root.get_node_or_null("/root/Mods")
	if mods != null and is_instance_valid(mods.get("game")):
		return mods.state(MOD)
	return _fallback

static func save() -> void:
	var mods: Node = Engine.get_main_loop().root.get_node_or_null("/root/Mods")
	if mods != null and mods.has_method("save_changed"): mods.save_changed()

## The player's briefcase controller (world/inventory/briefcase_inventory.gd), or null.
static func briefcase(tree: SceneTree) -> Node:
	for n: Node in tree.get_nodes_in_group("interaction_hint_sources"):
		if n.has_method("spawn_owned_drop") and n.get("inventory") != null: return n
	return null

static func store(tree: SceneTree) -> Object:
	var b := briefcase(tree)
	return b.get("inventory") if b != null else null

## How many of `id` the briefcase holds (in slots).
static func count(tree: SceneTree, id: String) -> int:
	var s: Object = store(tree)
	if s == null: return 0
	var n := 0
	for slot: Variant in s.get("slots"):
		if slot is Dictionary and not slot.is_empty() and str(slot.get("id", "")) == id: n += int(slot.get("count", 0))
	return n

static func grant(tree: SceneTree, id: String, n: int = 1) -> bool:
	var s: Object = store(tree)
	return s != null and int(s.grant(id, n)) >= 0

## Takes one unit of `id` out of the briefcase (not one held in a hand).
static func take_one(tree: SceneTree, id: String) -> bool:
	var s: Object = store(tree)
	if s == null: return false
	var next: Array = (s.get("slots") as Array).duplicate(true)
	for i in next.size():
		var slot: Variant = next[i]
		if slot is Dictionary and not slot.is_empty() and str(slot.get("id", "")) == id and int(slot.get("count", 0)) > 0:
			slot.count = int(slot.count) - 1
			if int(slot.count) <= 0: next[i] = {}
			return bool(s.call("_commit", next, s.get("loans")))
	return false

## Item id held in any hand, by side.
static func held_ids(tree: SceneTree) -> Array:
	var b := briefcase(tree)
	var out: Array = []
	if b == null or not b.get("held") is Dictionary: return out
	for side: String in b.held:
		var item: Variant = b.held[side]
		if is_instance_valid(item): out.append(str((item as Node).get_meta("item_id", "")))
	return out

static func holding(tree: SceneTree, id: String) -> bool:
	return id in held_ids(tree) or id.trim_prefix("food:") in held_ids(tree)

static func player_position(tree: SceneTree) -> Vector3:
	var b := briefcase(tree)
	if b != null:
		var body: Variant = b.get("player_body")
		if body is Node3D and is_instance_valid(body): return (body as Node3D).global_position
		var cam: Variant = b.get("camera")
		if cam is Node3D and is_instance_valid(cam): return (cam as Node3D).global_position
	return Vector3.INF

## A pony node by her relationship id ("rarity", "maud_pie"), or null.
static func pony(tree: SceneTree, id: String) -> Node3D:
	for n: Node in tree.get_nodes_in_group("ai_characters"):
		if n is Node3D and str(n.get_meta("relationship_id", n.name)).to_lower() == id: return n
	return null

## Her bond record with Anon (player_bonds.gd), or {}.
static func bond(p: Node) -> Dictionary:
	if p == null: return {}
	var runtime: Variant = p.get_meta("relationship_runtime") if p.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds == null or not bonds.has_method("record_for"): return {}
	return bonds.record_for(str(p.get_meta("relationship_id", "")))

## Test tool: the Settings page's own guest list, kept in its own file (not the world save, so it
## survives loading a save and restarting): {"on": bool, "ids": Array}.
const TEST_CFG := "user://marry_that_mare_test.cfg"
static var test_tools := false   ## main.gd DEBUG: the test guest list only counts with the tools on
static func guest_pick() -> Dictionary:
	if not test_tools: return {"on": false, "ids": []}
	var cfg := ConfigFile.new(); cfg.load(TEST_CFG)
	return {"on": bool(cfg.get_value("guests", "on", false)), "ids": Array(cfg.get_value("guests", "ids", []))}
static func set_guest_pick(on: bool, ids: Array) -> void:
	var cfg := ConfigFile.new(); cfg.load(TEST_CFG)
	cfg.set_value("guests", "on", on); cfg.set_value("guests", "ids", ids)
	cfg.save(TEST_CFG)

## Test panel switch: skip every relationship check (Rarity's shovel now; proposal, booking later).
static var bypass := false

## Best friends (Rarity's generosity: the necklace is free): the game's friendship level Best Friend
## or higher (relationship_runtime ladder: Best Friend, Blood Brothers, Kindred Soul), or the bypass.
const BEST_FRIEND_LEVEL := 4   ## bond_ladder.gd FRIEND_NAMES index of "Best Friend"
static func best_friends(p: Node) -> bool:
	if bypass: return true
	if p == null: return false
	var runtime: Variant = p.get_meta("relationship_runtime") if p.has_meta("relationship_runtime") else null
	if runtime == null or not runtime.has_method("ladder"): return false
	var levels: Dictionary = runtime.ladder(str(p.get_meta("relationship_id", "")))
	return int((levels.get("friendship", {}) as Dictionary).get("level", 0)) >= BEST_FRIEND_LEVEL

## Good terms: close friends or closer, or friends who trust him.
static func good_terms(p: Node) -> bool:
	if bypass: return true
	var r := bond(p)
	var stage := str(r.get("stage", "acquaintance"))
	return stage in ["close_friend", "dating", "engaged", "married"] or (stage == "friend" and float(r.get("trust", 0.0)) >= 40.0)

## --- adults only ------------------------------------------------------------------------------------
## Nothing in this mod ever happens with a young pony: no proposal, engagement, booking, wedding or
## necklace. A pony is young if her identity says filly, or her id (or the character she's a copy
## of) is one of the game's fillies (filly_roster.json, roster.json) or a show foal.
const YOUNG_IDS := ["apple_bloom", "sweetie_belle", "scootaloo", "diamond_tiara", "silver_spoon", "dinky_doo",
	"ruby_pinch", "archer", "noi", "babs_seed", "twist", "pipsqueak", "cream_puff", "peachy_pie", "liza_doolots",
	"tootsie_flute", "snips", "snails", "featherweight", "button_mash", "rumble", "first_base", "lily_longsocks", "zipporwhill"]
static var _young: Dictionary = {}
static func _young_ids() -> Dictionary:
	if not _young.is_empty(): return _young
	for id: String in YOUNG_IDS: _young[id] = true
	for path: String in ["res://world/characters/background/filly_roster.json", "res://world/characters/background/roster.json"]:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		var rows: Array = []
		if data is Array: rows = data
		elif data is Dictionary:
			for v: Variant in (data as Dictionary).values():
				if v is Array: rows += v
		for r: Variant in rows:
			if r is Dictionary and bool((r as Dictionary).get("filly", false)): _young[str(r.get("id", "")).to_lower()] = true
	return _young

static func young_node(p: Node) -> bool:
	if p == null: return false
	var ident: Variant = p.get("identity")
	if ident is Resource:
		if bool(ident.get("filly")): return true
		if _young_ids().has(str(ident.get("id")).to_lower()) or _young_ids().has(str(ident.get("character_id")).to_lower()): return true
	return _young_ids().has(str(p.get_meta("relationship_id", "")).to_lower())

## True only for a pony this mod may marry: not young by id, and (if she's loaded) not young by her
## identity either.
static func adult_ok(id: String) -> bool:
	id = id.to_lower()
	if id == "" or _young_ids().has(id): return false
	var tree := Engine.get_main_loop() as SceneTree
	return tree == null or not young_node(pony(tree, id))

## --- other mods rewriting this mod's scripts -------------------------------------------------------------
## Other mods use the hooks in api.gd. A mod that takes over one of these scripts (mod.json "extends")
## switches that part of Marry that Mare off; main.gd reads this at start.
const ROOT := "res://mods/marry_that_mare/"
const OWN := ["common", "dig", "talk", "chain", "order", "proposal", "necklace", "booking", "ceremony", "cake",
	"cake_model", "api", "hall_ceilings", "map_overlay", "map_reader", "wedding_lines", "settings_ui"]
const BLOCKED_MODS := ["marryfillypatch"]
static var taken_over: Dictionary = {}   ## our script name -> the mod that took it over

static func find_takeovers() -> void:
	taken_over.clear()
	var mods: Node = Engine.get_main_loop().root.get_node_or_null("/root/Mods") if Engine.get_main_loop() is SceneTree else null
	var rx := RegEx.create_from_string("(?m)^extends\\s+[\"']" + ROOT.replace(".", "\\.") + "([a-z_]+)\\.gd[\"']")
	if mods != null and mods.has_method("list"):
		for m: Variant in mods.list():
			if not m is Dictionary or str(m.get("id", "")) == MOD: continue
			var who := str(m.get("id", ""))
			for path: Variant in m.get("extends", []):
				var found := rx.search(FileAccess.get_file_as_string(str(path)))
				if found != null: taken_over[found.get_string(1)] = who
			if who in BLOCKED_MODS and (mods.has_method("is_active") and bool(mods.is_active(who))):
				for name: String in ["proposal", "talk", "chain", "necklace"]: taken_over[name] = who
	for name: String in OWN:   # our own scripts extend the engine's classes, never another script
		var s := load(ROOT + name + ".gd") as Script
		if s != null and s.get_base_script() != null and not taken_over.has(name): taken_over[name] = "another mod"

static func off(name: String) -> bool: return taken_over.has(name)
