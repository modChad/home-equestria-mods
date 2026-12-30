extends Node
## Milky Way: entry script. Her teats, her settings page (Settings > More > Milky Way), and
## hiding unfplap's anatomy on her when her anatomy is switched off (and unfplap's own teats always
## while hers are shown).

const TEATS := preload("res://mods/milky_way/teats.gd")
const SETTINGS_UI := preload("res://mods/milky_way/settings_ui.gd")
const MILKING := preload("res://mods/milky_way/milking.gd")
const MILK_HANDS := preload("res://mods/milky_way/milk_hands.gd")
const DELIVERY := preload("res://mods/milky_way/delivery.gd")
const VISIT := preload("res://mods/milky_way/visit.gd")
const LEAK := preload("res://mods/milky_way/leak.gd")
const STANCE := preload("res://mods/milky_way/stance.gd")
const BELT := preload("res://mods/milky_way/belt.gd")
const UNIFORM := preload("res://mods/milky_way/uniform.gd")
const HAIR_MOTION := preload("res://mods/milky_way/hair_motion.gd")
const BOOP := preload("res://mods/milky_way/boop.gd")
const STANCE_NEAR := 2.5       # Anon this close (× her size) while she's agreed: she takes the stance
const STANCE_OWNER := "milking:milky_way"
const ID := "milky_way"
const DEFAULTS := {"anatomy": "a", "swing": 1.0, "stiffness": 1.0, "damping": 1.0, "bounce": 1.0,
	"milking": true, "ignore_trust": false, "unfplap_teats": false}
## The tuned spring values the sliders scale (1.0 = 100%).
const BASE := {"swing": 0.8, "stiffness": 78.0, "damping": 4.0, "bounce": 0.35}

var config: Dictionary = DEFAULTS.duplicate()
var _ui: RefCounted
var _ponies: Dictionary = {}   # pony instance id -> pony
var _teats: Dictionary = {}    # pony instance id -> teats node
var milking: Node
var delivery: Node
var visit: Node
var _tick := 0.0


func _ready() -> void:
	add_to_group("milky_way")
	_load_config()
	print("[milky_way] map icon: %s" % str(preload("res://mods/milky_way/map_icon.gd").add()))
	Mods.on_node("res://world/characters/background/background_pony.gd", _on_pony)
	Mods.on_node(_is_unfplap_part_on_her, _hide_part)
	milking = MILKING.new(); milking.name = "Milking"; milking.host = self; add_child(milking)
	var hands := MILK_HANDS.new(); hands.name = "MilkHands"; hands.host = self; hands.milking = milking; add_child(hands)
	delivery = DELIVERY.new(); delivery.name = "Delivery"; delivery.host = self; add_child(delivery)
	var leak := LEAK.new(); leak.name = "Leak"; leak.host = self; leak.milking = milking; add_child(leak)
	var belt := BELT.new(); belt.name = "Belt"; belt.host = self; belt.milking = milking; belt.delivery = delivery; add_child(belt)
	var uniform := UNIFORM.new(); uniform.name = "Uniform"; uniform.host = self; uniform.delivery = delivery; uniform.belt = belt; add_child(uniform)
	var boop := BOOP.new(); boop.name = "Boop"; boop.host = self; boop.milking = milking; add_child(boop)
	var hair := HAIR_MOTION.new(); hair.name = "HairMotion"; hair.host = self; add_child(hair)
	visit = VISIT.new(); visit.name = "Visit"; visit.host = self; visit.milking = milking; visit.delivery = delivery; add_child(visit)
	_ui = SETTINGS_UI.new(self)
	Mods.on_node("res://world/ui/settings_page.gd", _ui.attach)


func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


static func is_her(pony: Variant) -> bool:
	if not is_instance_valid(pony): return false
	var identity: Variant = (pony as Object).get("identity")
	return identity != null and String((identity as Object).get("id")) == ID


func _on_pony(pony: Node) -> void:
	if not is_her(pony): return
	var key := pony.get_instance_id()
	_ponies[key] = pony
	pony.tree_exiting.connect(func(): _drop(key); _ponies.erase(key), CONNECT_ONE_SHOT)
	# Her body, skeleton and dressing settle over the first frames.
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(pony): return
	_apply(pony)


## Puts her teats in line with the settings: the chosen shape, or none.
func _apply(pony: Node) -> void:
	var key := pony.get_instance_id()
	var want := str(config.anatomy)
	var t: Variant = _teats.get(key)
	if is_instance_valid(t) and (want == "off" or str(t.variant) != want):
		t.detach(); (t as Node).queue_free(); _teats.erase(key); t = null
	if want != "off" and not is_instance_valid(t):
		var made := TEATS.new()
		made.name = "MilkyWayTeats_%d" % key
		add_child(made)
		var why: String = made.attach(pony, want)
		if why != "":
			push_warning("[milky_way] teats not attached: " + why)
			made.queue_free()
		else:
			_teats[key] = made; t = made
			print("[milky_way] teats attached (", want, ")")
	if is_instance_valid(t): _tune(t)
	_refresh_unfplap(pony)


