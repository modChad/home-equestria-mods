extends Node
## Fishing: makes the river pier's fishing readable and adds species, junk, rare fish, a live-well
## bucket, the Angler's Log, and ponies who notice what you catch.
## Each pier rod (world/minigames/fishing/fishing_rod.gd) gets the mod's line (line.gd: aimed
## casts, nibbles, a longer bite, species by habitat) and a feedback node (feedback.gd: float,
## splashes, ripples, rod bend, desktop prompts, VR haptics). The game's rod, hands and
## companions keep driving it. Switched off, every rod gets its own line and float back.
const LINE := preload("res://mods/fishing/line.gd")
const FEEDBACK := preload("res://mods/fishing/feedback.gd")
const HUD := preload("res://mods/fishing/hud.gd")
const CATCH_TABLE := preload("res://mods/fishing/catch_table.gd")
const BUCKET := preload("res://mods/fishing/bucket.gd")
const STATIONS := preload("res://world/mechanics/stations/stations.gd")
const LOG := preload("res://mods/fishing/angler_log.gd")
const REACT := preload("res://mods/fishing/reactions.gd")
const GIFTS := preload("res://world/mechanics/gifts/gifts.gd")
const MAGIC_HOLD := preload("res://mods/fishing/magic_hold.gd")
const TYPING_GUARD := preload("res://mods/fishing/typing_guard.gd")
const PIER_FOOTING := preload("res://mods/fishing/pier_footing.gd")
const WATER_RELEASE := preload("res://mods/fishing/water_release.gd")
const TANKS := preload("res://mods/fishing/tanks.gd")
const ICE := preload("res://mods/fishing/ice.gd")
const OWN_ROD := preload("res://mods/fishing/own_rod.gd")
const ROD_PLAY := preload("res://mods/fishing/rod_play.gd")
const STAND := preload("res://mods/fishing/stand.gd")
const PROPS := preload("res://mods/fishing/props.gd")
const DERBY := preload("res://mods/fishing/derby.gd")
const BOARD := preload("res://mods/fishing/board.gd")
const REQUESTS := preload("res://mods/fishing/requests.gd")
const FISH_BUYER := preload("res://mods/fishing/fish_buyer.gd")
const HOME_TANKS := preload("res://mods/fishing/home_tanks.gd")
const INVITES := preload("res://mods/fishing/invites.gd")
const PONDS := preload("res://mods/fishing/ponds.gd")
const COMPANIONS := preload("res://mods/fishing/companions.gd")
const GAME_COMPANIONS := "res://world/minigames/fishing/fishing_companions.gd"
## Ponies who like fish (so the favour system has them ask for it): Big Mac and Spike, and
## Flustershy for her animals (her dislike of fish is lifted while the mod is on).
const FISH_FANS := ["big_mcintosh", "spike", "flustershy"]
var angler_log: Node3D
var reactions: RefCounted
var _taste_undo: Dictionary = {}
var bucket: Node3D
var _local_state: Dictionary = {}   # stands in for the world save where there's no game (labs)
var _catch_serial := 0
var hud: CanvasLayer
var _rods: Dictionary = {}   # rod -> {old_line, line, feedback}
var _watch: Node             # at the end of the root, so its _input runs before the game's
var _busy: Dictionary = {}   # rod -> true while a keep/release animation plays
var _vr_trigger: Dictionary = {}
var _landed := {}
var _dock_pending := false
var pier_companions: Node
var tanks: Node
var ice: Node
var own: Node3D          # own_rod.gd
var play: Node           # rod_play.gd
var derby: Node
var board: Node3D
var ponds: Node
var _swapped: Array[Node] = []   # fishing runtimes whose FishingCompanions we replaced

func _init() -> void:
	preload("res://mods/fishing/furniture_hook.gd").repair()

