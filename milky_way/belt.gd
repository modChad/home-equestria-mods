extends Node
## Milky Way's bottle belt (models/belt.scn, authored in her body's rest space): a girth belt with
## three bottle loops a side and a cowbell. Part of her delivery uniform: worn only while uniform.gd
## has her dressed (`worn`), sold out or not, and off while she lies down or sleeps. One bottle
## shows per bottle she carries (up to 6). While she's out delivering the cowbell swings and jingles as she walks.

const SCENE := "res://mods/milky_way/models/belt.scn"
const BONE := "pony_spine2"
const SLOTS := ["slot_L0", "slot_R0", "slot_L1", "slot_R1", "slot_L2", "slot_R2"]
const STRAP := Color("5e3b22")
const BELL := false             # the cowbell and its jingle: off (user found it annoying, 2026-12-08)
const BELL_SWING := 0.5        # radians at most
const BELL_STIFF := 40.0
const BELL_DAMP := 3.0
const JINGLE_STEP := 0.55      # metres walked between jingles (faster pace, more often)
const COAT_GIRTH := 1.06       # the strap's size over her coat
const COAT_CENTRE := 0.481     # height of the strap's middle in her body mesh's space
const COAT_OUT := 0.012        # bottles, loops and bell: this far further out over the coat

var host: Node                 # main.gd
var milking: Node
var delivery: Node
var _her: Node3D
var _attach: BoneAttachment3D
var _root: Node3D
var _bell: Node3D              # pivot carrying bell + clapper + loop
var _bell_a := Vector2.ZERO
var _bell_v := Vector2.ZERO
var _last_pos := Vector3.INF
var _last_v := Vector3.ZERO
var _walked := 0.0
var _check := 0.0
var _stock := 0
var _delivering := false
var _audio: AudioStreamPlayer3D
var _rings: Array[AudioStream] = []
var worn := false            # uniform.gd: the uniform is on
var over_coat := false       # uniform.gd: her coat is on, the belt sits over it
var _fitted := false
var _rest := {}                # node -> its transform as built


func _ready() -> void:
	for n in ["a", "b", "c"]:
		var path := "res://mods/milky_way/sounds/bell_%s.ogg" % n
		var stream: AudioStream = AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null
		if stream != null: _rings.append(stream)


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		# The belt carries the round's bottles (delivery.gd carried()), not her whole stock: she keeps
		# two more to sell, and counting those left the belt full for the first two deliveries.
		_stock = milking.stock() if milking != null else 0
		if delivery != null and delivery.has_method("carried"): _stock = mini(_stock, int(delivery.call("carried")))
		_delivering = delivery != null and bool(delivery.active())
	var her: Node3D = host.her() if host != null else null
	var wear := her != null and worn and not _resting(her)
	if not wear:
		if is_instance_valid(_attach): _attach.visible = false
		_last_pos = Vector3.INF
		return
	if her != _her or not is_instance_valid(_attach):
		if not _build(her): return
	_attach.visible = true
	if over_coat != _fitted: _fit()
	for i in SLOTS.size():
		var b := _root.find_child(SLOTS[i], true, false) as Node3D
		if b != null: b.visible = i < _stock
	_move(delta)


## Lying down or asleep: she takes it off first; back on when she stands.
func _resting(her: Node3D) -> bool:
	if her.get("sleeping") == true: return true
	var posture: Variant = her.get("posture")
	if posture == null: return false
	var asked := str(posture.get("requested"))
	return asked.contains("lie") or asked.contains("sleep")