func _tune(t: Node) -> void:
	t.set("HANG_FOLLOW", BASE.swing * float(config.swing))
	t.set("STIFFNESS", BASE.stiffness * float(config.stiffness))
	t.set("DAMPING", BASE.damping * float(config.damping))
	t.set("BOUNCE", BASE.bounce * float(config.bounce))
	t.set("KICK_SWING", 2.6 * float(config.swing))
	t.set("KICK_BOUNCE", 1.4 * float(config.bounce))


func _process(delta: float) -> void:
	_drive_stance()
	_tick += delta
	if _tick < 5.0: return
	_tick = 0.0
	milking.tick()
	_feel_full()


## How full she is shows in how she carries herself: fuller teats hang tauter (teats.gd firm),
## and full or sore she takes it slowly, the game's own slow stroll (pony_navigator.gd dawdle),
## when she's about by herself. Her errands (the round, going to change, going home) set their own pace.
const FIRM := {"empty": 0.0, "fine": 0.25, "full": 0.75, "sore": 1.0}

func _feel_full() -> void:
	var pony: Node3D = her()
	if pony == null or not is_instance_valid(milking): return
	var full := str(milking.call("fullness"))
	var t: Node = teats_for(pony)
	if t != null and "firm" in t: t.set("firm", float(FIRM.get(full, 0.25)))
	var nav: Node = pony.get_node_or_null("Navigator")
	if nav != null and full in ["full", "sore"] and "_dawdle_seconds" in nav: nav.set("_dawdle_seconds", 12.0)


# --- milking stance ------------------------------------------------------------------------
var _stance: Node
var _stance_held := {}         # navigator owner/wander saved while she stands for milking


## While she has agreed to milking and Anon is close, she stands still with her legs set wide
## (stance.gd); otherwise the stance eases out and she goes back to her day.
func _drive_stance() -> void:
	var her := her()
	if her == null or str(config.anatomy) == "off":
		_release_stance(); return
	var sk: Variant = her.get("skeleton")
	if not sk is Skeleton3D: return
	if not is_instance_valid(_stance) or _stance.get_parent() != sk:
		if is_instance_valid(_stance): _stance.queue_free()
		_stance = STANCE.new(); _stance.name = "MilkyWayStance"
		(sk as Skeleton3D).add_child(_stance)
		if not _stance.setup(sk): _stance.queue_free(); _stance = null; return
	var want: bool = milking.consented() and _anon_near(her) and _standing(her)
	_stance.target = 1.0 if want else 0.0
	var nav: Node = her.get_node_or_null("Navigator")
	if nav == null: return
	if want and _stance_held.is_empty():
		_stance_held = {"owner": str(nav.get("command_owner")), "wander": nav.get("wander_enabled")}
		nav.set("command_owner", STANCE_OWNER)
		if nav.get("wander_enabled") != null: nav.set("wander_enabled", false)
		if nav.has_method("go_to"): nav.call("go_to", her.global_position)   # stand where she is
	elif not want: _release_stance()


func _release_stance() -> void:
	if is_instance_valid(_stance): _stance.target = 0.0
	if _stance_held.is_empty(): return
	var her := her()
	var nav: Node = her.get_node_or_null("Navigator") if her != null else null
	if nav != null and str(nav.get("command_owner")) == STANCE_OWNER:
		nav.set("command_owner", str(_stance_held.get("owner", "")))
		if _stance_held.get("wander") != null: nav.set("wander_enabled", _stance_held.wander)
	_stance_held = {}


func _anon_near(her: Node3D) -> bool:
	var game: Node = Mods.game
	var inv: Variant = game.get("inventory") if is_instance_valid(game) else null
	var camera: Variant = inv.get("camera") if inv != null else null
	if not camera is Camera3D: return false
	var size: Variant = her.get("body_scale")
	var reach := STANCE_NEAR * (float(size) if size != null else 1.0)
	var flat := (camera as Camera3D).global_position - her.global_position; flat.y = 0.0
	return flat.length() < reach


## On her own four hooves: not carried, sitting, lying or in a mod's pose.
func _standing(her: Node3D) -> bool:
	if her.has_method("is_held") and bool(her.call("is_held")): return false
	if her.has_method("resting_hold") and bool(her.call("resting_hold")): return false
	var t: Node = teats_for(her)
	if t != null and t.has_method("_tilted") and bool(t.call("_tilted")): return false
	return true


## Her pony in the world now, or null.
func her() -> Node3D:
	for pony: Variant in _ponies.values():
		if is_instance_valid(pony) and (pony as Node3D).is_inside_tree(): return pony
	return null


# --- testing tools (Settings → More → Milky Way; removed before release) -----------------------

## Refills her six bottles for today and clears soreness. Returns a short note for the button.
func debug_reset_milking() -> String:
	var st: Dictionary = Mods.state(ID)
	var clock := get_node_or_null("/root/TimeOfDay")
	var day := int(clock.get("day")) if clock != null else 0
	st.supply_day = day; st.milked_today = 0; st.milked_l = 0; st.milked_r = 0
	st.last_milked_day = day; st.last_drained_day = day; st.sore_told_day = -1
	Mods.save_changed()
	print("[milky_way] debug: milking reset (6 bottles today)")
	return "Refilled: 6 today"


