extends Node
## Lively Manes and Tails: the Mane Six's tails bend, wag, lash and flick like the show's, instead of
## swinging as one stiff piece. Their feelings, excitement and movement choose the motion.
##
## How: a SkeletonModifier3D (tail_layer.gd) after the game's own tail on each of the six, added
## only while a motion plays and taken off after. The game's tail code is not changed or replaced.
## Never Celestia or Luna (Flowing Manes has them), nor any other pony, in this version.
##
## What starts a motion, checked every CHECK seconds per pony (the strongest wins, PRIORITY):
## - her face (expressions.dialogue_face): FACES below;
## - excitement.gd's excited() (kissing excepted: kissed, she's resting): "excited";
## - walking or trotting: "trot" (half strength at a walk);
## - standing about: a lazy "sway" now and then, and a rare "tip_flick";
## - flying: the tail streams back ("gallop"), more the faster she flies; hovering, a small "sway".
## Resting (sitting, lying, seated, cuddled, kissed): only a small sway. Busy (carried, ridden,
## asleep, far, paused, intimate): nothing, and any motion fades out.
## Settings > More > Lively Manes and Tails; the `tail` debug command (debug.gd) plays any motion.

const ID := "lively_manes_and_tails"
const HYBRID := "res://world/characters/hybrid_mare/hybrid_mare.gd"
const LAYER := preload("res://mods/lively_manes_and_tails/tail_layer.gd")
const MOTIONS := preload("res://mods/lively_manes_and_tails/motions.gd")
const SETTINGS_UI := preload("res://mods/lively_manes_and_tails/settings_ui.gd")
const DEBUG := preload("res://mods/lively_manes_and_tails/debug.gd")
const CHAINS := preload("res://mods/lively_manes_and_tails/chains.gd")
## Keep this to the game's own Mane Six. Do NOT add Milky Way or any other mod-added pony
## (modChad, 2026-12-09): a mod pony brings her own mane and tail movement (Milky Way:
## mods/milky_way/hair_motion.gd, with her own copy of tail_layer.gd and motions.gd).
const MANE_SIX := ["twilight_sparkle", "rainbow_dash", "rarity", "pinkie_pie", "fluttershy", "applejack"]
const NAMES := {"twilight_sparkle": "Twilight Sparkle", "rainbow_dash": "Rainbow Dash", "rarity": "Rarity",
	"pinkie_pie": "Pinkie Pie", "fluttershy": "Fluttershy", "applejack": "Applejack"}

## face -> [motion, once per new face (true) or while it lasts (false)]
const FACES := {
	"happy": ["wag", false], "delighted": ["wag", false], "silly": ["wag", false],
	"affectionate": ["wag", false], "anticipation": ["wag", false],
	"amused": ["swish_slow", true], "crookedsmile": ["swish_quick", true],
	"annoyed": ["lash", true], "angry": ["lash", true], "ponyrage": ["lash", true],
	"angersmug": ["lash", true], "disgusted": ["lash", true],
	"shy": ["tuck", false], "sad": ["tuck", false], "fearful": ["tuck", false], "pain": ["tuck", false],
	"surprised": ["surprise", true], "gasp": ["surprise", true], "ooo": ["surprise", true],
	"suspicious": ["tip_flick", false], "confused": ["tip_flick", false],
}
## Faces that count as calm for the idle sway and flicks.
const CALM := ["", "neutral", "relaxed"]
const PRIORITY := {"lash": 6, "surprise": 6, "excited": 5, "tuck": 4, "wag": 3, "swish_slow": 3, "swish_quick": 3,
	"hook": 3, "trot": 2, "gallop": 2, "tip_flick": 1, "sway": 0, "twitch": 0}
