extends Node
## Milky Way: milking. Consent, her daily supply, soreness. (The hands-on part is in milk_hands.gd.)
##
## Stance: whether she'd agree right now, from her bond with Anon, her trust in him and how full
## she is (stance()). One line of her persona says so and is rewritten when it changes
## (_tell_stance), so her AI answers to match. The Testing switch "Ignore trust" makes it yes.
##   Close Friend+, trust 50+ : yes always.
##   Friend+, trust 30..49    : no unless full (hesitant yes) or sore (yes).
##   Friend, trust under 30   : no unless sore (hesitant yes).
##   Acquaintance             : no.
## Consent, either way, for her remaining bottles for CONSENT_SECONDS:
## - she hands Anon a clean empty bottle (her persona: only when she agrees), seen as one leaving
##   her belongings (_watch_empties); or
## - Anon asks in chat (the director's `transcript`), her next reply (`reply`) reads as a yes
##   (answer_of) and her stance isn't "no".
## When she's sore and would say yes she asks Anon herself, once a day, when he's near.
## Supply: SUPPLY bottles a game day, refilled each morning. A full day without milking makes her
## sore: her AI is told, and she leaks (leak.gd).

const ID := "milky_way"
const SUPPLY := 6
const CONSENT_SECONDS := 900.0
const ASK_WINDOW := 40.0            # seconds her reply may follow Anon's request
const NEED_STAGE := "close_friend"
const NEED_TRUST := 50.0
const SOME_TRUST := 30.0            # a friend she half trusts: yes only when she needs it
const ASK_NEAR := 6.0               # metres: Anon this close when she asks him herself
## The persona line (ai/milky_way.md) that _tell_stance swaps for how she feels right now.
const STANCE_DEFAULT := "- Only agree with somepony you're very close to and trust deeply (a close friend or more). With anypony else, decline kindly; you might blush and say maybe once you know each other better."
const STAGES := ["acquaintance", "friend", "close_friend", "dating", "engaged", "married"]
## Anon asking to milk her: "milk you", "milk your teats", "milking", "can I milk"...
const ASK := "\\b(milk(ing)?\\s+(you|ya|your|her|those|them)|(let|can|could|may|should)\\s+(me|i)\\s+milk|milk(ing)?\\s+time|drain\\s+(you|your)|need(s)?\\s+(milking|to be milked)|want\\s+(me\\s+)?to\\s+milk)"

var host: Node                      # main.gd (config)
var _director: Node
var _asked_at := -1000.0
var _hint := ""                     # last feedback line, for the hint source
var _hint_until := 0.0
var _stance_line := STANCE_DEFAULT  # what her persona holds now
var _stance_warned := false
var _empties := -1                  # clean empty bottles she held at the last look


func _ready() -> void:
	add_to_group("interaction_hint_sources")
	Mods.on_node("res://world/ai/conversation_director.gd", _on_director)


func _on_director(director: Node) -> void:
	_director = director
	if director.has_signal("transcript") and not director.transcript.is_connected(_on_transcript):
		director.transcript.connect(_on_transcript)
	if director.has_signal("reply") and not director.reply.is_connected(_on_reply):
		director.reply.connect(_on_reply)


## A handed bottle should count at once, so her bottles are looked at more often than tick().
var _look := 0.0
func _process(delta: float) -> void:
	_look -= delta
	if _look > 0.0: return
	_look = 0.5
	if Mods.game != null: _watch_empties()


func enabled() -> bool:
	return host != null and bool(host.config.get("milking", true)) and str(host.config.get("anatomy", "a")) != "off"


# --- consent -------------------------------------------------------------------------------

func _on_transcript(text: String) -> void:
	if not enabled(): return
	if RegEx.create_from_string(ASK).search(text.to_lower()) != null:
		_asked_at = _now()


func _on_reply(character_id: String, spoken: String) -> void:
	if character_id != ID or _now() - _asked_at > ASK_WINDOW: return
	_asked_at = -1000.0
	var answer := answer_of(spoken)
	print("[milky_way] milking answer: %s (%s)" % [answer, spoken.left(80)])
	if answer != "yes": return
	if stance() == "no":
		_say("She isn't ready for that yet: she needs to know and trust you more")
		return
	_grant("said yes")


func _grant(how: String) -> void:
	if not enabled() or left() <= 0: return
	var st := _state()
	_refill(st)
	st.consent_until = _unix() + CONSENT_SECONDS
	Mods.save_changed()
	_say("Milky Way agreed: hold an empty milk bottle to her teats (%d left today)" % left())
	print("[milky_way] consent given (%s), %d bottles left today" % [how, left()])