## Summons her on a milk delivery to a random adult pony (delivery.gd).
func debug_summon_delivery() -> String:
	return str(visit.call("summon_round")) if is_instance_valid(visit) else "Not ready"


## Puts one empty milk bottle in the briefcase. Returns a short note for the button.
func debug_spawn_bottle() -> String:
	var game: Node = Mods.game
	var inv: Variant = game.get("inventory") if is_instance_valid(game) else null
	var store: Variant = inv.get("inventory") if inv != null else null
	if store == null or not store.has_method("grant"): return "Not in a world"
	var slot := int(store.call("grant", "food-empty:milky-way-milk", 1))
	if slot < 0: return str(store.get("last_error")) if store.get("last_error") else "No room"
	print("[milky_way] debug: empty bottle -> slot %d" % (slot + 1))
	return "Added (slot %d)" % (slot + 1)


func teats_for(pony: Node) -> Node:
	var t: Variant = _teats.get(pony.get_instance_id()) if is_instance_valid(pony) else null
	return t if is_instance_valid(t) else null


# --- unfplap's anatomy on her (runtime only; unfplap's files are untouched) -------------------

func _is_unfplap_part_on_her(node: Node) -> bool:
	if not node is MeshInstance3D or not String(node.name).begins_with("UnfplapAnatomy"): return false
	return is_her(_pony_of(node))


func _pony_of(node: Node) -> Node:
	var at := node.get_parent()
	for i in 12:
		if at == null: return null
		if at.get("identity") != null: return at
		at = at.get_parent()
	return null


## Should this unfplap part stay hidden on her? Everything when her anatomy is Off; otherwise just
## unfplap's own generated teats (0.7.0+), which would sit inside hers.
func _part_hidden(mi: MeshInstance3D) -> bool:
	# Her anatomy Off: unfplap's own anatomy (teats included) shows instead, if unfplap is installed.
	if str(config.anatomy) == "off": return false
	# Settings → Milky Way → Integrations: unfplap's own teats, off (hidden) by default.
	return String(mi.name).begins_with("UnfplapAnatomyTeats") and not bool(config.get("unfplap_teats", false))


func _hide_part(node: Node) -> void:
	var mi := node as MeshInstance3D
	var keep_hidden := func() -> void:
		var hide := _part_hidden(mi)
		if hide and mi.visible:
			mi.set_meta("mw_hidden", true); mi.visible = false
		elif not hide and mi.has_meta("mw_hidden"):
			# Allowed again (settings): show what we hid; unfplap's own visibility rules take over.
			mi.remove_meta("mw_hidden"); mi.visible = true
		# unfplap's teat spring lives under its teats: idle it while they're hidden here.
		for child in mi.get_children():
			if String(child.name).begins_with("UnfplapAnatomyTeatJiggle"):
				child.process_mode = Node.PROCESS_MODE_DISABLED if hide else Node.PROCESS_MODE_INHERIT
	if not mi.visibility_changed.is_connected(keep_hidden): mi.visibility_changed.connect(keep_hidden)
	mi.set_meta("mw_keep_hidden", keep_hidden)
	keep_hidden.call()


func _refresh_unfplap(pony: Node) -> void:
	for mi in pony.find_children("UnfplapAnatomy*", "MeshInstance3D", true, false):
		var check: Variant = mi.get_meta("mw_keep_hidden", null)
		if check is Callable: (check as Callable).call()
		elif _part_hidden(mi): (mi as MeshInstance3D).visible = false
	# Shown again by her settings: unfplap shows its parts again on its own next update.


# --- settings ------------------------------------------------------------------------------

func _config_path() -> String:
	return Mods.data_folder(ID).path_join("settings.cfg")


func _load_config() -> void:
	var file := ConfigFile.new()
	if file.load(_config_path()) != OK: return
	for key: String in DEFAULTS:
		var value: Variant = file.get_value(ID, key, DEFAULTS[key])
		if typeof(value) == typeof(DEFAULTS[key]) or (DEFAULTS[key] is float and value is int): config[key] = value
	# One shape since the teats were rebuilt (2026-12-09): the old "b" (Full) is plain on.
	if not str(config.anatomy) in ["a", "off"]: config.anatomy = "a"


## Changes one setting, saves it and applies it to her at once.
func set_setting(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key) or config.get(key) == value: return
	config[key] = value
	var file := ConfigFile.new()
	for k: String in config: file.set_value(ID, k, config[k])
	DirAccess.make_dir_recursive_absolute(Mods.data_folder(ID))
	file.save(_config_path())
	for pony: Variant in _ponies.values():
		if is_instance_valid(pony): _apply(pony)


func _drop(key: int) -> void:
	var t: Variant = _teats.get(key)
	if is_instance_valid(t): t.detach(); (t as Node).queue_free()
	_teats.erase(key)


func _exit_tree() -> void:
	if _ui != null: _ui.detach_all()
	for key in _teats.keys():
		var t: Variant = _teats[key]
		if is_instance_valid(t): t.detach()
	_teats.clear()