const CHECK := 0.25
## Seconds between wags while a happy face lasts (after each 2.4 s wag).
const WAG_GAP := Vector2(1.5, 3.5)
## Seconds between idle sways, and between rare idle tip flicks.
const SWAY_GAP := Vector2(8.0, 20.0)
const FLICK_GAP := Vector2(30.0, 70.0)
## Seconds between sleep twitches (follows the Idle sway switch).
const TWITCH_GAP := Vector2(6.0, 15.0)
## Speeds (m/s at body scale 1): moving, and trotting when her profile has no trot_entry.
const MOVING := 0.15
## Flying (m/s at body scale 1): below FLY_STREAM she hovers (small sway); from it the tail streams
## back, at full strength by FLY_FULL.
const FLY_STREAM := 1.5
const FLY_FULL := 8.0
const TROT_FALLBACK := 1.6
## Gallop share (0..1, see _galloping) from which the tail streams (and the trot bob stops); the
## lift grows from 60% there to full at a flat-out gallop.
const GALLOP_FROM := 0.3
## How her tail runs (tail_layer.gd FLOWS; user, 2026-12-30, from the show: Fluttershy's streams,
## Pinkie's bounces; then "the rest of the tails"). Sorted by eye from every tail's shape. A pony not
## listed here has a smooth tail, which streams.
const TAIL_FLOW := {
	# Curls, waves and big soft tails.
	"rarity": "bouncy", "pinkie_pie": "bouncy", "caramel_apple": "bouncy", "golden_harvest": "bouncy",
	"shoeshine": "bouncy", "daisy": "bouncy", "diamond_mint": "bouncy", "florina_tart": "bouncy",
	"lemon_hearts": "bouncy", "lemony_gem": "bouncy", "lyrica_lilac": "bouncy", "orange_swirl": "bouncy",
	"perfect_pie": "bouncy", "pinny_lane": "bouncy", "royal_ribbon": "bouncy", "sea_swirl": "bouncy",
	"twinkleshine": "bouncy", "twist": "bouncy", "compass_star": "bouncy", "pokey_pierce": "bouncy",
	"diamond_tiara": "bouncy", "janine_manewitz": "bouncy", "ms_harshwhinny": "bouncy", "prim_hemline": "bouncy",
	"mayor_mare": "bouncy", "lilac_links": "bouncy", "sweetie_drops": "bouncy", "squeaky_belle": "bouncy",
	"suri_polomare": "bouncy", "mrs_shy": "bouncy", "saffron_masala": "bouncy", "party_favor": "bouncy",
	"coco_pommel": "bouncy", "stellar_flare": "bouncy", "berry_punch": "bouncy", "cherry_berry": "bouncy",
	"cherry_spices": "bouncy",
	# Tied, plaited, dreadlocks.
	"applejack": "heavy", "somnambula": "heavy", "sugar_belle": "heavy", "tree_hugger": "heavy",
	# Broad and one piece, or arched.
	"angel_wings": "broad", "blossomforth": "broad", "meadow_flower": "broad", "peachy_sweet": "broad",
	"sunshower": "broad", "twilight_velvet": "broad", "cloud_kicker": "broad", "fiddly_twang": "broad",
	"helia": "broad", "octavia_melody": "broad", "red_gala": "broad", "sassaflash": "broad", "sunny_rays": "broad",
	"vinyl_scratch": "broad", "luster_dawn": "broad", "sunset_shimmer": "broad", "moon_dancer": "broad",
	"raven_inkwell": "broad", "photo_finish": "broad", "tempest_shadow": "broad",
	# Short.
	"big_mcintosh": "short", "windy_whistles": "short", "dr_caballeron": "short", "king_sombra": "short",
	"double_diamond": "short", "igneous_rock": "short", "jackpot": "short", "flash_sentry": "short",
	"thunderlane": "short", "comet_tail": "short", "drwhooves": "short", "night_light": "short",
	"prince_blueblood": "short", "braeburn": "short", "limestone_pie": "short", "marble_pie": "short",
	"wild_fire": "short", "silver_spoon": "short",
}


static func tail_flow(id: String) -> String:
	return str(TAIL_FLOW.get(id, "ribbon"))


## VR: no motions beyond this far from the headset (as Flowing Manes).
const VR_RANGE := 12.0

## Seated tail fix (tail_layer.gd seat_mode): "off", "lay" (laid out behind her) or "curl"
## (laid out, then curled round to one side). Both approved 2026-11-29; the user picks.
const SEAT_MODES := {"off": 0, "lay": 1, "curl": 2}

