extends Node
## Milky Way's milk round: a bottle of her artisan milk each for up to ROUND random adult ponies
## (any adult, the Mane 6 included; never a filly, colt or a non-pony like Spike; nopony twice),
## one after another, out of the bottles she carries (milking.gd STOCK leaves 2 for Anon to buy).
## visit.gd starts one when she arrives in town on a visit day (from the station platform). The
## Debug tab's "Summon delivery" starts one at any time a few metres from Anon. She says who the first is for, trots to each pony and hands a bottle
## over (a generated line and a world event both of them remember). The round ends after ROUND
## ponies, or when she is out of bottles or ponies; then she goes to change (uniform.gd).

const ID := "milky_way"
const OWNER := "errand:milky_way_delivery"   # a navigator owner that knocks, chats and schedules leave alone
const REACH := 1.6                           # metres from the recipient that counts as arrived
const GIVE_UP := 180.0                       # seconds before a pony she can't reach is skipped
const PAUSE := 6.0                           # seconds she stays with a pony after handing over
const WAIT_SAY := 45.0                       # at most this long for her hand-over line when Anon is in earshot (a chat may be in the way)
const AFTER_SAY := 4.0                       # room for the pony's thanks
const HEAR := 18.0                           # metres: the game speaks generated lines only this near Anon
const ROUND := 6                             # ponies in one round
const MILK := "food:milky-way-milk"
const RETRY := 3.0                           # re-aim at a recipient who moved, this often

var host: Node                               # main.gd
var _her: Node3D
var _nav: Node
var _to: Node3D
var _to_id := ""
var _to_name := ""
var _previous := {}
var _started := 0.0
var _aim := 0.0
var _handed := false
var _handed_at := 0.0
var _spoken_at := -1.0                       # when her hand-over line finished; -1 not yet
var _left := 0                               # ponies still to visit, this one included
var _visited: Array[String] = []
var _delivered: Array[String] = []           # names she has handed a bottle to this round
var _round_line := ""                        # the round line now in her persona
var _round_warned := false
var _load := 0                               # bottles she set out with on her belt this round
var _missed := false                         # the pony just left behind couldn't be reached
## The line of her persona (ai/milky_way.md) that says where her round stands. Her chat AI only
## knows the round from this: without it she answers "who's next?" from old talk.
const ROUND_DEFAULT := "- Right now you are not on a milk round."


func active() -> bool:
	return is_instance_valid(_to) and is_instance_valid(_her)


## Starts a round. `where_she_is` (a visit day's round, visit.gd): from where she stands, the
## station platform she arrived on. Otherwise (the Debug button): she appears near Anon.
## Returns a short note.
func summon(where_she_is := false) -> String:
	if active(): return "Already delivering to %s" % _to_name
	var her: Node3D = host.her() if host != null else null
	if her == null: return "She isn't in the world"
	if (her.has_method("is_held") and her.is_held()) or her.get("sleeping") == true: return "She's busy"
	var nav: Node = her.get_node_or_null("Navigator")
	var game: Node = Mods.game
	if nav == null or not is_instance_valid(game): return "Not in a world"
	if _stock() <= 0: return "She has no bottles left today"
	_visited.clear(); _delivered.clear()
	var pick := _pick_recipient(her)
	if pick.is_empty(): return "Nopony to deliver to"
	_left = mini(ROUND, _stock())
	_load = _left
	var eye := _player_point(game)
	if not where_she_is and eye.is_finite():
		# Appear a few metres ahead of Anon, on the ground, facing him.
		var ahead := _player_forward(game); ahead.y = 0.0
		ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
		var spot: Vector3 = nav.command_support(eye + ahead * 3.0)
		if spot.is_finite():
			her.global_position = spot + Vector3.UP * 0.05
			var face := eye - spot; face.y = 0.0
			if face.length() > 0.1: her.look_at(her.global_position + face, Vector3.UP, true)
	# Back on the job: if she was walking off to change, that errand hands the navigator back first.
	var uniform: Node = host.get_node_or_null("Uniform")
	if uniform != null and uniform.has_method("end_change"): uniform.call("end_change")
	_her = her; _nav = nav; _to = pick.node; _to_id = pick.id; _to_name = pick.name
	_previous = {"owner": str(nav.get("command_owner")), "wander": nav.get("wander_enabled")}
	nav.set("command_owner", OWNER)
	if nav.get("wander_enabled") != null: nav.set("wander_enabled", false)
	if her.has_method("request_posture"): her.request_posture("stand")
	_started = _now(); _aim = 0.0; _handed = false
	_say("You've just arrived on your milk round: %d bottles of your artisan milk to deliver around town, the first for %s. Tell Anon so in a line, warmly, then you'll head off." % [_left, _to_name], "announce")
	_tell_round()
	print("[milky_way] delivery: summoned, %d to deliver, first for %s (%s)" % [_left, _to_name, _to_id])
	set_process(true)
	return "%d deliveries, first to %s" % [_left, _to_name]


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if not active():
		_finish("lost"); return
	if _handed:
		# With the pony: her line may have to wait for a chat to end (the game speaks one at a time).
		var waited := _now() - _handed_at
		var eye := _player_point(Mods.game) if is_instance_valid(Mods.game) else Vector3.INF
		var near := eye.is_finite() and eye.distance_to(_her.global_position) <= HEAR
		var done := waited >= PAUSE and _now() - _spoken_at >= AFTER_SAY if _spoken_at >= 0.0 else waited >= (WAIT_SAY if near else PAUSE)
		if done: _next()
		return
	if _now() - _started > GIVE_UP:
		print("[milky_way] delivery: couldn't reach %s, skipped" % _to_name)
		_handed = true; _handed_at = _now(); _missed = true; _next(); return
	var gap := _her.global_position.distance_to(_to.global_position)
	if gap <= REACH:
		_hand_over(); return
	# Out on a delivery she stays on her hooves (her belt would clip a sit or lie).
	if _her.has_method("resting_hold") and bool(_her.call("resting_hold")) and _her.has_method("request_posture"):
		_her.call("request_posture", "stand")
	# Give the announcement a moment, then trot over; re-aim now and then (the recipient may move).
	if _now() - _started < 2.5: return
	_aim -= delta
	if _aim <= 0.0:
		_aim = RETRY
		var toward := _her.global_position - _to.global_position; toward.y = 0.0
		var goal: Vector3 = _to.global_position + (toward.normalized() if toward.length() > 0.1 else Vector3.BACK) * (REACH * 0.7)
		goal = _nav.command_support(goal)
		if goal.is_finite(): _nav.command_destination(goal, "trot")


