extends Node
## Lively Manes and Tails' `tail` command for the game's debug console (the ` console and Settings > Debug's
## command line), to see any motion straight away:
##   tail list                 every motion, and what it's for
##   tail <motion>             plays it on the pony you're looking at
##   tail <motion> <pony>      plays it on that pony ("tail lash applejack")
##   tail all [pony]           plays every motion on her in turn, 1 s apart
##   tail stop [pony]          stops what she's doing (and a `tail all`)
##   tail perf [seconds]       measures what Lively Manes and Tails costs a frame (default 10 s)
##   tail off / tail on        stops every tail at once / lets them move again (not saved)
##   tail seat lay|curl|off    how her tail rests when she sits or lies (saved, as in Settings)
##   mane info [pony]          her hair chains (manes and tail tip) and whether they're on
##   mane on / mane off        hair chains for everyone (saved, as in Settings)
##   mane reset [pony]         starts her hair springs again from her pose
##   mane show on / mane show off   pink dots at each chain joint (mane hide = off)
##   mane tune mane|tail <stiffness> <drag> <gravity>   tries spring values live (not saved)
## Forced motions play whatever her mood or posture; the floor and body guards still apply.
## Every pony's tail (not the princesses': Flowing Manes); manes for those in chains.gd PONIES.
##
## Hooks the console the way Idle Life Debug does: a few frames after the console's input line
## appears it takes over whatever answers the line (the console, or mods that hooked it first) and
## passes on every command that isn't `tail`; likewise Settings > Debug's command runner.

const CONSOLE := "res://world/debug/command_console.gd"
const MOTIONS := preload("res://mods/lively_manes_and_tails/motions.gd")
const HELP := "tail list | tail <motion> [pony] | tail all [pony] | tail stop [pony] — play a Lively Manes and Tails motion on the pony you're looking at (or a named one)\ntail perf [seconds] — measure what Lively Manes and Tails costs | tail off / tail on — stop all tails / let them move (not saved) | tail seat lay|curl|off — her tail when sitting or lying\nmane info|reset [pony] | mane on|off | mane show on|off | mane tune mane|tail <stiffness> <drag> <gravity> — hair chains (manes and tail tips)"
## `mane tune`: what each value is called and how far it may go.
const TUNE := {
	"mane": [["Stiffness", Vector2(0.05, 10.0)], ["Damping", Vector2(0.05, 10.0)], ["Air", Vector2(0.0, 5.0)]],
	"tail": [["Stiffness", Vector2(0.0, 10.0)], ["Drag", Vector2(0.0, 1.0)], ["Gravity", Vector2(-5.0, 5.0)]],
}
const AFTER := 10
const LOOK_RANGE := 25.0
const LOOK_ANGLE := 12.0
const RUN_GAP := 1.0
## The order `tail all` plays them in.
const ORDER := ["sway", "wag", "swish_slow", "swish_quick", "lash", "surprise", "excited", "tuck", "tip_flick", "trot", "gallop", "hook", "twitch"]

var mod: Node
var _runs: Dictionary = {}
var _run_count := 0
var _hooked: Dictionary = {}


func _ready() -> void:
	Mods.on_node(CONSOLE, _attach)


func _exit_tree() -> void:
	for console: Variant in _hooked.keys(): _detach(console)


func _attach(console: Node) -> void:
	if _hooked.has(console): return
	for i in 240:
		if not is_instance_valid(console) or not console.is_inside_tree(): return
		if console.get("field") is LineEdit: break
		await get_tree().process_frame
	for i in AFTER: await get_tree().process_frame
	if not is_instance_valid(console) or _hooked.has(console): return
	var field: Variant = console.get("field")
	if not field is LineEdit or not console.has_method("_write"): return
	# The console's own handlers, with their connection flags (deferred, one-shot…), so they run as
	# they would have and go back as they were (2026-12-21, security review finding 2).
	var before: Array[Dictionary] = []
	for c: Dictionary in (field as LineEdit).text_submitted.get_connections():
		before.append({"callable": c.callable, "flags": int(c.flags)})
	if before.is_empty(): return
	for c: Dictionary in before: (field as LineEdit).text_submitted.disconnect(c.callable)
	var ours := _submit.bind(console)
	(field as LineEdit).text_submitted.connect(ours)
	var row := {"field": field, "before": before, "ours": ours}
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		var was: Variant = settings.get("debug_console")
		if was != null:
			var proxy := Proxy.new()
			proxy.debug = self; proxy.console = console; proxy.before = was; proxy.name = "LivelyManesAndTailsConsole"
			add_child(proxy)
			settings.set("debug_console", proxy)
			row.proxy = proxy
			row.settings_before = was
	_hooked[console] = row
	console.tree_exiting.connect(_detach.bind(console), CONNECT_ONE_SHOT)
	print("[lively_manes_and_tails] console ready: tail added")