## Moving manes slider range (Settings): the nearest this many ponies' manes move.
const MANE_CAP_MIN := 1
const MANE_CAP_MAX := 24
const DEFAULTS := {
	"seated": "lay",
	"manes": true,
	"mane_cap": 8,   # how many ponies' manes move at once, nearest first (user, 2026-12-17)
	"strength": 1.0, "moods": true, "excitement": true, "movement": true, "idle": true, "flicks": true,
	"twilight_sparkle": true, "rainbow_dash": true, "rarity": true, "pinkie_pie": true, "fluttershy": true, "applejack": true,
}
var config: Dictionary = DEFAULTS.duplicate()
var _ui: RefCounted
var _debug: Node
## Mane and tail-tip chains (chains.gd).
var chains: Node
## pony -> {layer, face, wag_wait, sway_wait, flick_wait, check, state}
var _ponies: Dictionary = {}
## Ponies whose identity was not set yet; retried while they stay in the tree.
var _pending: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## `tail off`: everything stops and no tail moves until `tail on` (not saved; the mod's own switch
## in Settings > Mods does the same for good).
var paused := false
## `tail perf`: {"until": msec, "started": msec, "rows", "frames", "main_us", "main_frames", "physics_start"}, or null.
var _profile: Variant = null


func _ready() -> void:
	add_to_group(ID)
	_rng.randomize()
	_load_config()
	Mods.on_node(HYBRID, _track)
	_ui = SETTINGS_UI.new(self)
	Mods.on_node("res://world/ui/settings_page.gd", _ui.attach)
	chains = CHAINS.new()
	chains.name = "LivelyManesAndTailsChains"
	chains.set("mod", self)
	chains.set("enabled", bool(config.manes))
	chains.set("cap", int(config.mane_cap))
	add_child(chains)
	_debug = DEBUG.new()
	_debug.name = "LivelyManesAndTailsDebug"
	_debug.set("mod", self)
	add_child(_debug)


## Switched off in Settings > Mods: every layer comes off at once; the tails are the game's again.
func _exit_tree() -> void:
	if _ui != null: _ui.call("detach_all")
	if is_instance_valid(chains): chains.call("drop_all")
	for pony: Variant in _ponies.keys(): _drop_layer(_ponies[pony])
	_ponies.clear()
	_pending.clear()


# ---------------------------------------------------------------- settings

func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


func _config_path() -> String:
	return Mods.data_folder(ID).path_join("settings.cfg")


## The mod was called Lively Tails (id lively_tails) until 2026-11-29: its saved settings are
## picked up once from the old folder.
const OLD_ID := "lively_tails"

func _load_config() -> void:
	var file := ConfigFile.new()
	if file.load(_config_path()) != OK:
		var old := ConfigFile.new()
		if old.load(Mods.data_folder(OLD_ID).path_join("settings.cfg")) != OK: return
		for key: String in DEFAULTS:
			if old.has_section_key(OLD_ID, key): file.set_value(ID, key, old.get_value(OLD_ID, key))
		DirAccess.make_dir_recursive_absolute(Mods.data_folder(ID))
		file.save(_config_path())
	for key: String in DEFAULTS:
		var value: Variant = file.get_value(ID, key, DEFAULTS[key])
		if typeof(value) == typeof(DEFAULTS[key]) or (DEFAULTS[key] is float and value is int): config[key] = value
	config.strength = clampf(float(config.strength), 0.0, 1.5)
	config.mane_cap = clampi(int(config.mane_cap), MANE_CAP_MIN, MANE_CAP_MAX)
	if not SEAT_MODES.has(str(config.seated)): config.seated = "lay"


func set_setting(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key) or config.get(key) == value: return
	config[key] = value
	var file := ConfigFile.new()
	for k: String in config: file.set_value(ID, k, config[k])
	DirAccess.make_dir_recursive_absolute(Mods.data_folder(ID))
	file.save(_config_path())
	if key == "manes" and is_instance_valid(chains): chains.call("set_enabled", bool(value))
	if key == "mane_cap" and is_instance_valid(chains): chains.set("cap", int(value))


# ---------------------------------------------------------------- ponies

