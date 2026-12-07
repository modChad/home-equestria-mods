extends Node
## Marry that Mare: the wedding's own spoken lines (guest remarks, cheers, reception chatter) in the
## game's own overhead words (wedding_overhead.gd), always over the speaker's head, never at the
## bottom caption. Several lines from one pony stack: the newest on top, older ones pushed down
## beneath it; each goes after a while (as the game's words do).
const WORDS := preload("res://mods/marry_that_mare/wedding_overhead.gd")
const MAX_LINES := 3
const GAP := 0.02          ## m between stacked lines (before distance growth)

var actor: Node3D
var _lines: Array = []     ## [{node, until}], newest first

static func for_pony(host: Node, pony: Node3D) -> Node:
	for c: Node in host.get_children():
		if c.get_script() == load("res://mods/marry_that_mare/wedding_lines.gd") and c.get("actor") == pony: return c
	var n: Node = load("res://mods/marry_that_mare/wedding_lines.gd").new()
	n.name = "MTMLines"; n.set("actor", pony)
	host.add_child(n)
	return n

func push(text: String) -> void:
	if not is_instance_valid(actor): return
	var w: Node3D = WORDS.new()
	add_child(w)
	w.set("text", text)
	w.call("show_for", actor, get_viewport().get_camera_3d())
	_lines.push_front({"node": w, "until": Time.get_ticks_msec() / 1000.0 + 6.0 + text.length() * 0.04})
	while _lines.size() > MAX_LINES:
		var old: Dictionary = _lines.pop_back()
		if is_instance_valid(old.node): old.node.queue_free()

func _process(_dt: float) -> void:
	if not is_instance_valid(actor): queue_free(); return
	var now := Time.get_ticks_msec() / 1000.0
	for i in range(_lines.size() - 1, -1, -1):
		var row: Dictionary = _lines[i]
		if now >= float(row.until) or not is_instance_valid(row.node):
			if is_instance_valid(row.node): row.node.queue_free()
			_lines.remove_at(i)
	# the oldest just over her head, each newer one above it
	var lift := 0.0
	for i in range(_lines.size() - 1, -1, -1):
		var w: Node3D = _lines[i].node
		w.set("lift", lift)
		lift += float(w.call("line_height")) + GAP
