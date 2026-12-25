extends Node
## The mounted act's keys, taken before unfplap's act input shield takes them (the shield, on by default, consumes every
## key but Enter, Esc, T and the F-keys while an act runs; a node last in the tree gets input first): `]` and `[` to
## the parts' build (Stallion Parts' provider), `\` to switch the camera. F, the kiss, stays unfplap's to consume: the
## mount reads its held state, which the shield keeps for its own polled keys. Nothing while a text field has focus.

var mount: Node


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo or mount == null or not bool(mount.get("active")):
		return
	if key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code == KEY_BRACKETRIGHT or code == KEY_BRACKETLEFT:
		mount.call("key_step", 1 if code == KEY_BRACKETRIGHT else -1, key.pressed)
	elif code == KEY_BACKSLASH:
		if key.pressed:
			mount.call("toggle_camera")
	else:
		return
	get_viewport().set_input_as_handled()