static func pony_id(pony: Node) -> String:
	var identity: Variant = pony.get("identity")
	if identity == null: return ""
	if identity.has_method("character"): return str(identity.character())
	return str(identity.get("id"))


func is_mane_six(pony: Node) -> bool:
	return pony_id(pony) in MANE_SIX


## Princesses are Flowing Manes' (never touched here).
const NOT_OURS := ["celeste", "celestia", "princess_celestia", "luna", "princess_luna"]


func wants_tail(pony: Node) -> bool:
	if pony_id(pony) in NOT_OURS: return false
	var script: Variant = pony.get_script()
	if script is Script and str((script as Script).resource_path).contains("/princesses/"): return false
	return true


func tracked(pony: Node) -> bool:
	return _ponies.has(pony)


func _track(pony: Node) -> void:
	if _ponies.has(pony) or _pending.has(pony) or not pony is Node3D or not pony.is_inside_tree(): return
	# Her identity is set as she's built; wait for it instead of dropping her for this tree visit.
	if pony.get("identity") == null:
		_pending[pony] = true
		return
	_register(pony)


func _register(pony: Node) -> void:
	if _ponies.has(pony) or not is_instance_valid(pony) or not pony.is_inside_tree(): return
	if pony.get("identity") == null: return
	# Every pony gets the tails (user, 2026-12-17: "ALL ponies get the tail animations", the same
	# reactions as the Mane Six), except the princesses (Flowing Manes owns their manes and tails).
	# A pony without the game's tail rig (Zecora, Spike) simply never gets a layer (_layer).
	if not wants_tail(pony): return
	_ponies[pony] = {"layer": null, "face": "", "wag_wait": 0.0, "sway_wait": _rng.randf_range(2.0, SWAY_GAP.y),
		"flick_wait": _rng.randf_range(FLICK_GAP.x, FLICK_GAP.y), "twitch_wait": _rng.randf_range(TWITCH_GAP.x, TWITCH_GAP.y),
		"check": _rng.randf() * CHECK, "state": 0}
	pony.tree_exiting.connect(_forget.bind(pony), CONNECT_ONE_SHOT)
	if is_instance_valid(chains): chains.call("track", pony)


func _check_pending() -> void:
	if _pending.is_empty(): return
	for pony: Variant in _pending.keys():
		if not is_instance_valid(pony) or not (pony as Node).is_inside_tree():
			_pending.erase(pony)
			continue
		if pony.get("identity") != null:
			_pending.erase(pony)
			_register(pony as Node)


func _forget(pony: Variant) -> void:
	if _ponies.has(pony): _drop_layer(_ponies[pony])
	if is_instance_valid(chains): chains.call("forget", pony)
	_ponies.erase(pony)
	_pending.erase(pony)


func ponies() -> Array:
	return _ponies.keys()


## Her layer, on her hair skeleton right after the game's tail, bound to its joints. Null if her
## tail isn't built (yet) or isn't the one this mod knows.
func _layer(pony: Node3D, row: Dictionary) -> Node:
	var tail: Variant = pony.get("tail_motion")
	var sk: Variant = pony.get("hair_skeleton")
	if not tail is SkeletonModifier3D or not sk is Skeleton3D or not is_instance_valid(tail): return null
	var springs: Variant = tail.get("springs")
	if springs == null: return null
	var layer: Node = row.layer
	if is_instance_valid(layer) and layer.get_meta("skeleton", null) != sk:
		_drop_layer(row)
		layer = null
	if not is_instance_valid(layer):
		layer = LAYER.new()
		layer.name = "LivelyManesAndTailsLayer"
		layer.set_meta("skeleton", sk)
		layer.set("profile", _profile)
		layer.set("flow", tail_flow(pony_id(pony)))
		row.layer = layer
		row.bound = false
	if layer.get_parent() != sk:
		if layer.get_parent() != null: layer.get_parent().remove_child(layer)
		(sk as Skeleton3D).add_child(layer)
	if not bool(row.get("bound", false)):
		if not bool(layer.call("bind", pony, springs)):
			_drop_layer(row)
			return null
		row.bound = true
	return layer