## A clean empty bottle left her belongings: she handed it to Anon, which is her permission.
func _watch_empties() -> void:
	var belongings := _belongings()
	if belongings == null: return
	var have := 0
	for row: Dictionary in belongings.items(ID):
		if str(row.get("id", "")) == EMPTY: have += 1
	if _empties >= 0 and have < _empties: _grant("handed a bottle")
	_empties = have


## 0 acquaintance or less, 1 a friend she barely trusts, 2 a friend she half trusts, 3 close and trusted.
func _tier() -> int:
	if host != null and bool(host.config.get("ignore_trust", false)): return 3
	var bonds := _bonds()
	if bonds == null: return 0
	var r: Dictionary = bonds.record_for(ID)
	var stage := STAGES.find(str(r.get("stage", "acquaintance")))
	var trust := float(r.get("trust", 0.0))
	if stage >= STAGES.find(NEED_STAGE) and trust >= NEED_TRUST: return 3
	if stage >= STAGES.find("friend"): return 2 if trust >= SOME_TRUST else 1
	return 0


## "sore" (over a day unmilked), "full" (not drained yet today), "fine", or "empty" (nothing left today).
func fullness() -> String:
	if left() <= 0: return "empty"
	if sore(): return "sore"
	return "fine" if drained_today() else "full"


## Would she let Anon milk her right now: "yes", "hesitant" (a shy yes) or "no".
func stance() -> String:
	if not enabled(): return "no"
	var tier := _tier()
	var full := fullness()
	if full == "empty": return "no"
	if tier >= 3: return "yes"
	if tier == 2: return "yes" if full == "sore" else ("hesitant" if full == "full" else "no")
	if tier == 1: return "hesitant" if full == "sore" else "no"
	return "no"


func _stance_text() -> String:
	var full := fullness()
	if full == "empty": return "- Right now: you've been milked empty for today, so there's nothing left. If Anon asks to milk you, tell him so kindly; tomorrow, perhaps."
	var feel: String = {"sore": "you're painfully full and sore, and leaking", "full": "you're full and heavy today", "fine": "you're comfortable, not especially full"}[full]
	match stance():
		"yes":
			var line := "- Right now: %s. " % feel
			if _tier() >= 3: line += "You trust Anon deeply, so if he asks to milk you, agree" + (" at once, very grateful." if full == "sore" else (" gladly; it's a relief." if full == "full" else "; you don't mind at all."))
			else: line += "You don't know Anon as well as you'd like, but you need the relief badly: if he asks to milk you, agree, relieved and blushing."
			if full == "sore": line += " If he hasn't offered, you may shyly ask him yourself whether he'd help milk you."
			return line
		"hesitant":
			return "- Right now: %s. You and Anon aren't that close yet, and normally you'd say no, but you need the relief: if he asks to milk you, hesitate and blush, then agree, a little unsure of yourself." % feel
	if _tier() == 0: return "- Right now: %s. You barely know Anon. If he asks to milk you, decline kindly but firmly, flustered%s; that is only for somepony you're close to and trust." % [feel, ", however sore you are" if full == "sore" else ""]
	return "- Right now: %s. You like Anon but don't trust him enough for that yet. If he asks to milk you, decline kindly, blushing; maybe once you know each other better%s." % [feel, "" if full == "fine" else " (you can admit you're full, but you'll manage on your own for now)"]


## Her persona's milking line follows her stance (the director rebuilds her prompt text now and
## then, so this looks for either the file's line or the one last written).
func _tell_stance() -> void:
	if not is_instance_valid(_director) or not _director.get("characters") is Dictionary: return
	var row: Variant = (_director.characters as Dictionary).get(ID)
	if not row is Dictionary: return
	var prompt := str((row as Dictionary).get("prompt", ""))
	var want := _stance_text() if enabled() else STANCE_DEFAULT
	if prompt.contains(want): return
	var has := _stance_line if prompt.contains(_stance_line) else (STANCE_DEFAULT if prompt.contains(STANCE_DEFAULT) else "")
	if has.is_empty():
		if not _stance_warned and not prompt.is_empty(): print("[milky_way] stance: her persona has no milking line to update")
		_stance_warned = true
		return
	(row as Dictionary)["prompt"] = prompt.replace(has, want)
	_stance_line = want
	print("[milky_way] stance: %s (%s, tier %d)" % [stance(), fullness(), _tier()])


