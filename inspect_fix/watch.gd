extends Node
## Inspect Fix (modChad): sits under the inspect panel and keeps its level lines tidy.
## The panel rewrites each line whenever it refreshes, so this checks them while it is open.

## The game joins the line and its dots with six spaces (pony_profile_view.gd _set_level).
const GAP := "      "
const DOTS := "●○"
var _labels: Array[Label] = []
var _again := false


func _ready() -> void:
	var meters: Variant = get_parent().get("meters")
	if not meters is Dictionary: return
	for key: Variant in meters:
		var meter: Variant = meters[key]
		if not meter is Dictionary: continue
		var label := meter.get("detail") as Label
		if label == null: continue
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_labels.append(label)


func _exit_tree() -> void:
	for label: Label in _labels:
		if is_instance_valid(label): label.autowrap_mode = TextServer.AUTOWRAP_OFF


func _process(_delta: float) -> void:
	var panel := get_parent() as Node3D
	if panel == null or not panel.is_visible_in_tree(): return
	var changed := false
	for label: Label in _labels:
		if not is_instance_valid(label) or not label.visible: continue
		var text := label.text
		var at := text.find(GAP)
		if at < 0 or at + GAP.length() >= text.length(): continue
		if not DOTS.contains(text[at + GAP.length()]): continue
		label.text = text.substr(0, at) + "\n" + text.substr(at + GAP.length())
		changed = true
	# The panel is drawn once per change (spatial_menu_panel.gd refresh). Draw again now, and once
	# more next frame when the new lines have their final height.
	if (changed or _again) and panel.has_method("refresh"): panel.call("refresh")
	_again = changed