func _drop_layer(row: Dictionary) -> void:
	var layer: Variant = row.get("layer")
	row.layer = null
	row.bound = false
	if is_instance_valid(layer):
		if (layer as Node).get_parent() != null: (layer as Node).get_parent().remove_child(layer)
		(layer as Node).queue_free()


## Plays `name` on her now, whatever her mood (the `tail` command). False if she has no tail
## this mod can move.
func force(pony: Node3D, name: String) -> bool:
	if paused or not _ponies.has(pony) or not MOTIONS.MOTIONS.has(name): return false
	var row: Dictionary = _ponies[pony]
	var layer := _layer(pony, row)
	if layer == null: return false
	layer.set("target_weight", 1.0)
	layer.set("strength", float(config.strength))
	layer.call("play", name, 1.0, true)
	return true


func stop(pony: Node3D) -> void:
	if not _ponies.has(pony): return
	var layer: Variant = _ponies[pony].get("layer")
	if is_instance_valid(layer): layer.call("stop_all")


func playing(pony: Node3D) -> String:
	if not _ponies.has(pony): return ""
	var layer: Variant = _ponies[pony].get("layer")
	return str(layer.call("current")) if is_instance_valid(layer) and (layer as Node).is_inside_tree() else ""


func set_paused(value: bool) -> void:
	paused = value
	if paused:
		for pony: Variant in _ponies.keys(): _drop_layer(_ponies[pony])


## Starts measuring for `seconds`; perf_report() gives the result once perf_done() is true.
func perf_start(seconds: float) -> void:
	_profile = {"until": Time.get_ticks_msec() + int(seconds * 1000.0), "started": Time.get_ticks_msec(),
		"rows": {}, "frames": {}, "main_us": 0, "main_frames": 0, "physics_start": Engine.get_physics_frames()}
	for pony: Variant in _ponies.keys():
		var layer: Variant = _ponies[pony].get("layer")
		if is_instance_valid(layer): layer.set("profile", _profile)


func perf_done() -> bool:
	return _profile == null or Time.get_ticks_msec() >= int(_profile.until)


## The measurement, as text, and stops measuring.
func perf_report() -> String:
	if _profile == null: return "Not measuring."
	var p: Dictionary = _profile
	_profile = null
	for pony: Variant in _ponies.keys():
		var layer: Variant = _ponies[pony].get("layer")
		if is_instance_valid(layer): layer.set("profile", null)
	var seconds := maxf((Time.get_ticks_msec() - int(p.started)) / 1000.0, 0.001)
	var physics_frames := maxi(Engine.get_physics_frames() - int(p.physics_start), 1)
	var lines: Array = ["Lively Manes and Tails cost over %.0f s (%d physics frames, %d Mane Six tracked):" % [seconds, physics_frames, _ponies.size()]]
	var rows: Dictionary = p.rows
	if rows.is_empty(): lines.append("  No tail moved while measuring.")
	for key: String in rows:
		var r: Dictionary = rows[key]
		lines.append("  %s: moving %d%% of frames, %.0f µs a frame while moving (worst %d µs)" % [key,
			roundi(100.0 * int(r.frames) / physics_frames), float(r.total) / maxi(int(r.frames), 1), int(r.max)])
	var frames: Dictionary = p.frames
	var total := 0
	var worst := 0
	for f: Variant in frames:
		total += int(frames[f]); worst = maxi(worst, int(frames[f]))
	var budget := 1000000.0 / maxf(float(Engine.physics_ticks_per_second), 1.0)
	lines.append("  All tails together: %.0f µs a frame on average, worst frame %d µs (%.1f%% of a %d Hz frame)" % [
		float(total) / physics_frames, worst, 100.0 * worst / budget, Engine.physics_ticks_per_second])
	lines.append("  Triggers and bookkeeping: %.1f µs a frame" % (float(p.main_us) / maxi(int(p.main_frames), 1)))
	lines.append("  Not included: the game redrawing (re-skinning) a moving tail, which it would otherwise skip while she stands still. Compare your fps with `tail off`.")
	return "\n".join(lines)


func _process(delta: float) -> void:
	if _profile != null:
		var started := Time.get_ticks_usec()
		_tick(delta)
		_profile.main_us = int(_profile.main_us) + Time.get_ticks_usec() - started
		_profile.main_frames = int(_profile.main_frames) + 1
	else:
		_tick(delta)