func _ready() -> void:
	hud = HUD.new(); hud.name = "FishingHud"; add_child(hud)
	reactions = REACT.new(); reactions.host = self
	var magic_hold: Node = MAGIC_HOLD.new(); magic_hold.name = "MagicHold"; magic_hold.host = self; add_child(magic_hold)
	var footing: Node = PIER_FOOTING.new(); footing.name = "PierFooting"; footing.host = self; add_child(footing)
	var typing_guard: Node = TYPING_GUARD.new(); typing_guard.name = "TypingGuard"; typing_guard.host = self; add_child(typing_guard)
	var water: Node = WATER_RELEASE.new(); water.name = "WaterRelease"; water.host = self; add_child(water)
	tanks = TANKS.new(); tanks.name = "FishTanks"; tanks.host = self; add_child(tanks)
	ice = ICE.new(); ice.name = "IceHoles"; ice.host = self; add_child(ice); ice.add_to_group("interaction_hint_sources")
	own = OWN_ROD.new(); own.name = "OwnRod"; own.mod = self; add_child(own)
	play = ROD_PLAY.new(); play.name = "RodPlay"; play.host = self; add_child(play)
	derby = DERBY.new(); derby.name = "Derby"; derby.host = self; add_child(derby)
	var requests: Node = REQUESTS.new(); requests.name = "Requests"; requests.host = self; add_child(requests)
	var invites: Node = INVITES.new(); invites.name = "Invites"; invites.host = self; add_child(invites)
	add_child(FISH_BUYER.new())
	var home_tanks: Node = HOME_TANKS.new(); home_tanks.name = "HomeTanks"; home_tanks.host = self; add_child(home_tanks)
	ponds = PONDS.new(); ponds.name = "Ponds"; ponds.host = self; add_child(ponds)
	_stand("food:fishing-rod", "rod_shop", [Vector2(5.4, 6.9), Vector2(5.6, 8.0), Vector2(-3.6, 7.0), Vector2(-4.6, 8.2), Vector2(2.4, 9.4), Vector2(-2.0, 9.4)],
		Vector3(.7, 1.6, .7), Vector3(.30, .80, .04), Vector3(0, 0, -.13), Vector3(.0, .055, .16), Transform3D(Basis.IDENTITY, Vector3(0, .32, -.012)), PROPS.rod_stand)
	_stand("food:garden-pond", "pond_shop", [Vector2(6.4, 7.4), Vector2(6.8, 8.8), Vector2(-5.4, 7.0), Vector2(-5.8, 8.6), Vector2(4.0, 10.0), Vector2(-4.0, 10.0)],
		Vector3(1.0, .8, .9), Vector3(.50, .14, .30), Vector3.ZERO, Vector3(0, .002, .34), Transform3D.IDENTITY, Callable())
	_patch_tastes()
	Mods.on_node("res://world/minigames/fishing/fishing_rod.gd", _adopt)
	_watch = Node.new(); _watch.name = "FishingInput"
	var script := GDScript.new()
	script.source_code = "extends Node\nvar mod: Node\nfunc _input(e: InputEvent) -> void:\n\tif is_instance_valid(mod): mod.on_input(e)\nfunc _physics_process(_d: float) -> void:\n\tif is_instance_valid(mod): mod.on_physics()\n"
	script.reload(); _watch.set_script(script); _watch.set("mod", self)
	get_tree().root.child_order_changed.connect(_wake_input)
	get_tree().root.add_child.call_deferred(_watch)

func _stand(id: String, key: String, spots: Array, clear: Vector3, solid: Vector3, solid_at: Vector3, card: Vector3, item_at: Transform3D, dress: Callable) -> void:
	var s: Node = STAND.new(); s.name = "Stand_" + key; s.host = self; s.id = id; s.key = key; s.spots = spots
	s.clear = clear; s.solid = solid; s.solid_at = solid_at; s.card = card; s.item_at = item_at; s.dress = dress; add_child(s)

func own_in_hand() -> bool: return is_instance_valid(own) and own.in_hand()
func is_own(rod: Node) -> bool: return is_instance_valid(rod) and rod.get_parent() != null and rod.get_parent().has_meta("own_rod_mount")

## The fishing pier, while it is loaded.
func pier() -> Node3D:
	for rod: Node in _rods: if is_instance_valid(rod) and not is_own(rod): return rod.get_parent() as Node3D
	return get_tree().get_first_node_in_group("fishing_docks") as Node3D
func at_pier(at: Vector3, within: float) -> bool:
	var dock := pier()
	return is_instance_valid(dock) and dock.is_inside_tree() and dock.global_position.distance_to(at) <= within