## Sore and willing: she asks Anon herself, once a day, when he's close and she isn't being milked.
func _ask_him() -> void:
	if fullness() != "sore" or stance() != "yes" or consented(): return
	var st := _state()
	if int(st.get("asked_day", -1)) == _day(): return
	var her: Node3D = host.her() if host != null else null
	var player: Variant = Mods.game.get("player") if is_instance_valid(Mods.game) else null
	if her == null or not player is Node3D or her.get("sleeping") == true: return
	if (player as Node3D).global_position.distance_to(her.global_position) > ASK_NEAR: return
	st.asked_day = _day(); Mods.save_changed()
	_react("ask", "Your teats are painfully full and sore and Anon is right here. Shyly ask him whether he'd help milk you; if he agrees you'll hand him a clean empty bottle.")
	print("[milky_way] stance: sore, asked Anon to milk her")


## "yes", "no" or "" for her whole reply: the first sentence that clearly says one or the other
## decides. (The game's own agrees() wants the reply to *start* with yes and contain no "sorry" or
## "but" anywhere, so "Oh... Yes, please. I'm sorry, I'm a bit tired, but it would help." failed.)
const SAYS_YES := "^\\W*((oh|um|uh|mm+|well|hmm+|ah|meep)\\W+)*(yes|yeah|yep|okay|ok|sure|alright|all right|of course|please( do)?|go ahead|absolutely|certainly|gladly)\\b|\\b(yes,? please|please do|go ahead|i'?d (like|love) (that|it|you to)|that would (help|be (a|such a)? ?(relief|help))|you may|you can)\\b"
const SAYS_NO := "\\b(no\\b(?!\\s+problem)|not (now|today|right now|yet|here)|i'?d rather (not|you didn'?t)|please don'?t|i can'?t|i don'?t think so|not comfortable|maybe (later|another time|once))"


static func answer_of(spoken: String) -> String:
	var text := spoken.to_lower().replace("’", "'")
	text = RegEx.create_from_string("\\[[^\\]]*\\]").sub(text, "", true)   # emotion tags
	var yes := RegEx.create_from_string(SAYS_YES)
	var no := RegEx.create_from_string(SAYS_NO)
	for sentence in RegEx.create_from_string("[^.!?]+[.!?]*").search_all(text):
		var line := sentence.get_string().strip_edges()
		if line.is_empty(): continue
		if no.search(line) != null: return "no"
		if yes.search(line) != null: return "yes"
	return ""


func bond_ok() -> bool:
	if host != null and bool(host.config.get("ignore_trust", false)): return true
	var bonds := _bonds()
	if bonds == null: return false
	var r: Dictionary = bonds.record_for(ID)
	return STAGES.find(str(r.get("stage", "acquaintance"))) >= STAGES.find(NEED_STAGE) and float(r.get("trust", 0.0)) >= NEED_TRUST


func consented() -> bool:
	return enabled() and _unix() < float(_state().get("consent_until", 0.0)) and left() > 0


# --- her reactions -------------------------------------------------------------------------
## She notices out loud: when Anon starts, once or twice a bottle, when a bottle is full, and when
## she's empty for the day. Each is a generated line (her own words), dropped if stale or she's gone.

const SESSION_GAP := 25.0           # seconds without milking before a new start counts
var _last_squeeze := -1000.0
var _mid_said := -1                 # bottle count the last mid-bottle remark was for

func started() -> void:
	if _now() - _last_squeeze > SESSION_GAP:
		_react("start", "Anon has just started milking you by hand into a bottle, as you agreed. React in a line or two: the first squeeze is a relief after the pressure, and being looked after like this makes you a little shy.")
	_last_squeeze = _now()


func stopped() -> void:
	pass


## Squeeze n (1..8) of the current bottle.
func squeezed(n: int) -> void:
	started()
	var bottle := int(_state().get("milked_today", 0))
	if n == 4 and _mid_said != bottle and randf() < 0.75:
		_mid_said = bottle
		_react("mid", "Anon is still milking you into the bottle, squeeze after squeeze; it's about half full. Say a short, natural remark (how it feels, the rhythm, a gentle tip or a bit of encouragement). Stay warm and modest.")


func _react(kind: String, intent: String) -> void:
	if not is_instance_valid(_director) or not _director.has_method("queue_generated_intent"): return
	var key := "milky_way-milking:%s:%d" % [kind, Time.get_ticks_msec()]
	var expires := Time.get_ticks_msec() + 20000
	var valid := func() -> bool: return Time.get_ticks_msec() < expires and host != null and host.her() != null
	_director.queue_generated_intent(ID, intent + " Speak in your own voice; this is context, never a script. It does not change any items, money or permissions.", key, valid, Callable(), true)


