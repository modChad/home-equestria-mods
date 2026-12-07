extends Node
## Marry that Mare: gem digging. With Rarity's shovel in hand, the dig zones show on the map as
## faint blue circles and each undug zone nearby shows 2-3 glints on the ground. Click a glint
## (the game's "use") to dig: dirt flies, then a gem or a rock pops out to pick up.
## Six glints per zone, three digs per zone per in-game day (one per glint); the glints move every day.
const C := preload("res://mods/marry_that_mare/common.gd")
const OVERLAY := preload("res://mods/marry_that_mare/map_overlay.gd")
const READER := preload("res://mods/marry_that_mare/map_reader.gd")
const MAP_VIEW := "res://world/ui/world_map_view.gd"
const SPAWN_RANGE := 140.0   ## m: glints exist for zones this close to the player
const REACH := 1.4           ## m: a click this close to a glint digs it
const WATER_LAYER := 1 << 15
const GLINTS := 6           ## per zone
const DIGS := 3             ## digs per zone per day
const SEEN_M := 90.0        ## m: glints are drawn this far
var _toast_tween: Tween
var holding := false   ## shovel in hand
var has_map := false   ## gem map in the briefcase or in hand
var reader: CanvasLayer
var _watch: Node
var glints: Dictionary = {}  ## zone id -> Array[Node3D]
var toast: Label
var _clock := 0.0
var _digging := false
var _overlays: Array = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("mtm_dig")   # ext/hand_feeding.gd finds the message line here
	Mods.add_use_provider(C.MOD, _use, 50)
	Mods.on_node(_is_map, _adopt_map)
	var layer := CanvasLayer.new(); layer.layer = 90; add_child(layer)
	toast = Label.new(); toast.add_theme_font_size_override("font_size", 24)
	toast.add_theme_color_override("font_color", Color(1, 1, 1)); toast.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.2))
	toast.add_theme_constant_override("outline_size", 6)
	# Full screen width near the top (clear of the game's subtitles), centred and wrapped.
	toast.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	toast.anchor_top = 0.0; toast.anchor_bottom = 0.0; toast.offset_top = 70; toast.offset_bottom = 150
	toast.offset_left = 80; toast.offset_right = -80
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; toast.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.modulate.a = 0.0
	layer.add_child(toast)
	reader = READER.new(); reader.dig = self; reader.name = "GemMapReader"; add_child(reader)
	# Left clicks are read at the end of the root, so they arrive before the game's own handling
	# of whatever is in hand (the fishing mod's pattern).
	_watch = Node.new(); _watch.name = "MarryThatMareInput"
	var script := GDScript.new()
	script.source_code = "extends Node\nvar mod: Node\nfunc _input(e: InputEvent) -> void:\n\tif is_instance_valid(mod): mod.on_input(e)\n"
	script.reload(); _watch.set_script(script); _watch.set("mod", self)
	get_tree().root.add_child.call_deferred(_watch)

func _exit_tree() -> void:
	Mods.remove_use_provider(_use)
	for o: Node in _overlays:
		if is_instance_valid(o): o.queue_free()
	_clear_glints()
	if is_instance_valid(_watch): _watch.queue_free()

func say(text: String) -> void:
	print("[marry_that_mare] ", text)
	toast.text = text
	if _toast_tween != null and _toast_tween.is_valid(): _toast_tween.kill()
	var tw := create_tween(); _toast_tween = tw; toast.modulate.a = 1.0
	tw.tween_interval(3.5); tw.tween_property(toast, "modulate:a", 0.0, 0.8)

## Today's digs in a zone: the glint numbers dug ([] on a new day; an old save's day number = all).
func dug_spots(zone_id: String) -> Array:
	var row: Variant = (C.state().get("dug", {}) as Dictionary).get(zone_id)
	if row is Dictionary and int(row.get("day", -1)) == C.today(): return row.get("spots", [])
	if (row is int or row is float) and int(row) == C.today(): return range(GLINTS)
	return []

func dug_today(zone_id: String) -> bool:
	return dug_spots(zone_id).size() >= DIGS

func _process(dt: float) -> void:
	_clock -= dt
	if _clock > 0.0: return
	_clock = 0.25
	var now := C.holding(get_tree(), C.SHOVEL)
	var map_now := C.count(get_tree(), C.GEM_MAP) > 0 or C.holding(get_tree(), C.GEM_MAP)
	if now != holding or map_now != has_map:
		holding = now; has_map = map_now
		for o: Node in _overlays:
			if is_instance_valid(o): o.queue_redraw()
	if not holding: _clear_glints(); return
	var at := C.player_position(get_tree())
	if at == Vector3.INF: return
	for z: Dictionary in C.ZONES:
		var near := Vector2(at.x, at.z).distance_to(z.at) < SPAWN_RANGE + float(z.radius)
		if near and not dug_today(z.id) and not glints.has(z.id): _spawn_glints(z)
		elif (not near or dug_today(z.id)) and glints.has(z.id): _drop_glints(z.id)