func _hand_over() -> void:
	_handed = true; _handed_at = _now(); _spoken_at = -1.0
	var face := _to.global_position - _her.global_position; face.y = 0.0
	if face.length() > 0.1 and _nav.get("face_point") != null: _nav.set("face_point", _to.global_position)
	# Her line, then (once she has spoken it) the recipient's thanks: a short exchange.
	var to_id := _to_id; var to := _to
	var thanks := func() -> void:
		if to_id == _to_id and _handed: _spoken_at = _now()
		if is_instance_valid(to):
			_say("Milky Way has just handed you a bottle of her artisan milk, a delivery for you. Thank her in a short, natural line to her.", "thanks", to_id, to)
	_say("You've reached %s with their delivery. Hand them their bottle of Milky Way's Artisan Milk with a short, friendly line to them (a smile, maybe a word about it being fresh this morning)." % _to_name, "hand_over", ID, _her, thanks, WAIT_SAY)
	var game: Node = Mods.game
	# The bottle is theirs now (the game's belongings: they may keep it or hand it on).
	var mech: Node = game.get("mechanics") if is_instance_valid(game) else null
	var belongings: Node = mech.get("belongings") if mech != null else null
	# Out of her own stock (her belt shows one fewer).
	if belongings != null and belongings.has_method("take"): belongings.call("take", ID, MILK)
	if belongings != null and belongings.has_method("add"): belongings.add(_to_id, MILK, ID)
	if mech != null and mech.has_method("invalidate"): mech.call("invalidate", ID)
	if is_instance_valid(game) and game.get("world_context") != null and game.world_context.has_method("record"):
		game.world_context.record("delivery", "Milky Way delivered a bottle of her artisan milk to %s." % _to_name, [ID, _to_id], [ID, _to_id])
	_delivered.append(_to_name)
	_tell_round()
	print("[milky_way] delivery: handed to %s" % _to_name)


## On to the next pony of the round, or done.
func _next() -> void:
	if not active() or not _handed: return
	_visited.append(_to_id)
	_left -= 1
	if is_instance_valid(_nav) and _nav.get("face_point") != null: _nav.set("face_point", Vector3.INF)
	var was := _to_name
	var pick := _pick_recipient(_her) if _left > 0 and _stock() > 0 else {}
	if pick.is_empty():
		print("[milky_way] delivery: round done (%d delivered, %d not reached)" % [_delivered.size(), _visited.size() - _delivered.size()])
		_finish("delivered"); return
	_to = pick.node; _to_id = pick.id; _to_name = pick.name
	_started = _now() - 2.5; _aim = 0.0; _handed = false
	_tell_round()
	var lead := ("You couldn't get to %s, so they go without today" if _missed else "You're done with %s on your milk round") % was
	_missed = false
	_say("%s. Next is a bottle for %s (%d still to deliver). Say who you're off to next in one short line as you set off." % [lead, _to_name, _left], "next")
	print("[milky_way] delivery: next, bottle for %s (%s), %d to go" % [_to_name, _to_id, _left])


func _stock() -> int:
	var milking: Variant = host.get("milking") if host != null else null
	return int(milking.call("stock")) if milking is Node and (milking as Node).has_method("stock") else 0


