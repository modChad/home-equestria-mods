extends Control
## Marry that Mare: the dig zones as faint blue circles on the world map and minimap, shown while
## Rarity's gem map is in the briefcase. A zone already dug today is grey.
const C := preload("res://mods/marry_that_mare/common.gd")
var dig: Node

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_dt: float) -> void:
	if is_instance_valid(dig) and dig.has_map: queue_redraw()

func _draw() -> void:
	if not is_instance_valid(dig) or not dig.has_map: return
	var map := get_parent()
	if map == null or not map.has_method("world_to_map"): return
	var zoom := float(map.get("zoom"))
	var font := get_theme_default_font()
	for z: Dictionary in C.ZONES:
		var p: Vector2 = map.world_to_map(z.at)
		var r := maxf(float(z.radius) * zoom, 5.0)
		if not Rect2(Vector2.ZERO, size).grow(r).has_point(p): continue
		var done: bool = dig.dug_today(z.id)
		var col := Color(0.6, 0.62, 0.66) if done else Color(0.35, 0.62, 1.0)
		draw_circle(p, r, Color(col, 0.16))
		draw_arc(p, r, 0, TAU, 48, Color(col, 0.55), 1.5, true)
		if r > 18.0 and font:
			var label: String = z.name + (" (dug today)" if done else "")
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
			draw_string_outline(font, p + Vector2(-w * 0.5, r + 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.6))
			draw_string(font, p + Vector2(-w * 0.5, r + 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.92, 1.0))