## The moving-hair cap for tails too (user, 2026-12-17): only the nearest `mane_cap` ponies' tails
## move (the same setting as the manes); the rest keep the game's own tail. One already moving
## counts TAIL_CAP_HOLD closer, so two at the same distance don't swap back and forth.
const TAIL_CAP_HOLD := 1.0
var _tail_allowed: Dictionary = {}
var _tail_rank_timer := 0.0


func _rank_tails() -> void:
	_tail_allowed.clear()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var from := cam.global_position if cam != null else Vector3.ZERO
	var list: Array = []
	for pony: Variant in _ponies.keys():
		if not is_instance_valid(pony) or not (pony as Node).is_inside_tree() or not (pony as Node3D).is_visible_in_tree(): continue
		var tail: Variant = pony.get("tail_motion")
		if not tail is SkeletonModifier3D or not (tail as SkeletonModifier3D).active: continue
		var d := (pony as Node3D).global_position.distance_to(from) if cam != null else 0.0
		if is_instance_valid(_ponies[pony].get("layer")): d -= TAIL_CAP_HOLD
		list.append([d, pony])
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in mini(int(config.mane_cap), list.size()): _tail_allowed[list[i][1]] = true


func _tick(delta: float) -> void:
	_tail_rank_timer -= delta
	if _tail_rank_timer <= 0.0:
		_tail_rank_timer = CHECK
		_check_pending()
		_rank_tails()
	for pony: Variant in _ponies.keys():
		if not is_instance_valid(pony): _forget(pony); continue
		var row: Dictionary = _ponies[pony]
		var layer: Variant = row.layer
		var attached: bool = is_instance_valid(layer) and (layer as Node).is_inside_tree()
		# Done: off her skeleton again, so the game's settled tail can sleep.
		if attached and not bool(layer.call("busy")):
			(layer as Node).get_parent().remove_child(layer)
			attached = false
		row.check = float(row.check) - delta
		row.wag_wait = float(row.wag_wait) - delta
		row.sway_wait = float(row.sway_wait) - delta
		row.flick_wait = float(row.flick_wait) - delta
		row.twitch_wait = float(row.get("twitch_wait", 0.0)) - delta
		if float(row.check) > 0.0: continue
		row.check = CHECK
		_decide(pony, row, layer if attached else null)


## 0 busy (no motions), 1 resting (small sway only), 2 standing, 3 moving, 4 flying.
func state(pony: Node3D) -> int:
	if not pony.is_inside_tree() or not pony.is_in_group("sim_ponies"): return 0
	if pony.get("sim_tier") != null and int(pony.get("sim_tier")) > 1: return 0
	var tail: Variant = pony.get("tail_motion")
	if not tail is SkeletonModifier3D or not (tail as SkeletonModifier3D).active: return 0
	if not pony.visible: return 0
	# Flying comes before the busy checks: flight pauses her ground motion while it flies her.
	if flying(pony):
		if pony.get("_held") == true or bool(pony.get_meta("sex_active", false)): return 0
		return 4
	if pony.get("sleeping") == true or pony.get("motion_paused") == true or pony.get("_held") == true: return 0
	if bool(pony.get_meta("sex_active", false)) or pony.has_meta("sex_aftercare"): return 0
	var vp := get_viewport()
	if vp != null and vp.use_xr:
		var cam := vp.get_camera_3d()
		if cam != null and cam.global_position.distance_to(pony.global_position) > VR_RANGE: return 0
	if pony.has_meta("seated") or bool(pony.get_meta("cuddle_active", false)): return 1
	var affection: Node = pony.get_node_or_null("Affection")
	if affection != null and str(affection.get("kind")) == "kiss": return 1
	var posture: Variant = pony.get("posture")
	if posture is RefCounted and posture.has_method("settled") and (not bool(posture.settled()) or bool(posture.active())): return 1
	return 3 if _speed(pony) > MOVING else 2