## --- glints ------------------------------------------------------------------------------------
func _spawn_glints(z: Dictionary) -> void:
	var spots: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = hash("%s:%d" % [z.id, C.today()])
	var tries := 0
	while spots.size() < GLINTS and tries < 120:
		tries += 1
		var a := rng.randf() * TAU; var r := sqrt(rng.randf()) * float(z.radius) * 0.9
		var p := _ground(z.at + Vector2(cos(a), sin(a)) * r)
		if p != Vector3.INF: spots.append(p)
	var list: Array = []
	var done := dug_spots(z.id)
	for i in spots.size():
		if i in done: continue
		var g := _glint(); add_child(g); g.global_position = spots[i] + Vector3.UP * 0.06
		g.set_meta("spot", i); list.append(g)
	glints[z.id] = list

func _drop_glints(id: String) -> void:
	for g: Node in glints.get(id, []):
		if is_instance_valid(g): g.queue_free()
	glints.erase(id)

func _clear_glints() -> void:
	for id: String in glints.keys(): _drop_glints(id)

## Dry, gentle, open ground at (x, z), or INF.
func _ground(xz: Vector2) -> Vector3:
	var y := NAN
	if is_instance_valid(WorldTerrain.instance): y = WorldTerrain.instance.height_at(Vector3(xz.x, 0, xz.y))
	var space := get_viewport().world_3d.direct_space_state if get_viewport() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, (y if not is_nan(y) else 0.0) + 60.0, xz.y), Vector3(xz.x, (y if not is_nan(y) else 0.0) - 60.0, xz.y))
		q.collide_with_areas = true; q.hit_back_faces = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.collider
			if col is CollisionObject3D and ((col as CollisionObject3D).collision_layer & WATER_LAYER): return Vector3.INF
			if col is Area3D: return Vector3.INF
			if not is_nan(y) and hit.position.y > y + 0.4: return Vector3.INF   # a roof, a fence, a rock: not ground
			if is_nan(y): y = hit.position.y
			if (hit.normal as Vector3).y < 0.85: return Vector3.INF          # too steep
	if is_nan(y): return Vector3.INF
	return Vector3(xz.x, y, xz.y)

func _glint() -> Node3D:
	var root := Node3D.new(); root.name = "MTMGlint"
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.32, 0.32); mi.mesh = q
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_texture = _star_texture(); m.albedo_color = Color(0.75, 0.9, 1.0)
	m.no_depth_test = false; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN_M; root.add_child(mi)
	# sparkles: little stars that wink in and out around it
	var sp := CPUParticles3D.new(); sp.amount = 6; sp.lifetime = 1.1; sp.randomness = 0.6
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; sp.emission_sphere_radius = 0.22
	sp.direction = Vector3.UP; sp.spread = 60.0; sp.initial_velocity_min = 0.05; sp.initial_velocity_max = 0.25; sp.gravity = Vector3.ZERO
	var curve := Curve.new(); curve.add_point(Vector2(0, 0)); curve.add_point(Vector2(0.3, 1)); curve.add_point(Vector2(1, 0)); sp.scale_amount_curve = curve
	var sq := QuadMesh.new(); sq.size = Vector2(0.12, 0.12); sp.mesh = sq
	var sm := m.duplicate() as StandardMaterial3D; sm.albedo_color = Color(1, 1, 1); sp.material_override = sm
	sp.visibility_range_end = SEEN_M * 0.6; root.add_child(sp)
	var tw := root.create_tween().set_loops()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.6, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.6, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(randf() * 1.5)
	return root

