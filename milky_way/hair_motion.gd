extends Node
## Milky Way's mane and tail movement (modChad). Lively Manes and Tails only moves the Mane Six,
## so she carries her own, built the same way:
## - mane: mane_springs.gd, springs on her own lock bones, on while she's near and in view;
## - tail: tail_layer.gd (a copy of Lively Manes and Tails'), driven as that mod's main.gd drives
##   the Mane Six: mood motions from her face (wag, swish, lash, tuck, surprise, tip flick),
##   excitement, trot and gallop, idle sways and flicks, sleep twitches, and the seated lay.
## The tail layer sits on her hair skeleton only while something plays or the hair still moves,
## so the game's own settled tail can sleep.

const LAYER := preload("res://mods/milky_way/tail_layer.gd")
const MOTIONS := preload("res://mods/milky_way/tail_motions.gd")
const MANE := preload("res://mods/milky_way/mane_springs.gd")
const MANE_ON := true
const TAIL_ON := true
const STRENGTH := 1.0
const SEAT_MODE := 1            # tail_layer.gd seat_mode: 0 off, 1 lay, 2 curl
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
const CALM := ["", "neutral", "relaxed"]
const PRIORITY := {"lash": 6, "surprise": 6, "excited": 5, "tuck": 4, "wag": 3, "swish_slow": 3, "swish_quick": 3,
	"hook": 3, "trot": 2, "gallop": 2, "tip_flick": 1, "sway": 0, "twitch": 0}
const CHECK := 0.25
const WAG_GAP := Vector2(1.5, 3.5)
const SWAY_GAP := Vector2(8.0, 20.0)
const FLICK_GAP := Vector2(30.0, 70.0)
const TWITCH_GAP := Vector2(6.0, 15.0)
const MOVING := 0.15
const TROT_FALLBACK := 1.6
const GALLOP_FROM := 0.3
const VR_RANGE := 12.0

var host: Node                  # main.gd
var _her: Node3D
var _mane: SkeletonModifier3D
var _mane_failed := false       # this pony's hair has no lock bones: don't try again
var _row := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func _exit_tree() -> void:
	detach()


func detach() -> void:
	if is_instance_valid(_mane): _mane.queue_free()
	_mane = null
	if not _row.is_empty(): _drop_layer()
	_her = null; _row = {}; _mane_failed = false


func _process(delta: float) -> void:
	var her: Node3D = host.her() if host != null else null
	if her != _her or (_her != null and not is_instance_valid(_her)):
		detach()
		_her = her
		if her != null:
			_row = {"layer": null, "bound": false, "face": "", "wag_wait": 0.0, "sway_wait": _rng.randf_range(2.0, SWAY_GAP.y),
				"flick_wait": _rng.randf_range(FLICK_GAP.x, FLICK_GAP.y), "twitch_wait": _rng.randf_range(TWITCH_GAP.x, TWITCH_GAP.y), "check": 0.0}
	if her == null: return
	if MANE_ON: _tend_mane(her)
	if not TAIL_ON: return
	var layer: Variant = _row.layer
	var attached: bool = is_instance_valid(layer) and (layer as Node).is_inside_tree()
	if attached and not bool(layer.call("busy")):
		(layer as Node).get_parent().remove_child(layer)
		attached = false
	for key: String in ["check", "wag_wait", "sway_wait", "flick_wait", "twitch_wait"]: _row[key] = float(_row[key]) - delta
	if float(_row.check) > 0.0: return
	_row.check = CHECK
	_decide(her, layer if attached else null)


# --- mane ----------------------------------------------------------------------------------

