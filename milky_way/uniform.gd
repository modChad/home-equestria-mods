extends Node
## Milky Way's delivery uniform: a white milkman's cap (models/cap.scn, on her head bone), the
## same mane tucked under it (models/mane_cap.scn, swapped in for her usual mane mesh) and a white
## coat with a pleated skirt, lilac collar and bowtie (models/coat.scn, skinned to her own body
## bones; nothing is added to her skeleton), and her bottle belt (belt.gd `worn`). On the moment a
## delivery starts (she has just been moved in front of Anon, so she arrives dressed).
## After the round she goes to change: she walks to an empty house nearby (or just away from Anon)
## and the uniform comes off once Anon is over PRIVATE metres away, or she is indoors without him.
## While he tags along she says so, up to NAG_MAX times; after GIVE_UP seconds she changes anyway
## the moment he isn't looking.
## The skirt's hem sways through a small vertex offset added to a copy of her cel shader.

const CAP := "res://mods/milky_way/models/cap.scn"
const COAT := "res://mods/milky_way/models/coat.scn"
const MANE := "res://mods/milky_way/models/mane_cap.scn"
const HEAD_BONE := "mHead"             # on her hair skeleton: the bone her mane rides, so the cap sits as it does
## Her root space as the cap was modelled, to her hair file's space (the same map her mane took:
## widened across, as the game narrows her hair to her skull, and moved to the hair rig's origin).
const CAP_TO_HAIR := Transform3D(Basis(Vector3(1.0869, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3(0, 0.1513, -0.1302))
const COLOURS := {"mw_uniform_white": Color("ffffff"), "mw_uniform_black": Color("5a5a5a"), "mw_visor_stripe": Color("aaaaaa"),
	"mw_bell_gold": Color("ffcc00"), "mw_bell_shine": Color("ffff33"), "mw_uniform_lilac": Color("b4b4e0"), "mw_uniform_line": Color("8a969e")}
const LINE := Color("7d8790")          # the outline on white cloth
const SWAY := true                     # false: the plain cel shader (no hem sway, one-sided skirt)
const SWAY_STIFF := 60.0
const SWAY_DAMP := 6.0
const SWAY_PUSH := 0.25                # metres of lag per m/s² of her acceleration, before the spring
const SWAY_MAX := 0.05
const FAR := 60.0                      # beyond this Anon doesn't count as watching
const ID := "milky_way"
const CHANGE_OWNER := "errand:milky_way_change"   # navigator owner while she walks off to change
const PRIVATE := 20.0                  # metres from Anon that counts as private
const NAG_FIRST := 30.0                # seconds after the round before she first mentions it
const NAG_EVERY := 60.0
const NAG_MAX := 3
const GIVE_UP := 240.0                 # seconds: after this she changes as soon as he isn't looking
const HOUSE_RANGE := 200.0             # metres: how far she'll walk to an empty house
const WALK_OFF := 40.0                 # metres away from Anon when there is no house to use
const RE_AIM := 3.0
const NAGS := [
	"You've finished your milk round and want to slip off somewhere private to change out of your delivery uniform, but Anon is still tagging along. Tell him, in your dry way, that you're off to get changed and don't need an escort.",
	"You're still in your delivery uniform because Anon keeps following you while you try to go and change. Tell him again, more pointedly, that getting changed is not a spectator event and he can wait somewhere else.",
	"Anon is STILL following you while you're trying to go and change out of your uniform. You've asked twice. Properly put out now: tell him plainly to give you some space, last time you're asking.",
]

var host: Node                         # main.gd
var delivery: Node
var belt: Node
var _her: Node3D
var _on := false
var _cap: BoneAttachment3D
var _coat: MeshInstance3D
var _mane: MeshInstance3D
var _mane_was := {}
var _sway_mats: Array[ShaderMaterial] = []
var _shaders := {}
var _white: ImageTexture
var _last_pos := Vector3.INF
var _last_v := Vector3.ZERO
var _sway := Vector3.ZERO
var _sway_v := Vector3.ZERO
var _stride := 0.0
var _changing := false
var _done_at := 0.0
var _nags := 0
var _next_nag := 0.0
var _house: Node3D
var _goal := Vector3.INF
var _aim := 0.0
var _nav: Node
var _previous := {}


func _physics_process(delta: float) -> void:
	var her: Node3D = host.her() if host != null else null
	if _on and (her == null or her != _her or not is_instance_valid(_her)):
		_take_off()
	if her == null: return
	var want := delivery != null and bool(delivery.active())
	if want:
		if _changing: end_change()
		if not _on: _put_on(her)
	elif _on:
		if not _changing: _start_change(her)
		_change(her, delta)
	if _on:
		_hair(her)
		_move(her, delta)


## Anon can see where she is (in view and near enough); walls aren't checked.
func _watched(her: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var at := her.global_position + Vector3.UP * 0.7
	if cam.global_position.distance_to(at) > FAR: return false
	return cam.is_position_in_frustum(at)


## The round is over: head for somewhere private.
func _start_change(her: Node3D) -> void:
	_changing = true
	_done_at = _now(); _nags = 0; _next_nag = _done_at + NAG_FIRST; _aim = 0.0
	_house = _empty_house(her)
	_goal = _house.call("center") if _house != null else Vector3.INF
	_nav = her.get_node_or_null("Navigator")
	if _nav != null:
		_previous = {"owner": str(_nav.get("command_owner")), "wander": _nav.get("wander_enabled")}
		_nav.set("command_owner", CHANGE_OWNER)
		if _nav.get("wander_enabled") != null: _nav.set("wander_enabled", false)
	print("[milky_way] uniform: off to change (%s)" % (str(_house.call("label")) if _house != null and _house.has_method("label") else "no empty house, walking off"))


func _change(her: Node3D, delta: float) -> void:
	var anon := _anon()
	var gap := anon.distance_to(her.global_position) if anon.is_finite() else INF
	var indoors := is_instance_valid(_house) and bool(_house.call("contains", her.global_position)) \
			and not (anon.is_finite() and bool(_house.call("contains", anon)))
	if gap > PRIVATE or indoors or (_now() - _done_at > GIVE_UP and not _watched(her)):
		_take_off()
		return
	if _nags < NAG_MAX and _now() >= _next_nag:
		if delivery != null and delivery.has_method("_say"): delivery.call("_say", NAGS[_nags], "change%d" % _nags, ID, her)
		print("[milky_way] uniform: asked Anon for space (%d of %d)" % [_nags + 1, NAG_MAX])
		_nags += 1; _next_nag = _now() + NAG_EVERY
	# Keep walking there. A chat with Anon, one of her AI's own moves or a grab may stop her or take
	# her navigator: she waits it out, then takes the errand back and carries on.
	_aim -= delta
	if _aim > 0.0 or not is_instance_valid(_nav): return
	_aim = RE_AIM
	if (her.has_method("is_held") and her.is_held()) or her.get("sleeping") == true: return
	var director: Node = Mods.game.get("director") if is_instance_valid(Mods.game) else null
	if director != null and director.has_method("engaged") and bool(director.call("engaged", ID)): return
	if her.has_method("is_speaking") and bool(her.call("is_speaking")): return
	var owner := str(_nav.get("command_owner"))
	if owner != CHANGE_OWNER:
		if not (owner.is_empty() or owner == "rest_after_command" or owner == str(_previous.get("owner", "")) or owner.begins_with("life:") or owner.begins_with("social:")): return
		_nav.set("command_owner", CHANGE_OWNER)
		if _nav.get("wander_enabled") != null: _nav.set("wander_enabled", false)
		print("[milky_way] uniform: back to walking off to change")
	var goal := _goal
	if not is_instance_valid(_house):
		# No house: straight away from Anon.
		var away := her.global_position - anon if anon.is_finite() else Vector3.FORWARD
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		goal = _nav.command_support((anon if anon.is_finite() else her.global_position) + away * WALK_OFF)
	if goal.is_finite() and her.global_position.distance_to(goal) > 1.0: _nav.command_destination(goal, "walk")


## Hands her back to her own day. Also called by delivery.gd when a new round starts.
func end_change() -> void:
	if is_instance_valid(_nav) and str(_nav.get("command_owner")) == CHANGE_OWNER:
		_nav.set("command_owner", str(_previous.get("owner", "")))
		if _previous.get("wander") != null: _nav.set("wander_enabled", _previous.wander)
	_changing = false; _house = null; _goal = Vector3.INF; _nav = null; _previous = {}


## The nearest house within HOUSE_RANGE that nopony sleeps in (or only she does), with nopony and
## no Anon inside right now. null when there is none.
func _empty_house(her: Node3D) -> Node3D:
	var anon := _anon()
	var director: Node = Mods.game.get("director") if is_instance_valid(Mods.game) else null
	var others: Array[Vector3] = []
	if director != null and director.get("characters") is Dictionary:
		for id: String in director.characters:
			if id == ID: continue
			var node: Variant = (director.characters[id] as Dictionary).get("node")
			if node is Node3D and is_instance_valid(node) and (node as Node3D).is_inside_tree(): others.append((node as Node3D).global_position)
	var best: Node3D = null
	var best_d := HOUSE_RANGE
	for house: Node in get_tree().get_nodes_in_group("house_interiors"):
		if not house is Node3D or not house.has_method("contains") or not house.has_method("center"): continue
		var sleepers: Variant = house.get("_sleepers")
		if not sleepers is Array: continue
		if not (sleepers as Array).is_empty() and (sleepers as Array) != [ID]: continue
		if anon.is_finite() and bool(house.call("contains", anon)): continue
		var taken := false
		for at: Vector3 in others:
			if bool(house.call("contains", at)):
				taken = true; break
		if taken: continue
		var d := her.global_position.distance_to(house.call("center"))
		if d < best_d:
			best_d = d; best = house as Node3D
	return best


func _anon() -> Vector3:
	var game: Node = Mods.game
	if not is_instance_valid(game): return Vector3.INF
	var inv: Variant = game.get("inventory")
	var camera: Variant = inv.get("camera") if inv != null else null
	if camera is Camera3D: return (camera as Camera3D).global_position
	var player: Variant = game.get("player")
	return (player as Node3D).global_position if player is Node3D else Vector3.INF


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _put_on(her: Node3D) -> void:
	var sk: Variant = her.get("skeleton")
	if not sk is Skeleton3D: return
	var skeleton := sk as Skeleton3D
	var model: Variant = her.get("_model")
	var body := (model as Node).find_child("MareBody", true, false) as MeshInstance3D if model is Node else null
	if body == null: return
	_her = her
	var src: Material = body.get_active_material(0)
	_wear_cap(her, src)
	_wear_coat(skeleton, body, src)
	_wear_mane(her)
	if belt != null:
		belt.set("over_coat", is_instance_valid(_coat))
		belt.set("worn", true)
	_on = true
	_last_pos = Vector3.INF; _sway = Vector3.ZERO; _sway_v = Vector3.ZERO
	print("[milky_way] uniform: on (cap %s, coat %s, mane %s)" % [is_instance_valid(_cap), is_instance_valid(_coat), is_instance_valid(_mane)])


func _take_off() -> void:
	end_change()
	_hair_restore(_her)
	if is_instance_valid(_cap): _cap.queue_free()
	if is_instance_valid(_coat): _coat.queue_free()
	if is_instance_valid(_mane) and not _mane_was.is_empty():
		_mane.mesh = _mane_was.mesh
		_mane.skin = _mane_was.skin
		for i in (_mane_was.overrides as Array).size():
			if i < _mane.get_surface_override_material_count(): _mane.set_surface_override_material(i, _mane_was.overrides[i])
	_cap = null; _coat = null; _mane = null; _mane_was = {}
	_sway_mats.clear()
	if is_instance_valid(belt):
		belt.set("over_coat", false)
		belt.set("worn", false)
	if _on: print("[milky_way] uniform: off")
	_on = false; _her = null


func _wear_cap(her: Node3D, src: Material) -> void:
	var ps := load(CAP) as PackedScene
	var hair_sk: Variant = her.get("hair_skeleton")
	if ps == null or not hair_sk is Skeleton3D: return
	var skeleton := hair_sk as Skeleton3D
	var bone := skeleton.find_bone(HEAD_BONE)
	if bone < 0: return
	_cap = BoneAttachment3D.new()
	_cap.name = "MilkyWayCap"
	_cap.bone_name = HEAD_BONE
	skeleton.add_child(_cap)
	var root := ps.instantiate() as Node3D
	_cap.add_child(root)
	root.transform = skeleton.get_bone_global_rest(bone).affine_inverse() * CAP_TO_HAIR
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dress(mi, src, false)


func _wear_coat(skeleton: Skeleton3D, body: MeshInstance3D, src: Material) -> void:
	var ps := load(COAT) as PackedScene
	if ps == null: return
	var made := ps.instantiate()
	var from := made.find_children("*", "MeshInstance3D", true, false)
	var bones := made.find_children("*", "Skeleton3D", true, false)
	if from.is_empty() or bones.is_empty() or (from[0] as MeshInstance3D).skin == null:
		made.free(); return
	var skin := _named_skin((from[0] as MeshInstance3D).skin, bones[0] as Skeleton3D, skeleton)
	_coat = MeshInstance3D.new()
	_coat.name = "MilkyWayCoat"
	_coat.mesh = (from[0] as MeshInstance3D).mesh
	made.free()
	if skin == null:
		_coat.free(); _coat = null; return
	# Beside her body mesh and placed as it is, so the same bones carry both the same way.
	body.get_parent().add_child(_coat)
	_coat.transform = body.transform
	_coat.skin = skin
	_coat.skeleton = _coat.get_path_to(skeleton)
	_coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coat.extra_cull_margin = 0.3
	_dress(_coat, src, true)


## Her mane tucked under the cap: the same node, another mesh on the same hair bones.
func _wear_mane(her: Node3D) -> void:
	var hair: Variant = her.get("hair")
	var hair_sk: Variant = her.get("hair_skeleton")
	var identity: Variant = her.get("identity")
	var ps := load(MANE) as PackedScene
	if not hair is Node or not hair_sk is Skeleton3D or identity == null or ps == null: return
	var mane := (hair as Node).find_child(str((identity as Object).get("hair_prefix")) + "DevkitMane", true, false) as MeshInstance3D
	if mane == null or mane.mesh == null: return
	var made := ps.instantiate()
	var from := made.find_children("*", "MeshInstance3D", true, false)
	var bones := made.find_children("*", "Skeleton3D", true, false)
	if from.is_empty() or bones.is_empty() or (from[0] as MeshInstance3D).skin == null:
		made.free(); return
	var skin := _named_skin((from[0] as MeshInstance3D).skin, bones[0] as Skeleton3D, hair_sk as Skeleton3D)
	var mesh := (from[0] as MeshInstance3D).mesh
	made.free()
	if skin == null or mesh == null: return
	var overrides: Array = []
	var shown: Array = []
	for i in mane.get_surface_override_material_count():
		overrides.append(mane.get_surface_override_material(i))
		shown.append(mane.get_active_material(i))
	_mane = mane
	_mane_was = {"mesh": mane.mesh, "skin": mane.skin, "overrides": overrides}
	mane.mesh = mesh
	mane.skin = skin
	# Keep the look her mane wore (the game's cel material with her stripes).
	if not shown.is_empty() and mane.get_surface_override_material_count() > 0:
		mane.set_surface_override_material(0, shown[0])


## Up close the game draws all her hair as one merged mesh and hides the rig meshes, so the swapped
## mane would never show. While she's dressed and near, that merged mesh is hidden and her rig mane
## and tail show in its place; further off the game's own far hair is left alone.
func _hair(her: Node3D) -> void:
	var sk: Variant = her.get("hair_skeleton")
	if not sk is Skeleton3D: return
	var near: bool = her.visible and not (her.get("sim_tier") != null and int(her.get("sim_tier")) > 1) and her.get("_hair_lod") != true
	if not near:
		_hair_restore(her); return
	for mi: Node in (sk as Skeleton3D).find_children("*", "MeshInstance3D", true, false):
		var shown := (mi as MeshInstance3D).visible
		if mi.has_meta(&"near_mesh"):
			if shown:
				mi.set_meta(&"mw_hid", true); (mi as MeshInstance3D).visible = false
			continue
		var n := String(mi.name)
		if shown or n.ends_with("LOD1") or not (n.contains("DevkitMane") or n.contains("DevkitTail")): continue
		mi.set_meta(&"mw_shown", true); (mi as MeshInstance3D).visible = true


func _hair_restore(her: Variant) -> void:
	var sk: Variant = (her as Object).get("hair_skeleton") if is_instance_valid(her) else null
	if not sk is Skeleton3D: return
	for mi: Node in (sk as Skeleton3D).find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta(&"mw_hid"):
			mi.remove_meta(&"mw_hid"); (mi as MeshInstance3D).visible = true
		if mi.has_meta(&"mw_shown"):
			mi.remove_meta(&"mw_shown"); (mi as MeshInstance3D).visible = false


## A skin that finds its bones by name on `target` (the baked one indexes its own file's skeleton).
func _named_skin(skin: Skin, file_sk: Skeleton3D, target: Skeleton3D) -> Skin:
	var named := Skin.new()
	for i in skin.get_bind_count():
		var bone := String(skin.get_bind_name(i))
		if bone == "":
			var at := skin.get_bind_bone(i)
			if at < 0 or at >= file_sk.get_bone_count(): return null
			bone = file_sk.get_bone_name(at)
		if target.find_bone(bone) < 0:
			push_warning("[milky_way] uniform: her skeleton has no bone '%s'" % bone)
			return null
		named.add_named_bind(bone, skin.get_bind_pose(i))
	return named


## Each surface in the game's cel look, coloured by its material's name.
func _dress(mi: MeshInstance3D, src: Material, cloth: bool) -> void:
	if mi.mesh == null: return
	for s in mi.mesh.get_surface_count():
		var had := mi.mesh.surface_get_material(s)
		var col: Color = COLOURS.get(had.resource_name if had != null else "", Color.WHITE)
		mi.set_surface_override_material(s, _cel(src, col, cloth))


func _cel(src: Material, col: Color, cloth: bool) -> Material:
	if not src is ShaderMaterial:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = col
		if cloth: plain.cull_mode = BaseMaterial3D.CULL_DISABLED
		return plain
	var m := (src as ShaderMaterial).duplicate(true) as ShaderMaterial
	if _white == null: _white = ImageTexture.create_from_image(Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, PackedByteArray([255, 255, 255, 255])))
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("base_texture", _white)
	var shade: Variant = m.get_shader_parameter("shadow_color")
	if shade is Color:
		var dark := col.darkened(0.14)
		m.set_shader_parameter("shadow_color", Color(dark.r, dark.g, dark.b, (shade as Color).a))
	var ink := m.next_pass as ShaderMaterial
	if ink != null:
		var line := LINE if col.get_luminance() > 0.8 else col.darkened(0.45)
		if _has(ink, "outline_color"): ink.set_shader_parameter("outline_color", line)
		else:
			ink.set_shader_parameter("color", line)
			if ink.get_shader_parameter("shadow_color") is Color: ink.set_shader_parameter("shadow_color", line.darkened(0.3))
	if cloth and SWAY:
		for part: ShaderMaterial in [m, ink]:
			if part == null or part.shader == null: continue
			var moved := _swaying(part.shader, part == m)
			if moved != part.shader:
				part.shader = moved
				_sway_mats.append(part)
	return m


func _has(mat: ShaderMaterial, uniform: String) -> bool:
	if mat.shader == null: return false
	for u: Dictionary in mat.shader.get_shader_uniform_list():
		if str(u.get("name")) == uniform: return true
	return false


## A copy of one of the game's shaders with the hem offset added (and both faces drawn for the
## cloth itself). The original comes back when the copy can't be made.
func _swaying(shader: Shader, two_sided: bool) -> Shader:
	var key := "%d|%s" % [shader.get_instance_id(), two_sided]
	if _shaders.has(key): return _shaders[key]
	var out: Shader = shader
	var code := shader.code
	var dir := shader.resource_path.get_base_dir()
	var vertex := code.find("void vertex()")
	var brace := code.find("{", vertex) if vertex >= 0 else -1
	var type := code.find("shader_type spatial;")
	if brace >= 0 and type >= 0 and dir != "":
		code = code.insert(brace + 1, "\n\tVERTEX += (inverse(MODEL_MATRIX) * vec4(mw_sway, 0.0)).xyz * UV2.x * UV2.x;")
		var head := "\nuniform vec3 mw_sway = vec3(0.0);"
		if two_sided: head = "\nrender_mode cull_disabled;" + head
		code = code.insert(type + "shader_type spatial;".length(), head)
		# The copy has no folder of its own: includes written relative to the original's.
		var fixed := ""
		for line in code.split("\n"):
			var t := line.strip_edges()
			if t.begins_with("#include \"") and not t.begins_with("#include \"res://"):
				line = "#include \"%s/%s" % [dir, t.substr(10)]
			fixed += line + "\n"
		var made := Shader.new()
		made.code = fixed
		var ok := false
		for u: Dictionary in made.get_shader_uniform_list():
			if str(u.get("name")) == "mw_sway": ok = true
		if ok: out = made
		else: push_warning("[milky_way] uniform: no sway copy of %s" % shader.resource_path)
	_shaders[key] = out
	return out


## The hem lags behind her changes of speed and springs back; a small flutter with her stride.
func _move(her: Node3D, delta: float) -> void:
	if _sway_mats.is_empty() or delta <= 0.0: return
	var at := her.global_position
	var v := (at - _last_pos) / delta if _last_pos.is_finite() else Vector3.ZERO
	var acc := ((v - _last_v) / delta).limit_length(20.0) if _last_pos.is_finite() else Vector3.ZERO
	_last_pos = at; _last_v = v
	_sway_v += (-acc * SWAY_PUSH * SWAY_STIFF - _sway * SWAY_STIFF - _sway_v * SWAY_DAMP) * delta
	_sway = (_sway + _sway_v * delta).limit_length(SWAY_MAX)
	var speed := Vector2(v.x, v.z).length()
	var pace := clampf(speed / 1.5, 0.0, 1.0)
	_stride = fmod(_stride + delta * TAU * 2.6 * pace, TAU)
	var flutter := her.global_basis.x.normalized() * sin(_stride) * 0.008 * pace + Vector3.UP * absf(sin(_stride)) * 0.004 * pace
	var total := _sway + flutter
	for m in _sway_mats:
		if is_instance_valid(m): m.set_shader_parameter("mw_sway", total)


func detach() -> void:
	_take_off()