static var _star: Texture2D
static func _star_texture() -> Texture2D:
	if _star != null: return _star
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5)
			var cross := maxf(exp(-absf(d.x) * 0.45) * exp(-absf(d.y) * 0.06), exp(-absf(d.y) * 0.45) * exp(-absf(d.x) * 0.06))
			var core := exp(-d.length_squared() / 30.0)
			var a := clampf(cross * 0.9 + core, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_star = ImageTexture.create_from_image(img)
	return _star

## --- digging -----------------------------------------------------------------------------------
func _use(ctx: Dictionary) -> bool:
	if reader.held_item() != null and not reader.is_open(): reader.open(); return true
	var point: Variant = ctx.get("hit_point")
	return point is Vector3 and _try_dig(point)

## Left click (desktop): read the map in hand, or dig where the shovel points.
func on_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT: return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or reader.is_open(): return   # a menu or the map is open
	if reader.held_item() != null:
		reader.open(); get_viewport().set_input_as_handled(); return
	if not C.holding(get_tree(), C.SHOVEL): return
	var b := C.briefcase(get_tree())
	var cam: Variant = b.get("camera") if b != null else null
	if not cam is Camera3D: return
	var from: Vector3 = (cam as Camera3D).global_position
	var to: Vector3 = from - (cam as Camera3D).global_basis.z * 4.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var body: Variant = b.get("player_body")
	if body is CollisionObject3D: q.exclude = [(body as CollisionObject3D).get_rid()]
	var hit := (cam as Camera3D).get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return
	if _try_dig(hit.position): get_viewport().set_input_as_handled()

func _try_dig(point: Vector3) -> bool:
	if _digging or not C.holding(get_tree(), C.SHOVEL): return false
	var zone := _zone_at(point)
	if zone.is_empty(): return false
	if dug_today(zone.id): say("You've dug the %s %d times today: come back tomorrow." % [zone.name, DIGS]); return true
	var best: Node3D = null; var best_d := REACH
	for g: Node3D in glints.get(zone.id, []):
		if not is_instance_valid(g): continue
		var d := (g.global_position - point).length()
		if d < best_d: best = g; best_d = d
	if best == null: say("Nothing here. Look for a glint in the ground."); return true
	_dig(zone, best)
	return true

func _zone_at(p: Vector3) -> Dictionary:
	for z: Dictionary in C.ZONES:
		if Vector2(p.x, p.z).distance_to(z.at) <= float(z.radius) + 2.0: return z
	return {}

func _dig(zone: Dictionary, glint: Node3D) -> void:
	_digging = true
	var at := glint.global_position
	var st := C.state()
	if not st.get("dug") is Dictionary: st["dug"] = {}
	var spots := dug_spots(zone.id).duplicate(); spots.append(int(glint.get_meta("spot", 0)))
	st.dug[zone.id] = {"day": C.today(), "spots": spots}; C.save()
	(glints.get(zone.id, []) as Array).erase(glint); glint.queue_free()
	if dug_today(zone.id): _drop_glints(zone.id)
	_dirt(at)
	_sound()
	await get_tree().create_timer(1.1).timeout
	var id := C.ROCK
	if randf() < float(zone.gem):
		id = C.gem_id("diamond") if randf() < float(zone.diamond) else C.gem_id(C.COMMON_GEMS[randi() % C.COMMON_GEMS.size()])
	var b := C.briefcase(get_tree())
	var body: RigidBody3D = b.spawn_owned_drop(id, Transform3D(Basis(), at + Vector3.UP * 0.15)) if b != null else null
	if body != null:
		body.linear_velocity = Vector3(randf_range(-0.4, 0.4), 2.2, randf_range(-0.4, 0.4))
	elif not C.grant(get_tree(), id):
		say("No room for it in your briefcase!"); _digging = false; return
	var found := str(id).trim_prefix(C.GEM_PREFIX).capitalize()
	say("You found a rock. Maud might like it." if id == C.ROCK else "You found a rough %s!" % found)
	var count: Dictionary = st.get("found", {}); count[id] = int(count.get(id, 0)) + 1; st["found"] = count; C.save()
	_digging = false

func _dirt(at: Vector3) -> void:
	var p := CPUParticles3D.new(); add_child(p); p.global_position = at
	p.one_shot = true; p.amount = 40; p.lifetime = 0.9; p.explosiveness = 0.8
	p.direction = Vector3.UP; p.spread = 35.0; p.initial_velocity_min = 1.5; p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -9.8, 0); p.scale_amount_min = 0.03; p.scale_amount_max = 0.07
	var mesh := BoxMesh.new(); mesh.size = Vector3.ONE; p.mesh = mesh
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.36, 0.25, 0.15); p.material_override = m
	p.emitting = true
	# a small mound of dirt stays a while
	var mound := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.22; s.height = 0.12; mound.mesh = s
	var mm := StandardMaterial3D.new(); mm.albedo_color = Color(0.33, 0.23, 0.14); mm.roughness = 1.0; mound.material_override = mm
	add_child(mound); mound.global_position = at + Vector3.DOWN * 0.03
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	get_tree().create_timer(90.0).timeout.connect(func() -> void: if is_instance_valid(mound): mound.queue_free())

func _sound() -> void:
	var gen := AudioStreamWAV.new(); gen.format = AudioStreamWAV.FORMAT_8_BITS; gen.mix_rate = 22050
	var data := PackedByteArray(); var n := 22050 * 3 / 4
	for i in n:
		var t := float(i) / 22050.0
		var env := 0.0
		for hit in [0.0, 0.32, 0.6]: env += exp(-maxf(t - hit, 0.0) * 22.0) * (1.0 if t >= hit else 0.0)
		data.append(int(clampf((randf() * 2.0 - 1.0) * env * 0.6, -1.0, 1.0) * 127.0) & 0xFF)
	gen.data = data
	var pl := AudioStreamPlayer.new(); pl.stream = gen; pl.volume_db = -6.0; add_child(pl); pl.play()
	pl.finished.connect(pl.queue_free)

## --- map ---------------------------------------------------------------------------------------
func _is_map(n: Node) -> bool:
	return n is Control and n.get_script() != null and (n.get_script() as Script).resource_path == MAP_VIEW

func _adopt_map(map: Node) -> void:
	var o: Control = OVERLAY.new(); o.dig = self; o.name = "MTMDigZones"
	map.add_child(o); _overlays.append(o)