func _tend_mane(her: Node3D) -> void:
	var sk: Variant = her.get("hair_skeleton")
	if not sk is Skeleton3D or not is_instance_valid(sk): return
	if is_instance_valid(_mane) and _mane.get_parent() != sk:
		_mane.queue_free(); _mane = null
	if not is_instance_valid(_mane):
		if _mane_failed: return
		var mesh := (sk as Skeleton3D).find_child("*DevkitMane", true, false) as MeshInstance3D
		var mane: SkeletonModifier3D = MANE.new()
		mane.name = "MilkyWayManeSprings"
		(sk as Skeleton3D).add_child(mane)
		if not bool(mane.call("setup", mesh)):
			mane.queue_free()
			_mane_failed = true
			print("[milky_way] hair: no lock bones found, mane springs off")
			return
		_mane = mane
		print("[milky_way] hair: mane springs on")
	var near: bool = her.is_inside_tree() and her.visible and (her.get("sim_tier") == null or int(her.get("sim_tier")) <= 1) and her.get("motion_paused") != true
	var vp := get_viewport()
	if near and vp != null and vp.use_xr:
		var cam := vp.get_camera_3d()
		if cam != null and cam.global_position.distance_to(her.global_position) > VR_RANGE: near = false
	if near and not _mane.active: _mane.call("reset")
	_mane.active = near
	_mane.set("size", maxf(float(her.get("body_scale")) if her.get("body_scale") != null else 1.0, 0.01))


# --- tail (as Lively Manes and Tails main.gd, for one pony) ---------------------------------

func _layer(pony: Node3D) -> Node:
	var tail: Variant = pony.get("tail_motion")
	var sk: Variant = pony.get("hair_skeleton")
	if not tail is SkeletonModifier3D or not sk is Skeleton3D or not is_instance_valid(tail): return null
	var springs: Variant = tail.get("springs")
	if springs == null: return null
	var layer: Variant = _row.layer
	if is_instance_valid(layer) and (layer as Node).get_meta("skeleton", null) != sk:
		_drop_layer()
		layer = null
	if not is_instance_valid(layer):
		layer = LAYER.new()
		(layer as Node).name = "MilkyWayTailLayer"
		(layer as Node).set_meta("skeleton", sk)
		_row.layer = layer
		_row.bound = false
	if (layer as Node).get_parent() != sk:
		if (layer as Node).get_parent() != null: (layer as Node).get_parent().remove_child(layer)
		(sk as Skeleton3D).add_child(layer)
	if not bool(_row.get("bound", false)):
		if not bool(layer.call("bind", pony, springs)):
			_drop_layer()
			return null
		_row.bound = true
	return layer


func _drop_layer() -> void:
	var layer: Variant = _row.get("layer")
	_row.layer = null
	_row.bound = false
	if is_instance_valid(layer):
		if (layer as Node).get_parent() != null: (layer as Node).get_parent().remove_child(layer)
		(layer as Node).queue_free()


## 0 busy (no motions), 1 resting (small sway only), 2 standing, 3 moving.
func state(pony: Node3D) -> int:
	if not pony.is_inside_tree() or not pony.is_in_group("sim_ponies"): return 0
	if pony.get("sim_tier") != null and int(pony.get("sim_tier")) > 1: return 0
	var tail: Variant = pony.get("tail_motion")
	if not tail is SkeletonModifier3D or not (tail as SkeletonModifier3D).active: return 0
	if pony.get("sleeping") == true or pony.get("motion_paused") == true or pony.get("_held") == true: return 0
	if bool(pony.get_meta("sex_active", false)) or pony.has_meta("sex_aftercare"): return 0
	if not pony.visible: return 0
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


func seated(pony: Node3D) -> bool:
	if not pony.is_inside_tree() or not pony.visible: return false
	if pony.get("sim_tier") != null and int(pony.get("sim_tier")) > 1: return false
	var tail: Variant = pony.get("tail_motion")
	if not tail is SkeletonModifier3D or not (tail as SkeletonModifier3D).active: return false
	if pony.get("_held") == true: return false
	if pony.get("sleeping") == true or pony.has_meta("seated") or bool(pony.get_meta("cuddle_active", false)): return true
	var posture: Variant = pony.get("posture")
	return posture is RefCounted and posture.has_method("settled") and (not bool(posture.settled()) or bool(posture.active()))


