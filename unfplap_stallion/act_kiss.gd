extends RefCounted
## The mounted kiss helper. No mount calls start() (F is a nuzzle, or the bed's own kiss), so only tick() and stop()
## run. start() would have unfplap's own act kiss module (her act's context.kiss) start the game's own kiss: the game's
## friendship and romance rules deciding whether she kisses back, her forelegs planted, her kiss pose over the act's
## pose, unfplap counting it as its own kiss, her lips aimed at the game camera's mouth point.

var active := false
## The last start: "kissing", or why not ("refused" by the game's rules, "busy", "no kiss module").
var last := ""
var starts := 0
var _kiss: Object


func start(session: Object) -> bool:
	stop()
	var context: Variant = session.get("context") if session != null else null
	var kiss: Variant = (context as Object).get("kiss") if context is Object else null
	if not (kiss is Object) or not (kiss as Object).has_method("start"):
		last = "no kiss module"
		return false
	_kiss = kiss
	if bool(_kiss.call("active")):
		last = "busy"
		return false
	starts += 1
	# Her head to her right of his, so the two heads interlock as the act's own kiss pins them, rather than her
	# skull being kept clear of his.
	if not bool(_kiss.call("start", 1.0)):
		last = "refused"
		return false
	active = true
	last = "kissing"
	return true


## Whether the game still has the kiss running (it can end it itself).
func tick() -> void:
	if active and (_kiss == null or not bool(_kiss.call("active"))):
		active = false


func stop() -> void:
	if active and _kiss != null:
		_kiss.call("stop")
	active = false