func any_rod() -> Node: return own.hands.rod if own_in_hand() else (_rods.keys()[0] if not _rods.is_empty() else null)
## The hands the player fishes with now: your own rod's, or the pier's (which may be empty).
func play_hands() -> Node:
	if own_in_hand(): return own.hands
	for rod: Node in _rods: if is_instance_valid(rod) and not is_own(rod): return _hands_for(rod)
	return null

func _patch_tastes() -> void:
	var table: Dictionary = GIFTS.tastes()
	for pony: String in FISH_FANS:
		if not table.has(pony): table[pony] = {"love": [], "like": [], "dislike": [], "signature": []}
		var row: Dictionary = table[pony]
		_taste_undo[pony] = {"like": (row.like as Array).duplicate(), "dislike": (row.dislike as Array).duplicate()}
		if not "fish" in row.like: row.like.append("fish")
		row.dislike.erase("fish")

func _unpatch_tastes() -> void:
	var table: Dictionary = GIFTS.tastes()
	for pony: String in _taste_undo:
		if not table.has(pony): continue
		table[pony].like.assign(_taste_undo[pony].like); table[pony].dislike.assign(_taste_undo[pony].dislike)

## The pier's rods: children of RiverDock with a line and a cast().
func _is_pier_rod(node: Node) -> bool:
	return node is Node3D and node.get_parent() != null and (String(node.get_parent().name) == "RiverDock" or node.get_parent().has_meta("own_rod_mount")) \
		and node.has_method("cast") and node.get("line") != null

func _adopt(rod: Node) -> void:
	if not _is_pier_rod(rod): return
	if _rods.has(rod) or not rod.is_node_ready():
		if not rod.is_node_ready(): rod.ready.connect(_adopt.bind(rod), CONNECT_ONE_SHOT)
		return
	var old: RefCounted = rod.line
	var line: RefCounted = LINE.new()
	line.rod = rod; line.ice = ice; line.gone = _legends_gone; line.rng.randomize(); line.reset(rod.tip())
	line.caught.connect(_caught.bind(rod))
	line.dropped.connect(_dropped.bind(rod))
	rod.line = line
	var fb: Node3D = FEEDBACK.new(); fb.name = "FishingFeedback"
	rod.add_child(fb)
	fb.setup(rod, line, hud, _hands_for(rod))
	_rods[rod] = {"old_line": old, "line": line, "feedback": fb}
	line.changed.connect(_line_changed.bind(rod))
	rod.tree_exiting.connect(_forget_rod.bind(rod), CONNECT_ONE_SHOT)
	if not is_own(rod): _dock_pending = true
	_wake_input()


func _forget_rod(rod: Node) -> void:
	_landed.erase(rod)
	_rods.erase(rod)
	if _rods.keys().all(is_own): pier_companions = null


func _wake_input() -> void:
	if is_instance_valid(_watch): _watch.set_physics_process(true)


func _line_changed(state: String, rod: Node) -> void:
	if state == "hooked" and str(rod.holder) == "player" and is_instance_valid(_inventory(rod)): play.used(_inventory(rod))
	if state == "landed":
		_landed[rod] = true
		_wake_input()
	else:
		_landed.erase(rod)


func _hands_for(rod: Node) -> Node:
	var runtime: Node = rod.get_parent().get_parent()
	return runtime.get("hands") if runtime != null and runtime.get("hands") != null else null