## Sitting, lying (or getting up or down), asleep, seated or cuddled: her tail should rest on
## what's under her. Holds even while a scene has paused her (the spa table), but not while she's
## carried, flying, far or hidden.
func seated(pony: Node3D) -> bool:
	if not pony.is_inside_tree() or not pony.visible: return false
	if pony.get("sim_tier") != null and int(pony.get("sim_tier")) > 1: return false
	var tail: Variant = pony.get("tail_motion")
	if not tail is SkeletonModifier3D or not (tail as SkeletonModifier3D).active: return false
	if pony.get("_held") == true: return false
	var flight: Variant = pony.get("flight")
	if flight != null and flight.has_method("active") and bool(flight.active()): return false
	if pony.get("sleeping") == true or pony.has_meta("seated") or bool(pony.get_meta("cuddle_active", false)): return true
	var posture: Variant = pony.get("posture")
	return posture is RefCounted and posture.has_method("settled") and (not bool(posture.settled()) or bool(posture.active()))


func flying(pony: Node3D) -> bool:
	var flight: Variant = pony.get("flight")
	return flight != null and flight.has_method("active") and bool(flight.active())


## Her flying speed (m/s at body scale 1): her velocity, as flight moves her by it.
func _fly_speed(pony: Node3D) -> float:
	var scale := float(pony.get("body_scale")) if pony.get("body_scale") != null else 1.0
	var v: Variant = pony.get("velocity")
	return (v as Vector3).length() / maxf(scale, 0.01) if v is Vector3 else 0.0


func _speed(pony: Node3D) -> float:
	var scale := float(pony.get("body_scale")) if pony.get("body_scale") != null else 1.0
	return float(pony.get("actual_speed")) / maxf(scale, 0.01) if pony.get("actual_speed") != null else 0.0


func _trotting(pony: Node3D) -> bool:
	var profile: Variant = pony.get("profile")
	var entry := TROT_FALLBACK
	if profile != null and profile.get("trot_entry") != null: entry = float(profile.get("trot_entry"))
	return _raw_speed(pony) >= entry


func _raw_speed(pony: Node3D) -> float:
	return float(pony.get("actual_speed")) if pony.get("actual_speed") != null else 0.0


## How much she's galloping, 0..1: the game's own gallop blend (pony_step_timing.gd), or, where
## that isn't kept, her speed between the gallop entry and the top of her gallop band (her profile's
## speeds are already scaled to her size, as actual_speed is).
func _galloping(pony: Node3D) -> float:
	var g := 0.0
	var timing: Variant = pony.get("step_timing")
	if timing != null and timing.get("gallop_blend") != null: g = clampf(float(timing.get("gallop_blend")), 0.0, 1.0)
	var profile: Variant = pony.get("profile")
	if profile != null and profile.get("gallop_entry") != null:
		var entry := float(profile.get("gallop_entry"))
		var top: float = float((profile.get("gallop_speed") as Vector2).y) if profile.get("gallop_speed") is Vector2 else entry + 1.5
		g = maxf(g, clampf((_raw_speed(pony) - entry) / maxf(top - entry, 0.1), 0.0, 1.0))
	return g