func _detach(console: Variant) -> void:
	var row: Dictionary = _hooked.get(console, {})
	_hooked.erase(console)
	if row.is_empty(): return
	var field: Variant = row.get("field")
	if is_instance_valid(field) and (field as LineEdit).text_submitted.is_connected(row.ours):
		(field as LineEdit).text_submitted.disconnect(row.ours)
		for c: Dictionary in row.before:
			var callable: Callable = c.callable
			if callable.is_valid() and not (field as LineEdit).text_submitted.is_connected(callable):
				(field as LineEdit).text_submitted.connect(callable, int(c.flags))
	var settings := get_node_or_null("/root/Settings")
	if settings != null and row.has("proxy") and settings.get("debug_console") == row.proxy:
		var back: Variant = row.get("settings_before")
		settings.set("debug_console", back if is_instance_valid(back) else null)
	if is_instance_valid(row.get("proxy")): (row.proxy as Node).queue_free()


func _submit(line: String, console: Node) -> void:
	var row: Dictionary = _hooked.get(console, {})
	if not ours(line):
		_pass_on(line, row)
		return
	# `help` is everyone's: the console's own handlers answer it as always (the game's, and other
	# mods'), then this mod's lines go under theirs (2026-12-30, security review of 2.1.0, finding 1).
	if _word(line) == "help" and _pass_on(line, row):
		for i in 2: await get_tree().process_frame   # deferred handlers first
		if is_instance_valid(console): console.call("_write", HELP)
		return
	if not is_instance_valid(console): return
	var field: LineEdit = console.get("field")
	field.clear()
	console.call("_write", "> " + line.strip_edges())
	var reply: String = await run(console, line)
	if not reply.is_empty(): console.call("_write", reply)
	if console.get("visible") == true: field.grab_focus()


## Gives the line to the handlers that were on the console before; false when none are left.
func _pass_on(line: String, row: Dictionary) -> bool:
	var spent: Array[Dictionary] = []
	var any := false
	for c: Dictionary in row.get("before", []):
		var callable: Callable = c.callable
		if not callable.is_valid(): continue
		any = true
		if int(c.flags) & CONNECT_DEFERRED: callable.call_deferred(line)
		else: callable.call(line)
		if int(c.flags) & CONNECT_ONE_SHOT: spent.append(c)
	# A one-shot handler is used up, as Godot would have disconnected it.
	for c: Dictionary in spent: (row.before as Array).erase(c)
	return any


static func _word(line: String) -> String:
	return line.strip_edges().get_slice(" ", 0).to_lower()


func ours(line: String) -> bool:
	var word := _word(line)
	return word == "tail" or word == "mane" or word == "help"