## A pony companion's catch goes the game's way (its river fish beside the bucket). The player's
## hangs on the line with a card: keep it (into the bucket) or release it.
func _caught(at: Vector3, rod: Node) -> void:
	if not is_instance_valid(rod): return
	var line: RefCounted = rod.line
	if str(rod.holder) != "player":
		# A pony's catch is counted (the dock's "caught" fact and, when Anon fishes with her, the
		# shared activity) but no fish goes into the pail and nothing is spawned: the pail is for
		# Anon's own fish (devanon's fishing_patch 1.0.0; player report 2026-11-22: ponies' catches
		# filled the pail and spilled onto the pier as the player's items). Junk goes back.
		if line.fish.is_empty(): return
		var theirs: Dictionary = line.fish.duplicate()
		reactions.pony_caught(rod, theirs)
		if theirs.get("junk", false): return
		_pony_record(rod, theirs)
		_bookkeeping(rod, theirs)
		return
	if line.fish.is_empty():
		if rod.has_method("_landed"): rod.call("_landed", at)
		return
	var fish: Dictionary = line.fish.duplicate()
	line.land(fish)
	var fb: Node = _rods[rod].feedback
	if fish.get("junk", false):
		# Junk: a joke line; the keepers can be kept (they land on the pier), the rest go back.
		var keys := "[LMB] Keep   ·   [RMB] Toss back" if fish.get("keep", false) else "[LMB] / [RMB] Toss back"
		if fish.id == "bottle": fish["line"] = _read_bottle()
		if _desktop(rod): hud.card(fish.name, 0.0, str(fish.get("line", "")), keys, " ")
		else: fb.show_card3d("%s\n%s\n%s" % [fish.name, fish.get("line", ""), "Trigger: keep  ·  other trigger: toss" if fish.get("keep", false) else "Either trigger: toss back"])
		reactions.player_caught(rod, fish, "")
		return
	_bookkeeping(rod, fish)
	var note := _best_note(fish)
	if derby.running() and at_pier(rod.global_position, 60.0) and derby.caught("player", fish):
		note = "Your best of the derby!" + ("  " + note if note != "" else "")
	if fish.get("legend", false):
		note = "A legend of the %s!  %s" % [CATCH_TABLE.legends()[fish.id].where, note]
		if not state().get("legend_seen") is Dictionary: state()["legend_seen"] = {}
		state().legend_seen[fish.id] = _season_key()
	elif fish.get("rare", false): note = "Rare!  " + note if note != "" else "Rare!"
	if note != "": preload("res://mods/fishing/sounds.gd").play_ui(self, "jingle_best" if note.contains("best") or fish.get("rare", false) else "jingle", -6.0)
	if _desktop(rod): hud.card(fish.name, fish.length, note)
	else: fb.show_card3d("%s  %d cm%s\nTrigger: keep  ·  other trigger: release" % [fish.name, roundi(fish.length * 100.0), ("\n" + note) if note != "" else ""])
	reactions.player_caught(rod, fish, note)

## Legends that bit this season stay away until the next.
func _legends_gone() -> Array:
	var seen: Variant = state().get("legend_seen"); var now := _season_key()
	return (seen as Dictionary).keys().filter(func(id: String) -> bool: return seen[id] == now) if seen is Dictionary else []
func _season_key() -> String:
	var cal: Node = get_tree().get_first_node_in_group("town_calendar"); var clock: Node = get_node("/root/TimeOfDay")
	if cal == null or not cal.has_method("day_into_season"): return "day:%d" % (int(clock.get("day")) / 20)
	return "from:%d" % (int(clock.get("day")) - int(cal.call("day_into_season")))

## The next note, and which ones you have read (the log's last page).
func _read_bottle() -> String:
	var all: Array = CATCH_TABLE.bottles(); var st: Dictionary = state()
	if not st.get("bottles") is Array: st["bottles"] = []
	var unread := range(all.size()).filter(func(i: int) -> bool: return not i in st.bottles and not float(i) in st.bottles)
	var i: int = unread.pick_random() if not unread.is_empty() else randi() % all.size()
	if not unread.is_empty(): st.bottles.append(i)
	return "\"%s\"" % all[i].text

func _pony_record(rod: Node, fish: Dictionary) -> void:
	var pony: Node = reactions._actor_for(rod)
	if pony == null: return
	var st: Dictionary = state(); var identity: Variant = pony.get("identity")
	if derby.running() and identity is Resource: derby.caught(str(identity.get("id")), fish)
	if not st.get("pony_best") is Dictionary: st["pony_best"] = {}
	if fish.length > float((st.pony_best.get(fish.id, {}) as Dictionary).get("length", 0.0)):
		st.pony_best[fish.id] = {"length": snappedf(fish.length, .001), "pony": reactions._name_of(pony)}; Mods.save_changed()

func _best_note(fish: Dictionary) -> String:
	var bests: Dictionary = _bests()
	var best: float = float(bests.get(fish.id, 0.0))
	if best <= 0.0: return "First %s!" % str(fish.name).to_lower()
	if fish.length > best: return "New personal best!"
	return ""

## This mod's part of the world save (Mods.state), or a stand-in with no game loaded.
func state() -> Dictionary:
	if is_instance_valid(Mods.get("game")) and Mods.has_method("state"): return Mods.state("fishing")
	return _local_state