func _build(her: Node3D) -> bool:
	if is_instance_valid(_attach): _attach.queue_free()
	_her = her; _bell = null
	var sk: Variant = her.get("skeleton")
	if not sk is Skeleton3D: return false
	var skeleton := sk as Skeleton3D
	var bone := skeleton.find_bone(BONE)
	var ps: PackedScene = load(SCENE) as PackedScene
	if bone < 0 or ps == null: return false
	var model: Variant = her.get("_model")
	var body := (model as Node).find_child("MareBody", true, false) as MeshInstance3D if model is Node else null
	var mesh_space := body.transform if body != null and body.get_parent() == skeleton else Transform3D.IDENTITY
	_attach = BoneAttachment3D.new()
	_attach.name = "MilkyWayBelt"
	_attach.bone_name = BONE
	skeleton.add_child(_attach)
	_root = ps.instantiate() as Node3D
	_attach.add_child(_root)
	_root.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * mesh_space
	# Straps in the game's cel look (her body's shader, leather colour).
	var src: Material = body.get_active_material(0) if body != null else null
	for mi: MeshInstance3D in _root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var n := String(mi.name)
		if n == "belt" or n.begins_with("conn_") or n.begins_with("holder_") or n.begins_with("loop_"):
			if src is ShaderMaterial:
				var m := (src as ShaderMaterial).duplicate(true) as ShaderMaterial
				m.set_shader_parameter("color", STRAP)
				if m.get_shader_parameter("shadow_color") != null: m.set_shader_parameter("shadow_color", STRAP.darkened(0.25))
				mi.material_override = m
	# The bell swings from its loop: a pivot there carrying the bell parts.
	var loop := _root.get_node_or_null("bell_loop") as Node3D
	if not BELL:
		for n in ["bell", "bell_clapper", "bell_loop"]:
			var part := _root.get_node_or_null(n)
			if part != null:
				_root.remove_child(part); part.queue_free()
	elif loop != null:
		_bell = Node3D.new(); _bell.name = "bell_pivot"
		_root.add_child(_bell); _bell.position = loop.position
		for n in ["bell", "bell_clapper", "bell_loop"]:
			var part := _root.get_node_or_null(n) as Node3D
			if part == null: continue
			var keep := part.global_transform
			_root.remove_child(part); _bell.add_child(part); part.global_transform = keep
	_rest.clear(); _fitted = false
	for part in _root.get_children():
		if part is Node3D: _rest[part] = (part as Node3D).transform
	_last_pos = Vector3.INF
	return true


## Over her coat the strap goes a size up and the bottles, loops and bell sit that much further out.
func _fit() -> void:
	_fitted = over_coat
	for part: Node3D in _rest:
		if not is_instance_valid(part): continue
		var rest: Transform3D = _rest[part]
		if not over_coat:
			part.transform = rest; continue
		var n := String(part.name)
		if n == "belt":
			part.transform = Transform3D(Basis.from_scale(Vector3(COAT_GIRTH, COAT_GIRTH, 1.0)), Vector3(0.0, COAT_CENTRE * (1.0 - COAT_GIRTH), 0.0)) * rest
		elif n.contains("_L"):
			part.transform = Transform3D(Basis.IDENTITY, Vector3(-COAT_OUT, 0.0, 0.0)) * rest
		elif n.contains("_R") or n == "bell_pivot":
			part.transform = Transform3D(Basis.IDENTITY, Vector3(COAT_OUT, 0.0, 0.0)) * rest


## The bell swings with her movement; on a delivery it jingles every so many steps.
func _move(delta: float) -> void:
	var at := _attach.global_position
	var v := Vector3.ZERO
	if _last_pos.is_finite() and delta > 0.0: v = (at - _last_pos) / delta
	var acc := ((v - _last_v) / delta).limit_length(30.0) if _last_pos.is_finite() and delta > 0.0 else Vector3.ZERO
	var step := Vector2(v.x, v.z).length() * delta if _last_pos.is_finite() else 0.0
	_last_pos = at; _last_v = v
	if _bell != null:
		var basis := _attach.global_basis.orthonormalized()
		var local_acc := basis.inverse() * acc
		# Lags behind her: forward/back about X, side to side about Z.
		var push := Vector2(local_acc.z, -local_acc.x) * 0.03 + Vector2(0, absf(local_acc.y) * 0.004 * signf(sin(Time.get_ticks_msec() * 0.01)))
		_bell_v += (push * BELL_STIFF - _bell_a * BELL_STIFF - _bell_v * BELL_DAMP) * delta
		_bell_a = (_bell_a + _bell_v * delta).limit_length(BELL_SWING)
		_bell.rotation = Vector3(_bell_a.x, 0.0, _bell_a.y)
	if not BELL or not _delivering or _rings.is_empty(): return
	_walked += step
	if _walked >= JINGLE_STEP:
		_walked = 0.0
		_jingle()


func _jingle() -> void:
	if not is_instance_valid(_audio):
		_audio = AudioStreamPlayer3D.new(); _audio.name = "MilkyWayBell"
		_audio.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		_audio.unit_size = 2.0; _audio.max_distance = 16.0
		add_child(_audio)
	_audio.stream = _rings[randi() % _rings.size()]
	_audio.pitch_scale = randf_range(0.96, 1.04)
	_audio.volume_db = randf_range(-16.0, -12.0)
	_audio.global_position = _attach.global_position
	_audio.play()


func detach() -> void:
	if is_instance_valid(_attach): _attach.queue_free()
