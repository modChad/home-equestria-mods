extends CanvasLayer
## Marry that Mare: reading Rarity's gem map. Hold it and click: the parchment fills the screen
## with a "you are here" marker and today's dug zones crossed out. Click, E or Esc closes it.
## The player's controls are locked while it's open (as the Angler's Log does).
const C := preload("res://mods/marry_that_mare/common.gd")
const TEXTURE := "res://mods/marry_that_mare/models/items_gem_map.png"
## The texture's own layout (tools/_mtm_lab/gem_map.py): 840 x 600, world x -150..2700, z -350..450.
const TEX_SIZE := Vector2(840, 600)
var dig: Node
var _view: Control
var _paper: TextureRect
var _marks: Control
var _locked := false
var _prev_mouse := Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	layer = 80
	add_to_group("interaction_hint_sources")
	_view = Control.new(); _view.set_anchors_preset(Control.PRESET_FULL_RECT); _view.visible = false
	_view.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(_view)
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.set_anchors_preset(Control.PRESET_FULL_RECT); _view.add_child(dim)
	_paper = TextureRect.new(); _paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; _paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.offset_left = 60; _paper.offset_right = -60; _paper.offset_top = 50; _paper.offset_bottom = -70
	if ResourceLoader.exists(TEXTURE): _paper.texture = load(TEXTURE)
	_view.add_child(_paper)
	_marks = Control.new(); _marks.set_anchors_preset(Control.PRESET_FULL_RECT); _marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks); _paper.add_child(_marks)
	var hint := Label.new(); hint.text = "Click, E or Esc · Put the map away"
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); hint.position.y -= 50; hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20); hint.size.x = 600; hint.position.x = -300; _view.add_child(hint)

func is_open() -> bool: return _view.visible

func held_item() -> Node3D:
	var b := C.briefcase(get_tree())
	if b == null or not b.get("held") is Dictionary: return null
	for side: String in b.held:
		var item: Variant = b.held[side]
		if is_instance_valid(item) and str((item as Node).get_meta("item_id", "")) in [C.GEM_MAP, C.GEM_MAP.trim_prefix("food:")]: return item
	return null

## The game's prompt line while the map is in hand.
func interaction_hint() -> Dictionary:
	if is_open(): return {}
	var item := held_item()
	if item == null: return {}
	return {"target": item, "text": "Click · Read Rarity's gem map", "point": item.global_position + Vector3.UP * 0.12}

func open() -> void:
	if is_open(): return
	_view.visible = true
	_prev_mouse = Input.mouse_mode; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var body: Variant = C.briefcase(get_tree()).get("player_body") if C.briefcase(get_tree()) else null
	if is_instance_valid(body) and "controls_locked" in body and not body.controls_locked:
		body.controls_locked = true; _locked = true
	_marks.queue_redraw()

func close() -> void:
	if not is_open(): return
	_view.visible = false
	Input.mouse_mode = _prev_mouse
	var body: Variant = C.briefcase(get_tree()).get("player_body") if C.briefcase(get_tree()) else null
	if _locked and is_instance_valid(body) and "controls_locked" in body: body.controls_locked = false
	_locked = false

func _input(e: InputEvent) -> void:
	if not is_open(): return
	var close_it: bool = (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_E])
	if close_it: close(); get_viewport().set_input_as_handled()

func _process(_dt: float) -> void:
	if is_open():
		if held_item() == null: close()
		else: _marks.queue_redraw()

## Texture pixel for a world point.
static func tex_point(x: float, z: float) -> Vector2:
	return Vector2(60.0 + (x + 150.0) / 2850.0 * (TEX_SIZE.x - 120.0), 70.0 + (z + 350.0) / 800.0 * (TEX_SIZE.y - 140.0))

func _draw_marks() -> void:
	# Where the texture sits inside the TextureRect (kept aspect, centred).
	var box := _paper.size
	var s := minf(box.x / TEX_SIZE.x, box.y / TEX_SIZE.y)
	var origin := (box - TEX_SIZE * s) * 0.5
	var ink := Color(0.36, 0.2, 0.12)
	for z: Dictionary in C.ZONES:
		if not dig.dug_today(z.id): continue
		var p := origin + tex_point(z.at.x, z.at.y) * s
		var r := 14.0 * s
		_marks.draw_line(p + Vector2(-r, -r), p + Vector2(r, r), Color(0.75, 0.1, 0.1, 0.9), 3.0 * s + 1.0)
		_marks.draw_line(p + Vector2(-r, r), p + Vector2(r, -r), Color(0.75, 0.1, 0.1, 0.9), 3.0 * s + 1.0)
	var at := C.player_position(get_tree())
	if at == Vector3.INF: return
	var me := origin + tex_point(at.x, at.z) * s
	me = me.clamp(origin + Vector2(10, 10) * s, origin + (TEX_SIZE - Vector2(10, 10)) * s)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)
	_marks.draw_circle(me, (9.0 + 3.0 * pulse) * s, Color(0.85, 0.15, 0.3, 0.35))
	_marks.draw_circle(me, 6.0 * s, Color(0.85, 0.15, 0.3))
	var font := _marks.get_theme_default_font()
	if font: _marks.draw_string_outline(font, me + Vector2(10, -10) * s, "you are here", HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * s), 4, Color(0.95, 0.9, 0.75))
	if font: _marks.draw_string(font, me + Vector2(10, -10) * s, "you are here", HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * s), ink)