func _bests() -> Dictionary:
	var st: Dictionary = state()
	if not st.get("best") is Dictionary: st["best"] = {}
	return st.best

func _record(fish: Dictionary, kept: bool, rod: Node = null) -> void:
	var st: Dictionary = state()
	if fish.get("junk", false):
		if not st.get("junk") is Dictionary: st["junk"] = {}
		st.junk[fish.id] = int(st.junk.get(fish.id, 0)) + 1
		if Mods.has_method("save_changed"): Mods.save_changed()
		return
	if not st.get("first") is Dictionary: st["first"] = {}
	if not st.first.has(fish.id):
		var tod: Node = get_tree().root.get_node_or_null("TimeOfDay")
		st.first[fish.id] = {"day": int(tod.get("day")) if tod != null else 0, "hour": snappedf(float(tod.get("hours")) if tod != null else 12.0, .01),
			"water": str(rod.line.water_kind) if is_instance_valid(rod) else "water", "length": snappedf(fish.length, .001)}
	var bests := _bests()
	if fish.length > float(bests.get(fish.id, 0.0)): bests[fish.id] = snappedf(fish.length, .001)
	if not st.get("count") is Dictionary: st["count"] = {}
	st.count[fish.id] = int(st.count.get(fish.id, 0)) + 1
	if not kept: st["released"] = int(st.get("released", 0)) + 1
	if Mods.has_method("save_changed"): Mods.save_changed()

## The rod was reset with a fish still held (put back with E/Q, or let go): keep it.
func _dropped(fish: Dictionary, rod: Node) -> void:
	if _busy.has(rod): return  # keep/release already under way; its own callback finishes it
	hud.clear_card()
	_record(fish, true, rod)
	if fish.get("junk", false):
		if fish.get("keep", false): _drop_junk(rod, fish)
		return
	_put_in_bucket(rod, fish)

## The game's own records of a catch (fishing_runtime.gd _landed): the station's "caught" fact,
## and a shared memory when the player and ponies fish together.
func _bookkeeping(rod: Node, fish: Dictionary) -> void:
	var runtime: Node = rod.get_parent().get_parent()
	var companions: Node = runtime.get("companions") if runtime != null else null
	var beside := is_own(rod) and at_pier(rod.global_position, 16.0)   # your own rod, but on the pier with them
	if beside: companions = pier_companions
	var catcher := "player"
	if str(rod.holder) != "player":
		catcher = ""
		if is_instance_valid(companions) and companions.has_method("actor_for_rod"):
			var pony: Node = companions.actor_for_rod(rod)
			for lease: Dictionary in companions.get("leases"):
				if lease.get("actor") == pony: catcher = str(lease.get("id", ""))
	if is_own(rod) and not at_pier(rod.global_position, 20.0): return   # the dock's own record
	STATIONS.note(rod, "fishing_dock", catcher, ["food:fish-" + str(fish.id)], "caught")
	var host: Node = runtime.get("host") if runtime != null else null
	if is_instance_valid(host) and is_instance_valid(host.get("relationship_runtime")) and is_instance_valid(companions) \
			and (beside or companions.player_with_rod() if companions.has_method("player_with_rod") else companions._player_fishing()):
		var participants: Array = []
		for lease: Dictionary in companions.get("leases"): participants.append(str(lease.id))
		_catch_serial += 1
		if not participants.is_empty():
			host.relationship_runtime.shared_activity("fishing", rod.global_position if beside else rod.get_parent().global_position, "modfish_%d_%d" % [get_instance_id(), _catch_serial], participants)

func _ensure_bucket(rod: Node) -> void:
	if is_instance_valid(bucket): return
	var dock: Node3D = rod.get_parent()
	if dock.get("bucket") == null: return
	bucket = BUCKET.new(); bucket.name = "FishingLiveWell"; dock.add_child(bucket)
	bucket.setup(dock, _inventory(rod), state)
	_add_landmarks(dock)
	if not is_instance_valid(board):
		board = BOARD.new(); board.name = "RecordBoard"; board.host = self; add_child(board); board.setup(dock)
	if not is_instance_valid(angler_log):
		angler_log = LOG.new(); angler_log.name = "AnglersLog"; dock.add_child(angler_log)
		angler_log.setup(dock, _inventory(rod), state)