func run(console: Node, line: String) -> String:
	var parts := line.strip_edges().split(" ", false)
	if parts.is_empty(): return ""
	if parts[0].to_lower() == "help":
		var theirs := ""
		var row: Dictionary = _hooked.get(console, {})
		var before: Variant = row.get("settings_before")
		if before != null and is_instance_valid(before) and before.has_method("execute"): theirs = str(await before.call("execute", line))
		return (theirs + "\n" if not theirs.is_empty() else "") + HELP
	if not is_instance_valid(mod): return "Lively Manes and Tails isn't running."
	if parts[0].to_lower() == "mane": return _mane(console, parts)
	if parts.size() < 2 or parts[1].to_lower() == "list":
		var lines: Array = []
		for name: String in ORDER: lines.append("  %s — %s" % [name, MOTIONS.MOTIONS[name][2]])
		return "Motions:\n" + "\n".join(lines) + "\n" + HELP
	var what := parts[1].to_lower()
	if what == "off":
		mod.call("set_paused", true)
		_runs.clear()
		return "Lively Manes and Tails off: every tail is the game's own until `tail on` (or a restart)."
	if what == "on":
		mod.call("set_paused", false)
		return "Lively Manes and Tails on."
	if what == "seat":
		var mode := parts[2].to_lower() if parts.size() > 2 else ""
		if not mode in ["lay", "curl", "off"]: return "tail seat lay | curl | off (now: %s)" % str(mod.get("config").get("seated"))
		mod.call("set_setting", "seated", mode)
		return {"lay": "Sitting and lying: tail laid out behind her.", "curl": "Sitting and lying: tail laid out and curled round to one side.", "off": "Sitting and lying: tail left as the game has it."}[mode]
	if what == "perf":
		var seconds := clampf(parts[2].to_float(), 2.0, 120.0) if parts.size() > 2 and parts[2].is_valid_float() else 10.0
		if bool(mod.get("paused")): return "Lively Manes and Tails is off (`tail on` first)."
		mod.call("perf_start", seconds)
		_say(console, "Measuring Lively Manes and Tails for %d s... (try `tail all <pony>` or walk with the ponies meanwhile)" % int(seconds))
		while not bool(mod.call("perf_done")):
			await get_tree().create_timer(0.25).timeout
			if not is_instance_valid(mod): return ""
		return str(mod.call("perf_report"))
	if bool(mod.get("paused")) and what != "list": return "Lively Manes and Tails is off (`tail on` to turn it back on)."
	var who := " ".join(parts.slice(2)).strip_edges()
	var pony := _pony(console, who) if not who.is_empty() else _looked_at()
	if pony == null:
		return ("No pony called \"%s\" in the world." % who) if not who.is_empty() else "No pony in front of you: look at one, or name her (tail %s applejack)." % what
	var name := _name(pony)
	if not bool(mod.call("tracked", pony)): return "%s's tail isn't Lively Manes and Tails' (the princesses' belong to Flowing Manes)." % name
	if not pony in (mod.call("ponies") as Array): return "%s's tail isn't ready yet." % name
	if what == "stop":
		var was := _runs.has(pony)
		_runs.erase(pony)
		mod.call("stop", pony)
		return "Stopped %s's tail%s." % [name, " and her tail all" if was else ""]
	_runs.erase(pony)
	if what == "all":
		_run_count += 1
		_runs[pony] = _run_count
		_run_all(console, pony, _run_count)
		return "%s: playing all %d motions, %d s apart (tail stop to end)." % [name, ORDER.size(), int(RUN_GAP)]
	if not MOTIONS.MOTIONS.has(what): return "No motion called \"%s\". Motions: %s" % [what, ", ".join(ORDER)]
	if bool(mod.call("force", pony, what)): return "%s: %s.%s" % [name, what, _state_note(pony)]
	return "%s's tail can't be moved right now (not built yet, or a game update changed it)." % name


func _mane(console: Node, parts: PackedStringArray) -> String:
	var chains: Variant = mod.get("chains")
	if chains == null or not is_instance_valid(chains): return "Hair chains aren't running."
	var what := parts[1].to_lower() if parts.size() > 1 else "info"
	match what:
		"on", "off":
			mod.call("set_setting", "manes", what == "on")
			return "Hair chains %s." % what
		"tune":
			if parts.size() < 6 or not parts[2].to_lower() in ["mane", "tail"]: return "mane tune mane <stiffness> <damping> <air> (scales, 1 1 1 = as built) | mane tune tail <stiffness> <drag> <gravity> (Fluttershy's tip: 1.2 0.4 0)"
			# Numbers only, and within what the springs take (2026-12-30, security review of 2.1.0, finding 3).
			var ranges: Array = TUNE[parts[2].to_lower()]
			for i in 3:
				var given := parts[3 + i]
				var span: Vector2 = ranges[i][1]
				if not given.is_valid_float() or given.to_float() < span.x or given.to_float() > span.y:
					return "%s must be a number from %s to %s (got \"%s\"). Nothing changed." % [ranges[i][0], snappedf(span.x, 0.01), snappedf(span.y, 0.01), given]
			var n: int = chains.call("tune", parts[2].to_lower(), parts[3].to_float(), parts[4].to_float(), parts[5].to_float())
			return "%d %s spring(s) set to stiffness %s, drag %s, gravity %s (until a restart)." % [n, parts[2].to_lower(), parts[3], parts[4], parts[5]]
		"show", "hide":
			# mane show [on|off] (user, 2026-12-08); mane hide still works.
			var on := what == "show"
			if what == "show" and parts.size() > 2:
				var arg := parts[2].to_lower()
				if arg in ["off", "hide", "0", "false", "no"]: on = false
				elif not arg in ["on", "1", "true", "yes"]: return "mane show on | mane show off"
			chains.call("set_show", on)
			return "Pink joint dots %s." % ("on" if on else "off")
	var who := " ".join(parts.slice(2)).strip_edges()
	var pony := _pony(console, who) if not who.is_empty() else _looked_at()
	if pony == null: return "No pony in front of you: look at one, or name her (mane %s fluttershy)." % what
	if what == "reset":
		chains.call("reset", pony)
		return "%s: hair springs started again." % _name(pony)
	return "%s: %s" % [_name(pony), str(chains.call("info", pony))]