# --- supply and soreness -------------------------------------------------------------------

func left() -> int:
	var st := _state()
	_refill(st)
	return maxi(SUPPLY - int(st.get("milked_today", 0)), 0)


## One bottle filled from teat `lobe` (0 left, 1 right). Relief is told to her AI once a day.
## A bottle from each teat drains her: the leak stops and soreness clears until the evening.
func took_bottle(lobe := -1) -> void:
	var st := _state()
	_refill(st)
	st.milked_today = int(st.get("milked_today", 0)) + 1
	if lobe == 0: st.milked_l = int(st.get("milked_l", 0)) + 1
	elif lobe == 1: st.milked_r = int(st.get("milked_r", 0)) + 1
	var first := int(st.get("last_milked_day", -9)) != _day()
	st.last_milked_day = _day()
	var was_drained := drained_today()
	# A bottle from each teat drains her; so does being milked empty for the day (whichever teat).
	if (int(st.get("milked_l", 0)) >= 1 and int(st.get("milked_r", 0)) >= 1) or left() <= 0:
		st.last_drained_day = _day()
		st.drained_at = _clock()
		st.sore_told_day = -1
	if left() <= 0: st.consent_until = 0.0
	Mods.save_changed()
	if first: _record("Anon milked you into bottles. The pressure is easing; it's such a relief.")
	if drained_today() and not was_drained:
		_record("Anon has milked both your teats: the fullness and the leaking have stopped for now. They'll fill up again by evening.")
	if left() <= 0:
		_record("Anon milked you until you were empty for today. You feel light and comfortable.")
		_say("She's empty for today")
		_react("empty", "Anon has just filled the last bottle: you're milked dry for today. React: you feel light and comfortable again, thank him sincerely, a little bashful about it.")
	else:
		_react("full", "Anon has just filled a whole bottle with your milk (%d more possible today). React briefly, pleased and a touch shy; you might mention there's more if he has another empty bottle." % left())


## Both teats milked (a bottle each) today.
func drained_today() -> bool:
	var st := _state()
	_refill(st)
	return (int(st.get("milked_l", 0)) >= 1 and int(st.get("milked_r", 0)) >= 1) or left() <= 0


## Sore: a whole game day has passed since she was last drained (both teats), or she never was.
func sore() -> bool:
	if not enabled(): return false
	var st := _state()
	return _day() - int(st.get("last_drained_day", _first_day(st))) >= 2


## How much she leaks now: "steady" when sore; "drip" from evening (18:00) unless she was drained
## in the last DRAIN_HOURS game hours; "" otherwise.
const EVENING := 18.0
const DRAIN_HOURS := 6.0
func leak_level() -> String:
	if not enabled(): return ""
	if left() <= 0: return ""          # milked empty for today: nothing left to leak
	if sore(): return "steady"
	var hours := _hours()
	if hours < EVENING: return ""
	var st := _state()
	if st.has("drained_at") and _clock() - float(st.drained_at) < DRAIN_HOURS: return ""
	return "drip"


## Called now and then: her AI hears how full she feels, once a day each (full, then sore).
func tick() -> void:
	_stock_up()
	_tell_stance()
	if enabled() and Mods.game != null: _ask_him()
	if not enabled() or Mods.game == null: return
	var st := _state()
	if sore():
		if int(st.get("sore_told_day", -1)) != _day():
			st.sore_told_day = _day(); Mods.save_changed()
			_record("Your teats are painfully full and sore: nopony has milked both of them for over a day and you're leaking milk as you walk. Mention it if it fits, a little embarrassed.")
	elif not drained_today() and int(st.get("full_told_day", -1)) != _day():
		st.full_told_day = _day(); Mods.save_changed()
		_record("You've felt full and heavy all day: your teats need milking (a bottle from each would do it). You might mention it, a little shyly, if it fits.")
	if leak_level() == "drip" and int(st.get("drip_told_day", -1)) != _day():
		st.drip_told_day = _day(); Mods.save_changed()
		_record("It's evening and you've started to leak a little; you're embarrassed about the drips.")