## Named points ponies can see and walk to (pony_awareness.gd and place_directory.gd read the
## "ai_observable" group). The game names only the deck's centre, out over the water, where a
## pony on the bank often can't see it; these sit a little above the pier, rack and pail.
const LANDMARKS := [["fishing_pier", "Fishing pier", Vector3(0, 1.2, 1.0)], ["fishing_rod_rack", "Rack of fishing rods", Vector3(-.62, 1.1, 1.57)],
	["fishing_catch_pail", "Catch pail", Vector3(1.27, .8, -.15)]]
var _landmarks: Array[Node3D] = []
func _add_landmarks(dock: Node3D) -> void:
	if not _landmarks.is_empty(): return
	for row in LANDMARKS:
		var m := Marker3D.new(); m.name = "AI_" + str(row[0]); m.position = row[2]
		# Plain ids: pony_action_schema.gd _id() rejects ':' so "landmark:..." can't be a [look_at] target.
		m.set_meta("ai_id", str(row[0])); m.set_meta("ai_label", str(row[1]))
		dock.add_child(m); m.add_to_group("ai_observable"); _landmarks.append(m)

## Away from the pier (or for a legend) what you keep goes into your briefcase; with no room
## there it goes back in the water.
func _to_case(rod: Node, id: String, what: String) -> void:
	var inv := _inventory(rod)
	if is_instance_valid(inv) and int(inv.inventory.grant(id)) >= 0: return
	if is_instance_valid(inv): preload("res://world/mechanics/ledger.gd").say(inv, "No room in the briefcase: the %s went back in the water." % what)

func _by_the_pail(rod: Node) -> bool: return is_instance_valid(bucket) and (not is_own(rod) or bucket.global_position.distance_to(rod.global_position) < 10.0)

func _put_in_bucket(rod: Node, fish: Dictionary) -> void:
	if fish.get("legend", false) or (is_own(rod) and (not _by_the_pail(rod) or bucket.full())): _to_case(rod, "food:fish-" + str(fish.id), str(fish.name).to_lower()); return
	_ensure_bucket(rod)
	if is_instance_valid(bucket) and not bucket.full():
		bucket.add(fish.id, fish.length); return
	# A full live well: the fish lands beside it as a loose item instead.
	var dock: Node = rod.get_parent()
	var into: Vector3 = dock.landing_point() if dock.has_method("landing_point") else rod.global_position
	var inv: Node = _inventory(rod)
	var id := "food:fish-" + str(fish.id)
	var body: Node = inv.spawn_owned_drop(id, Transform3D(Basis(Vector3.UP, randf() * TAU), into)) if is_instance_valid(inv) and inv.has_method("spawn_owned_drop") else null
	if body == null and is_instance_valid(inv): print("[fishing] couldn't place ", id, " in the bucket (too many loose items?)")
	if is_instance_valid(body): preload("res://world/audio/interaction_sounds.gd").play_at(body, "prop_fish_land")

## Kept junk lands on the pier beside the bucket as an item.
func _drop_junk(rod: Node, fish: Dictionary) -> void:
	if is_own(rod): _to_case(rod, "food:junk-" + str(fish.id), str(fish.name).to_lower()); return
	var dock: Node = rod.get_parent()
	var at: Vector3 = (dock.landing_point() if dock.has_method("landing_point") else rod.global_position) + dock.global_basis * Vector3(-.45, -.2, .1)
	var inv: Node = _inventory(rod)
	var id := "food:junk-" + str(fish.id)
	var body: Node = inv.spawn_owned_drop(id, Transform3D(Basis(Vector3.UP, randf() * TAU), at)) if is_instance_valid(inv) and inv.has_method("spawn_owned_drop") else null
	if body == null and is_instance_valid(inv): print("[fishing] couldn't place ", id, " on the pier")
	if is_instance_valid(body): preload("res://world/audio/interaction_sounds.gd").play_at(body, "impact")