func _speed(pony: Node3D) -> float:
	var scale := float(pony.get("body_scale")) if pony.get("body_scale") != null else 1.0
	return _raw_speed(pony) / maxf(scale, 0.01)


func _raw_speed(pony: Node3D) -> float:
	return float(pony.get("actual_speed")) if pony.get("actual_speed") != null else 0.0


func _trotting(pony: Node3D) -> bool:
	var profile: Variant = pony.get("profile")
	var entry := TROT_FALLBACK
	if profile != null and profile.get("trot_entry") != null: entry = float(profile.get("trot_entry"))
	return _raw_speed(pony) >= entry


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


func _decide(pony: Node3D, layer: Variant) -> void:
	var now := state(pony)
	var seat := SEAT_MODE if seated(pony) else 0
	if seat > 0 and layer == null: layer = _layer(pony)
	if layer != null: layer.set("seat_mode", seat)
	var asleep: bool = pony.get("sleeping") == true and seat > 0
	if layer != null:
		layer.set("strength", STRENGTH)
		layer.set("target_weight", 1.0 if (now > 0 or asleep) else 0.0)
		if now == 0 and not asleep: layer.call("stop_all")
	if asleep and float(_row.twitch_wait) <= 0.0:
		_row.twitch_wait = _rng.randf_range(TWITCH_GAP.x, TWITCH_GAP.y)
		if layer != null and str(layer.call("current")) == "": layer.call("play", "twitch", 1.0, false)
	var expressions: Variant = pony.get("expressions")
	var face := str(expressions.get("dialogue_face")) if expressions != null and expressions.get("dialogue_face") != null else ""
	var changed: bool = face != str(_row.face)
	_row.face = face
	if now == 0: return
	var pick := {"name": "", "scale": 1.0}
	var add := func(name: String, s: float) -> void:
		if pick.name == "" or int(PRIORITY[name]) > int(PRIORITY[pick.name]):
			pick.name = name
			pick.scale = s
	if now == 1:
		if float(_row.sway_wait) <= 0.0:
			add.call("sway", 0.5)
			_row.sway_wait = _rng.randf_range(SWAY_GAP.x, SWAY_GAP.y) + 4.0
	else:
		if FACES.has(face):
			var pair: Array = FACES[face]
			var name := str(pair[0])
			if bool(pair[1]):
				if changed: add.call(name, 1.0)
			elif name == "wag":
				if float(_row.wag_wait) <= 0.0:
					add.call(name, 1.0)
					_row.wag_wait = float(MOTIONS.MOTIONS.wag[0]) + _rng.randf_range(WAG_GAP.x, WAG_GAP.y)
			else:
				add.call(name, 1.0)
		var excitement: Variant = pony.get("excitement")
		if excitement is Node and excitement.has_method("excited") and bool(excitement.excited()):
			add.call("excited", 1.0)
		if now == 3:
			var gallop := _galloping(pony)
			if gallop > GALLOP_FROM: add.call("gallop", lerpf(0.6, 1.0, inverse_lerp(GALLOP_FROM, 1.0, gallop)))
			else: add.call("trot", 1.0 if _trotting(pony) else 0.5)
		if now == 2 and face in CALM:
			if float(_row.sway_wait) <= 0.0:
				add.call("sway", 1.0)
				_row.sway_wait = _rng.randf_range(SWAY_GAP.x, SWAY_GAP.y) + 4.0
			elif float(_row.flick_wait) <= 0.0:
				add.call("tip_flick", 1.0)
				_row.flick_wait = _rng.randf_range(FLICK_GAP.x, FLICK_GAP.y)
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
	var l := _layer(pony)
	if l == null: return
	l.set("strength", STRENGTH)
	l.set("target_weight", 1.0)
	l.call("play", want, scale, false)