## Back to her own day: the navigator owner and wandering she had before.
func _finish(why: String) -> void:
	set_process(false)
	if is_instance_valid(_nav):
		if str(_nav.get("command_owner")) == OWNER: _nav.set("command_owner", str(_previous.get("owner", "")))
		if _previous.get("wander") != null: _nav.set("wander_enabled", _previous.wander)
		if _nav.get("face_point") != null: _nav.set("face_point", Vector3.INF)
	if why != "delivered": print("[milky_way] delivery: %s (%s)" % [why, _to_name])
	_to = null; _to_id = ""; _handed = false; _left = 0
	_tell_round()


## Bottles still on her belt: what she set out with, less those handed over (belt.gd). A bottle
## for a pony she couldn't reach stays on it.
func carried() -> int:
	return maxi(_load - _delivered.size(), 0)


## Keeps the round line of her persona true: who is next, who has had theirs, how many are left.
func _tell_round() -> void:
	var director: Node = Mods.game.get("director") if is_instance_valid(Mods.game) else null
	if director == null or not director.get("characters") is Dictionary: return
	var row: Variant = (director.characters as Dictionary).get(ID)
	if not row is Dictionary: return
	var want := ROUND_DEFAULT
	if active():
		var done := "nopony yet" if _delivered.is_empty() else ", ".join(_delivered)
		if _handed:
			want = "- Right now you are on your milk round and have just handed %s their bottle. Delivered so far: %s. Never say you are delivering to anypony you have already delivered to." % [_to_name, done]
		else:
			want = "- Right now you are on your milk round. Your next delivery, the one you are walking to now, is for %s. Delivered so far: %s. Still to deliver after that: %d. Never say you are delivering to anypony you have already delivered to, and don't go anywhere else until the round is done." % [_to_name, done, maxi(_left - 1, 0)]
	elif not _delivered.is_empty():
		want = "- Right now you are not on a milk round: today's round is finished. You delivered to %s." % ", ".join(_delivered)
	var prompt := str((row as Dictionary).get("prompt", ""))
	if prompt.contains(want): return
	var has := _round_line if not _round_line.is_empty() and prompt.contains(_round_line) else (ROUND_DEFAULT if prompt.contains(ROUND_DEFAULT) else "")
	if has.is_empty():
		if not _round_warned and not prompt.is_empty(): print("[milky_way] delivery: her persona has no round line to update")
		_round_warned = true
		return
	(row as Dictionary)["prompt"] = prompt.replace(has, want)
	_round_line = want


## A random adult pony the director knows, in the world now: not her, not a filly or colt, not a
## non-pony. {id, name, node} or {}.
func _pick_recipient(her: Node3D) -> Dictionary:
	var director: Node = Mods.game.get("director") if is_instance_valid(Mods.game) else null
	if director == null or not director.get("characters") is Dictionary: return {}
	var pool: Array = []
	for id: String in director.characters:
		if id == ID or _visited.has(id): continue
		var row: Dictionary = director.characters[id]
		var node: Variant = row.get("node")
		if not node is Node3D or not is_instance_valid(node) or not (node as Node3D).is_inside_tree(): continue
		var identity: Variant = (node as Node).get("identity")
		if identity == null or not (identity is Resource) or identity.get("filly") == null: continue   # ponies only
		if bool(identity.get("filly")): continue                                                       # never a filly or colt
		if (node as Node).get("sleeping") == true: continue
		if (node as Node3D).global_position.distance_to(her.global_position) > 400.0: continue
		var profile: Dictionary = row.get("profile", {})
		pool.append({"id": id, "name": str(profile.get("name", id)), "node": node})
	return pool[randi() % pool.size()] if not pool.is_empty() else {}


## A generated line for `speaker` (her by default); `finished` runs once it has been spoken.
func _say(intent: String, kind: String, speaker := ID, node: Node = null, finished := Callable(), life := 25.0) -> void:
	var director: Node = Mods.game.get("director") if is_instance_valid(Mods.game) else null
	if director == null or not director.has_method("queue_generated_intent"): return
	var key := "milky_way-delivery:%s:%d" % [kind, Time.get_ticks_msec()]
	var expires := Time.get_ticks_msec() + int(life * 1000.0)
	var who: Node = node if node != null else _her
	var valid := func() -> bool: return Time.get_ticks_msec() < expires and is_instance_valid(who)
	director.queue_generated_intent(speaker, intent + " Speak in your own voice; this is context, never a script.", key, valid, finished, true)


func _player_point(game: Node) -> Vector3:
	var inv: Variant = game.get("inventory")
	var camera: Variant = inv.get("camera") if inv != null else null
	if camera is Camera3D: return (camera as Camera3D).global_position
	var player: Variant = game.get("player")
	return (player as Node3D).global_position if player is Node3D else Vector3.INF


func _player_forward(game: Node) -> Vector3:
	var inv: Variant = game.get("inventory")
	var camera: Variant = inv.get("camera") if inv != null else null
	return -(camera as Camera3D).global_basis.z if camera is Camera3D else Vector3.FORWARD


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