func keep(rod: Node) -> void:
	if _busy.has(rod) or str(rod.line.state) != "landed": return
	var fish: Dictionary = rod.line.fish.duplicate()
	if fish.get("junk", false) and not fish.get("keep", false): release(rod); return
	if fish.get("junk", false):
		var dock_j: Node = rod.get_parent()
		var spot: Vector3 = (dock_j.landing_point() if dock_j.has_method("landing_point") else rod.global_position) + (dock_j.global_basis * Vector3(-.45, -.2, .1) if not is_own(rod) else Vector3.ZERO)
		_busy[rod] = true; hud.clear_card()
		_record(fish, true, rod)
		rod.line.fish = {}
		_rods[rod].feedback.fly_fish(spot, .55, false, func() -> void:
			_busy.erase(rod); _drop_junk(rod, fish)
			if str(rod.line.state) == "landed": rod.line.reset(rod.tip()))
		return
	var dock: Node = rod.get_parent()
	var into: Vector3 = dock.landing_point() if dock.has_method("landing_point") else rod.global_position
	if _by_the_pail(rod) and not fish.get("legend", false): into = bucket.global_position + Vector3.UP * bucket.water_h
	_busy[rod] = true; hud.clear_card()
	_record(fish, true, rod)
	rod.line.fish = {}  # handed over: a reset now won't count as dropping it
	_rods[rod].feedback.fly_fish(into, .55, false, func() -> void:
		_busy.erase(rod)
		_put_in_bucket(rod, fish)
		if str(rod.line.state) == "landed": rod.line.reset(rod.tip()))

func release(rod: Node) -> void:
	if _busy.has(rod) or str(rod.line.state) != "landed": return
	var fish: Dictionary = rod.line.fish.duplicate()
	var dock: Node = rod.get_parent()
	var out: Vector3 = rod.tip() + (dock.water_direction() if dock.has_method("water_direction") else -rod.global_basis.z) * 2.5
	out.y = rod.line.water_y
	if rod.line.in_hole(): out = rod.line.hole   # back down the hole, not onto the ice
	_busy[rod] = true; hud.clear_card()
	_record(fish, false, rod)
	rod.line.fish = {}
	_rods[rod].feedback.fly_fish(out, .7, true, func() -> void:
		_busy.erase(rod)
		if str(rod.line.state) == "landed": rod.line.reset(rod.tip()))

## Desktop: left click keeps, right click releases, while a catch hangs on the player's rod.
## Taking the rod back to the rack (E/Q) keeps it.
func on_input(event: InputEvent) -> void:
	if is_instance_valid(tanks) and tanks.on_input(event): get_viewport().set_input_as_handled(); return
	# Looking down at the ice, E cuts a hole; with a rod in hand the game would put the rod back.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _landed_rod() == null and is_instance_valid(ice) and ice.desktop_use():
		get_viewport().set_input_as_handled(); return
	if is_instance_valid(angler_log) and _landed_rod() == null:
		if angler_log.on_input(event): get_viewport().set_input_as_handled(); return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
				and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and angler_log.desktop_take():
			get_viewport().set_input_as_handled(); return
	if is_instance_valid(bucket) and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
			and not bucket._look_hit().is_empty():
		print("[fishing] E at the bucket: fish=%d landed=%s mouse=%s" % [bucket.fish().size(), _landed_rod() != null, Input.mouse_mode])
	if is_instance_valid(bucket) and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _landed_rod() == null and bucket.desktop_use():
		get_viewport().set_input_as_handled(); return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _landed_rod() == null and is_instance_valid(tanks) and tanks.desktop_use():
		get_viewport().set_input_as_handled(); return
	if ponds.on_input(event) or (ponds.pond != null and is_instance_valid(ponds.pond) and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _landed_rod() == null and ponds.pond.desktop_use()):
		get_viewport().set_input_as_handled(); return
	var rod := _landed_rod()
	if rod == null and play.on_input(event): get_viewport().set_input_as_handled(); return
	if rod == null or not _desktop(rod): return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT: keep(rod); get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT: release(rod); get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_Q]:
		keep(rod)
		if is_own(rod): get_viewport().set_input_as_handled()   # else the game throws the rod itself

## FishingRuntime prepares the pier before it creates hands and companions.
## Only repeat setup until these are ready. The three rods share one dock.
func _finish_dock() -> void:
	_dock_pending = false
	for rod: Node in _rods:
		if not is_instance_valid(rod) or is_own(rod): continue
		var runtime := rod.get_parent().get_parent()
		_swap_companions(runtime)
		if not is_instance_valid(pier_companions): pier_companions = runtime.get("companions") as Node
		if not _swapped.has(runtime): _dock_pending = true
		if is_instance_valid(bucket) and is_instance_valid(bucket.inventory): continue
		var inventory := _inventory(rod)
		if not is_instance_valid(inventory):
			_dock_pending = true
			continue
		_ensure_bucket(rod)
		if not is_instance_valid(bucket):
			_dock_pending = true
			continue
		bucket.inventory = inventory
		if is_instance_valid(angler_log): angler_log.inventory = inventory