func _decide(pony: Node3D, row: Dictionary, layer: Variant) -> void:
	if paused: return
	if is_instance_valid(chains):
		var galloping := layer != null and str(layer.call("current")) == "gallop"
		var streaming := 0.0
		if galloping:
			match state(pony):
				3: streaming = _galloping(pony)
				4: streaming = clampf(inverse_lerp(FLY_STREAM, FLY_FULL, _fly_speed(pony)), 0.0, 1.0)
		chains.call("set_tip_straight", pony, streaming)
	var on := bool(config.get(pony_id(pony), true)) and _tail_allowed.has(pony)
	var now := state(pony) if on else 0
	row.state = now
	# Seated tail: the layer stays on her while she sits or lies, to keep the tail out of the floor.
	var seat := int(SEAT_MODES.get(str(config.seated), 0)) if on and seated(pony) else 0
	if seat > 0 and layer == null:
		layer = _layer(pony, row)
	if layer != null: layer.set("seat_mode", seat)
	var forced: bool = layer != null and bool(layer.call("forced_playing"))
	# Asleep (busy otherwise): her tail rests on what's under her and twitches now and then.
	var asleep: bool = on and pony.get("sleeping") == true and seat > 0
	if layer != null:
		layer.set("strength", float(config.strength))
		layer.set("flow_on", (now == 2 or now == 3) and bool(config.movement) and not forced)
		layer.set("target_weight", 1.0 if (now > 0 or forced or asleep) else 0.0)
		if now == 0 and not forced and not asleep: layer.call("stop_all")
	if asleep and not forced and bool(config.idle) and float(row.twitch_wait) <= 0.0:
		row.twitch_wait = _rng.randf_range(TWITCH_GAP.x, TWITCH_GAP.y)
		if layer != null and str(layer.call("current")) == "":
			layer.call("play", "twitch", 1.0, false)
	var expressions: Variant = pony.get("expressions")
	var face := str(expressions.get("dialogue_face")) if expressions != null and expressions.get("dialogue_face") != null else ""
	var changed: bool = face != str(row.face)
	row.face = face
	if now == 0 or forced: return
	# What she'd do now: [motion, strength] candidates, the strongest wins.
	# (A dictionary: a lambda can't assign to the locals around it.)
	var pick := {"name": "", "scale": 1.0}
	var add := func(name: String, s: float) -> void:
		if pick.name == "" or int(PRIORITY[name]) > int(PRIORITY[pick.name]):
			pick.name = name
			pick.scale = s
	if now == 4:
		if bool(config.movement):
			var speed := _fly_speed(pony)
			if speed >= FLY_STREAM: add.call("gallop", lerpf(0.6, 1.0, clampf(inverse_lerp(FLY_STREAM, FLY_FULL, speed), 0.0, 1.0)))
			else: add.call("sway", 0.6)
	elif now == 1:
		if bool(config.idle) and float(row.sway_wait) <= 0.0:
			add.call("sway", 0.5)
			row.sway_wait = _rng.randf_range(SWAY_GAP.x, SWAY_GAP.y) + 4.0
	else:
		if bool(config.moods) and FACES.has(face):
			var pair: Array = FACES[face]
			var name := str(pair[0])
			if bool(pair[1]):
				if changed: add.call(name, 1.0)
			elif name == "wag":
				if float(row.wag_wait) <= 0.0:
					add.call(name, 1.0)
					row.wag_wait = float(MOTIONS.MOTIONS.wag[0]) + _rng.randf_range(WAG_GAP.x, WAG_GAP.y)
			else:
				add.call(name, 1.0)
		var excitement: Variant = pony.get("excitement")
		if bool(config.excitement) and excitement is Node and excitement.has_method("excited") and bool(excitement.excited()):
			add.call("excited", 1.0)
		if now == 3 and bool(config.movement):
			var gallop := _galloping(pony)
			if gallop > GALLOP_FROM: add.call("gallop", lerpf(0.6, 1.0, inverse_lerp(GALLOP_FROM, 1.0, gallop)) * float(LAYER.FLOWS[tail_flow(pony_id(pony))].lift))
			else: add.call("trot", 1.0 if _trotting(pony) else 0.5)
		if now == 2 and face in CALM:
			if bool(config.idle) and float(row.sway_wait) <= 0.0:
				add.call("sway", 1.0)
				row.sway_wait = _rng.randf_range(SWAY_GAP.x, SWAY_GAP.y) + 4.0
			elif bool(config.flicks) and float(row.flick_wait) <= 0.0:
				add.call("tip_flick", 1.0)
				row.flick_wait = _rng.randf_range(FLICK_GAP.x, FLICK_GAP.y)
	var want: String = pick.name
	var scale: float = pick.scale
	if want == "": return
	var current := str(layer.call("current")) if layer != null else ""
	if want == current:
		layer.call("hold", want)
		return
	if current != "" and int(PRIORITY[want]) <= int(PRIORITY[current]) and not want in ["wag", "swish_slow", "swish_quick", "trot", "gallop"]:
		return
	if current != "" and int(PRIORITY[want]) < int(PRIORITY[current]): return
	var l := _layer(pony, row)
	if l == null: return
	l.set("strength", float(config.strength))
	l.set("target_weight", 1.0)
	l.call("play", want, scale, false)