# --- bottles she carries to sell -------------------------------------------------------------
## Each morning she has at least STOCK bottles of her milk with her (the game's belongings, so its own
## [give] lets her hand one over: Anon pays her 10 bits with the Pay panel, she gives a bottle).
const STOCK := 8                   # 6 for her delivery round (delivery.gd ROUND) and 2 Anon can buy
const MILK := "food:milky-way-milk"
const EMPTY := "food-empty:milky-way-milk"
const EMPTIES := 6                # clean empty bottles she carries to give Anon, each morning


func _belongings() -> Node:
	var game: Node = Mods.game
	var mech: Node = game.get("mechanics") if is_instance_valid(game) else null
	var belongings: Node = mech.get("belongings") if mech != null else null
	return belongings if belongings != null and belongings.has_method("items") else null


func _invalidate() -> void:
	var game: Node = Mods.game
	var mech: Node = game.get("mechanics") if is_instance_valid(game) else null
	if mech != null and mech.has_method("invalidate"): mech.invalidate(ID)


## Bottles of her milk she has to sell now (her belt shows this many while she is in uniform, at most STOCK).
func stock() -> int:
	var belongings := _belongings()
	if belongings == null: return 0
	var have := 0
	for row: Dictionary in belongings.items(ID):
		if str(row.get("id", "")) == MILK: have += 1
	return have


## Anon hands her a full bottle (ext/hand_feeding.gd): into her stock if there's room.
## Returns true when she took it.
func restock() -> bool:
	var belongings := _belongings()
	if belongings == null or stock() >= STOCK: return false
	belongings.add(ID, MILK, "player")
	_invalidate()
	print("[milky_way] stock: Anon restocked a bottle (%d)" % stock())
	_react("restock", "Anon has just handed you back a full bottle of your own milk to sell (you now carry %d). Thank him briefly as you tuck it away with your stock." % stock())
	return true


## Every morning she carries at least STOCK bottles.
func _stock_up() -> void:
	var belongings := _belongings()
	if belongings == null: return
	var st := _state()
	# Clean empty bottles to hand Anon ([give]; her persona says when): topped up each morning.
	if int(st.get("empties_day", -1)) != _day():
		var empties := 0
		for row: Dictionary in belongings.items(ID):
			if str(row.get("id", "")) == EMPTY: empties += 1
		for i in maxi(EMPTIES - empties, 0): belongings.add(ID, EMPTY, "self")
		st.empties_day = _day()
		Mods.save_changed()
		_invalidate()
		_empties = -1
		print("[milky_way] stock: %d empty bottles to hand out today" % maxi(EMPTIES, empties))
	if int(st.get("stock_day", -1)) == _day(): return
	var have := stock()
	for i in maxi(STOCK - have, 0): belongings.add(ID, MILK, "self")
	st.stock_day = _day()
	Mods.save_changed()
	_invalidate()
	print("[milky_way] stock: %d bottles to sell today" % maxi(STOCK, have))


func _refill(st: Dictionary) -> void:
	if int(st.get("supply_day", -1)) != _day():
		st.supply_day = _day(); st.milked_today = 0; st.milked_l = 0; st.milked_r = 0


func _first_day(st: Dictionary) -> int:
	if not st.has("first_day"): st.first_day = _day()
	return int(st.first_day)


# --- helpers -------------------------------------------------------------------------------

func _state() -> Dictionary:
	return Mods.state(ID)


func _bonds() -> Node:
	var game: Node = Mods.game
	if not is_instance_valid(game) or game.get("world_context") == null: return null
	return game.world_context.get("player_bonds")


func _record(text: String) -> void:
	var game: Node = Mods.game
	if not is_instance_valid(game) or game.get("world_context") == null: return
	var context: Node = game.world_context
	if context.has_method("record"): context.call("record", "body", text, [ID], [ID])


func _day() -> int:
	var clock := get_node_or_null("/root/TimeOfDay")
	return int(clock.get("day")) if clock != null else 0


func _hours() -> float:
	var clock := get_node_or_null("/root/TimeOfDay")
	return float(clock.get("hours")) if clock != null else 12.0


## Game time in hours since day 0.
func _clock() -> float:
	return _day() * 24.0 + _hours()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _unix() -> float:
	return Time.get_unix_time_from_system()


func _say(text: String) -> void:
	_hint = text; _hint_until = _now() + 6.0


## The game's hint line: a short feedback note after she answers or runs dry.
func interaction_hint() -> Dictionary:
	if _now() > _hint_until or _hint.is_empty(): return {}
	var her: Node3D = host.her() if host != null else null
	if her == null: return {}
	return {"target": her, "text": _hint, "point": her.global_position + Vector3.UP * 0.5, "outline": null}