## Keep _input live. Poll controller triggers only while deciding on a catch.
func on_physics() -> void:
	if is_instance_valid(_watch) and _watch.get_index() != get_tree().root.get_child_count() - 1:
		get_tree().root.move_child(_watch, -1)
	if _dock_pending: _finish_dock()
	if _landed.is_empty():
		if not _dock_pending: _watch.set_physics_process(false)
		return
	# keep() can synchronously reset the line and remove a landed rod.
	for r: Node in _landed.keys():
		if is_instance_valid(r) and str(r.holder) != "player" and not _busy.has(r): keep(r)
	var rod := _landed_rod()
	if rod == null or _desktop(rod): return
	var hands := _hands_for(rod); var inv := _inventory(rod)
	if not is_instance_valid(hands) or not is_instance_valid(inv): return
	var side := str(hands.get("side")); var other := "left" if side == "right" else "right"
	for s: String in [side, other]:
		var down := float(inv.hand_sample(s).get("trigger", 0.0)) > .6
		if down and not _vr_trigger.get(s, true):
			if s == side: keep(rod)
			else: release(rod)
		_vr_trigger[s] = down

func _landed_rod() -> Node:
	for rod: Node in _landed:
		if is_instance_valid(rod) and str(rod.line.state) == "landed" and not _busy.has(rod): return rod
	return null

func _desktop(rod: Node) -> bool:
	var hands := _hands_for(rod)
	return not is_instance_valid(hands) or str(hands.get("side")) in ["desktop", ""]

## Any pier rod's inventory (water_release.gd).
func _any_inventory() -> Node:
	if is_instance_valid(bucket) and is_instance_valid(bucket.inventory): return bucket.inventory
	for r: Node in _rods:
		if is_instance_valid(r) and is_instance_valid(_inventory(r)): return _inventory(r)
	return null

func _inventory(rod: Node) -> Node:
	var hands := _hands_for(rod)
	return hands.get("inventory") if is_instance_valid(hands) else null

## Swaps the game's FishingCompanions for companions.gd once the runtime has set it up, so ponies
## fish without waiting for the player's rod. Undone in _exit_tree.
func _swap_companions(runtime: Node) -> void:
	if runtime == null or _swapped.has(runtime): return
	_replace_companions(runtime, COMPANIONS)

func _replace_companions(runtime: Node, script: Script) -> void:
	var old: Node = runtime.get("companions") as Node
	if not is_instance_valid(old) or old.get("hands") == null: return
	if old.get_script() == script: return
	old.call("release_all", "fishing mod swapping companions")
	var c: Node = script.new(); c.set("autonomous", old.get("autonomous"))
	runtime.remove_child(old); old.queue_free()
	c.name = "FishingCompanions"; runtime.add_child(c)
	c.call("setup", old.get("game"), old.get("dock"), old.get("hands"))
	runtime.set("companions", c)
	if script == COMPANIONS:
		pier_companions = c
		_swapped.append(runtime)
	print("[fishing] companions: ", "ponies fish on their own" if script == COMPANIONS else "game's companions restored")

func _exit_tree() -> void:
	for runtime: Node in _swapped:
		if is_instance_valid(runtime): _replace_companions(runtime, load(GAME_COMPANIONS))
	_swapped.clear()
	_unpatch_tastes()
	if is_instance_valid(angler_log): angler_log.queue_free()
	if is_instance_valid(own): own._put_away()
	for m in _landmarks: if is_instance_valid(m): m.queue_free()
	if is_instance_valid(_watch): _watch.queue_free()
	if is_instance_valid(bucket): bucket.queue_free()
	for rod: Node in _rods.keys():
		if not is_instance_valid(rod): continue
		var entry: Dictionary = _rods[rod]
		if is_instance_valid(entry.feedback): entry.feedback.restore(); entry.feedback.queue_free()
		var old: RefCounted = entry.old_line
		old.reset(rod.tip()); rod.line = old
	_rods.clear()