func _state_note(pony: Node3D) -> String:
	match int(mod.call("state", pony)):
		0: return " (She's busy or far away, so she wouldn't do it by herself now.)"
		1: return " (She's resting, so by herself she'd only sway a little.)"
	return ""


func _run_all(console: Node, pony: Node3D, run_id: int) -> void:
	var name := _name(pony)
	for i in ORDER.size():
		if not _running(pony, run_id): return
		var what: String = ORDER[i]
		if not bool(mod.call("force", pony, what)):
			_say(console, "%s: %s couldn't play, stopped." % [name, what])
			_runs.erase(pony)
			return
		_say(console, "%s: %s (%d/%d)." % [name, what, i + 1, ORDER.size()])
		await get_tree().create_timer(float(MOTIONS.MOTIONS[what][0]) + RUN_GAP).timeout
	if not _running(pony, run_id): return
	_runs.erase(pony)
	_say(console, "%s: tail all done." % name)


func _running(pony: Variant, run_id: int) -> bool:
	if not is_instance_valid(pony) or not is_instance_valid(mod): _runs.erase(pony); return false
	return int(_runs.get(pony, -1)) == run_id


func _say(console: Node, text: String) -> void:
	if is_instance_valid(console) and console.has_method("_write"): console.call("_write", text)
	print("[lively_manes_and_tails] ", text)


func _ponies() -> Array:
	var game: Variant = Mods.game
	var mares: Variant = game.get("mares") if is_instance_valid(game) else null
	return mares if mares is Array else []


func _pony(console: Node, who: String) -> Node3D:
	var id := str(console.call("resolve_pony", who)) if console.has_method("resolve_pony") else who.to_lower()
	for actor: Variant in _ponies():
		if is_instance_valid(actor) and actor is Node3D and actor.get("identity") != null and str(actor.identity.id) == id: return actor
	return null


## The pony nearest the middle of your view, within LOOK_ANGLE degrees and LOOK_RANGE metres.
func _looked_at() -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return null
	var eye := cam.global_position
	var ahead := -cam.global_basis.z.normalized()
	var best: Node3D = null
	var best_angle := LOOK_ANGLE
	for actor: Variant in _ponies():
		if not is_instance_valid(actor) or not actor is Node3D: continue
		var to := (actor as Node3D).global_position + Vector3.UP * 0.6 - eye
		if to.length() > LOOK_RANGE: continue
		var angle := rad_to_deg(ahead.angle_to(to))
		if angle < best_angle: best_angle = angle; best = actor
	return best


func _name(pony: Node) -> String:
	var identity: Variant = pony.get("identity")
	return str(identity.get("display_name")) if identity != null else str(pony.name)


## Settings > Debug's command line runs commands through Settings.debug_console: this stands in
## there, answering `tail` and handing everything else to whatever stood there before.
class Proxy extends Node:
	var debug: Node
	var console: Node
	var before: Variant
	func _get(property: StringName) -> Variant:
		if is_instance_valid(before) and property != &"script": return before.get(property)
		return null
	func execute(text: String) -> String:
		if not is_instance_valid(console): return "Open a world first: commands act on it."
		if debug.call("ours", text):
			var reply: String = await debug.call("run", console, text)
			return reply
		return str(await before.call("execute", text)) if is_instance_valid(before) and before.has_method("execute") else ""
