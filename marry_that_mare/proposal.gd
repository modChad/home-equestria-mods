extends Node
## Marry that Mare, step 4: the proposal.
## Holding the heart necklace, Anon crouches (Ctrl) in front of a mare for 2 s: that's kneeling.
## Her AI is told he has knelt with the necklace and is asking her to marry him, and answers in
## character. Anything he types in the next 20 s is just the conversation going on (the game makes
## him stand to type; the kneel still counts).
## - Needs Kindred Soul friendship and Head Over Hooves love (love XP 400) unless the test bypass is
##   on; with the bypass she always says yes.
## - Yes = the game's engagement (player_bonds stage "engaged", from her own step tag, or forced
##   with the bypass): she takes the necklace and wears it from then on; a world event.
## - Backup: if her reply clearly says yes but carried no engagement tag, the mod asks the game for
##   the engagement itself (player_bonds agree); if the game refuses, it's a no.
## - No engagement within 40 s of her answer = not now / no: he keeps the necklace and can ask her
##   again in a week (in-game days).
## - Monogamous: while another mare is dating, engaged to or married to Anon, the proposal is
##   refused and both mares demand he choose one of them (he ends it with one the game's own way).
## - Kneeling while carrying a mare (in his arms) counts as kneeling to her.
## - Already married in the game (not through the mod): adopted the same way, her status left as it
##   is; once a day, when near, she suggests a proper ceremony (booking works as for a fiancée).
## - Already engaged in the game (an older save, or a yes the mod didn't see): the mod adopts her as
##   his fiancée. She takes a necklace he has (hand first, then briefcase) and wears it; without one
##   she brings it up herself (once a day) and takes it when he has one.
## State (Mods.state): fiancee {id, gem ("" = no necklace yet)}, proposal_wait {id: day he may ask again}.
const C := preload("res://mods/marry_that_mare/common.gd")
const NECKLACE := preload("res://mods/marry_that_mare/necklace.gd")
const API := preload("res://mods/marry_that_mare/api.gd")   ## other mods' rings, proposals (api.gd)
const NECKLACE_PREFIX := "food:mtm-necklace-"
const KNEEL_SECONDS := 2.0
const REACH := 4.0   ## m: the mare he kneels to (the game talks within 4 m)
const ANSWER_WAIT := 40.0
const WEEK := 7
const LOVE_HOOVES := 400
const KNEEL := "[Observed situation, not player speech] Anon has gone down on one knee in front of you and is holding out %s. He is asking you to marry him. Answer from what you truly feel for him, in your own voice and manner: yes, not yet, or no. If you say yes, agree to the engagement the way your instructions describe."
const SPOKEN := "*kneels down on one knee in front of you and holds out %s* Will you marry me?"
const YES := "\\b(yes|i will|i do|of course|absolutely|gladly|i'?d love to|i'?d be honou?red|a thousand times)\\b"
const NOT_YES := "\\b(not yet|no\\b|not ready|won'?t|too soon|someday|i need (more )?time)"
const DEMAND := "[Observed situation, not player speech] Anon has just knelt in front of you with a heart necklace and asked you to marry him, but he is still in a relationship with %s. React in your own voice and manner: you won't answer while he's with someone else; demand that he choose one of you. One to three sentences."
const DEMAND_OTHER := "[Observed situation, not player speech] You've just found out Anon knelt and proposed to %s while he's still in a relationship with you. React in your own voice and manner and demand that he choose one of you. One to three sentences."
const FORCED := "[Observed situation, not player speech] Anon has gone down on one knee in front of you and is holding out %s. He is asking you to marry him, and you say yes: answer in your own voice and manner, as happily as fits you."
var dig: Node
var _kneel := 0.0
var _asked_id := ""
var _asked_at := -1.0
var _asked_gem := ""
var _clock := 0.0
var _no_mare := 0.0
var _told_chain := false
var _ctrl_held := 0.0
var _told_ctrl := false
var _told := false
var _interactor: Node   ## player/interactor.gd: `held` is the pony he's carrying
var _hist_mark: Variant = null   ## her last chat entry when he knelt (histories are trimmed)

func _ready() -> void:
	Mods.on_node("res://player/interactor.gd", func(n: Node) -> void: _interactor = n)

func _process(dt: float) -> void:
	_clock -= dt
	if _clock <= 0.0:
		_clock = 2.0; _adopt_engaged(); _keep_necklace_on()
	if _asked_id != "": _await_answer(); return
	var gem := _held_gem()
	var body := _body()
	if gem != "" and body != null and not bool(body.get("crouching")) and Input.is_key_pressed(KEY_CTRL):
		_ctrl_held += dt
		if _ctrl_held > 1.0 and not _told_ctrl:
			_told_ctrl = true
			print("[marry_that_mare] kneel: Ctrl is held but the game isn't crouching (typing %s, controls locked %s)" % [str(body.get("_typing")), str(body.get("controls_locked"))])
	else: _ctrl_held = 0.0; _told_ctrl = false
	if gem == "" and body != null and bool(body.get("crouching")) and C.holding(get_tree(), "food:mtm-chain"):
		if not _told_chain and _mare_in_front() != null:
			_told_chain = true
			dig.say("That's the plain silver chain: Rarity has to set a gem in it first. Propose with the heart necklace.")
		return
	_told_chain = false
	if gem == "" or body == null or not bool(body.get("crouching")):
		_kneel = 0.0; _no_mare = 0.0; _told = false; return
	var mare := _mare_in_front()
	if mare == null:
		_kneel = 0.0
		_no_mare += dt
		if _no_mare > 1.0 and not _told: _told = true; _why_no_mare()
		return
	_no_mare = 0.0
	_kneel += dt
	if _kneel >= KNEEL_SECONDS:
		_kneel = 0.0
		propose(mare, gem)

func _body() -> Node:
	var b := C.briefcase(get_tree())
	var body: Variant = b.get("player_body") if b != null else null
	return body if body is Node and "crouching" in body else null

## The engagement token in his hand: a necklace's gem name, or "@food:..." for another mod's ring.
func _held_gem() -> String:
	for id: String in C.held_ids(get_tree()):
		var full := id if id.begins_with("food:") else "food:" + id
		if full.begins_with(NECKLACE_PREFIX): return full.trim_prefix(NECKLACE_PREFIX)
		if API.rings.has(full): return API.ring_token(full)
	return ""

## What he holds out, for her prompt and the world's memory.
static func _what(token: String, long := true) -> String:
	if token.begins_with("@"):
		var r: Dictionary = API.rings.get(token.trim_prefix("@"), {})
		return str(r.get("description", "a ring"))
	return ("a heart necklace: a heart-cut %s in a silver setting that Rarity made for him" if long else "a %s heart necklace") % token

func _wear(mare: Node3D, token: String) -> void:
	if C.young_node(mare): return
	if token.begins_with("@"): API.wear_ring(mare, token)
	else: NECKLACE.wear(mare, token)

static func _id_of(n: Node) -> String:
	var ident: Variant = n.get("identity")
	if ident is Resource and ident.get("id") != null: return str(ident.get("id")).to_lower()
	return str(n.get_meta("relationship_id", n.name)).to_lower()

func _mare_in_front() -> Node3D:
	var carried: Variant = _interactor.get("held") if is_instance_valid(_interactor) else null
	if carried is Node3D and is_instance_valid(carried) and (carried as Node).is_in_group("ai_characters"):
		var who: Variant = (carried as Node).get("identity")
		if not (who is Resource and (bool(who.get("filly")) or bool(who.get("stallion")))): return carried
	var b := C.briefcase(get_tree())
	var cam: Variant = b.get("camera") if b != null else null
	if not cam is Camera3D: return null
	var eye: Vector3 = (cam as Camera3D).global_position
	var look: Vector3 = -(cam as Camera3D).global_basis.z; look.y = 0.0; look = look.normalized()
	var best: Node3D = null; var best_d := REACH
	for n: Node in get_tree().get_nodes_in_group("ai_characters"):
		if not n is Node3D: continue
		var ident: Variant = n.get("identity")
		if ident is Resource and (bool(ident.get("filly")) or bool(ident.get("stallion"))): continue
		var to: Vector3 = (n as Node3D).global_position - eye; to.y = 0.0
		var d := to.length()
		if d > best_d or d < 0.05 or look.dot(to / d) < 0.35: continue
		best = n; best_d = d
	return best

## Kneeling with the necklace but nopony counts: the log says who is nearest and why not.
func _why_no_mare() -> void:
	var b := C.briefcase(get_tree())
	var cam: Variant = b.get("camera") if b != null else null
	if not cam is Camera3D: print("[marry_that_mare] kneel: no camera"); return
	var eye: Vector3 = (cam as Camera3D).global_position
	var look: Vector3 = -(cam as Camera3D).global_basis.z; look.y = 0.0; look = look.normalized()
	var best := ""; var bd := INF; var dot := 0.0
	for n: Node in get_tree().get_nodes_in_group("ai_characters"):
		if not n is Node3D: continue
		var to: Vector3 = (n as Node3D).global_position - eye; to.y = 0.0
		if to.length() < bd: bd = to.length(); best = _id_of(n); dot = look.dot(to.normalized()) if to.length() > 0.01 else 1.0
	print("[marry_that_mare] kneel: holding the necklace and crouching, but no mare in front (nearest %s at %.1f m, facing %.2f; needs within %.1f m and facing 0.35+)" % [best, bd, dot, REACH])
	dig.say("Face her, closer, while you kneel.")

## Kindred Soul friendship and Head Over Hooves love (or the bypass). "" or why not.
func not_ready(mare: Node) -> String:
	if C.bypass: return ""
	var id := _id_of(mare)
	var runtime: Variant = mare.get_meta("relationship_runtime") if mare.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if runtime == null or bonds == null: return "her feelings can't be read"
	var levels: Dictionary = runtime.ladder(id) if runtime.has_method("ladder") else {}
	var friend: Dictionary = levels.get("friendship", {})
	var why: Array = []
	if str(friend.get("name", "")) != "Kindred Soul": why.append("friendship is %s, not Kindred Soul" % str(friend.get("name", "?")))
	if int(bonds.love_xp(id)) < LOVE_HOOVES: why.append("love isn't Head Over Hooves yet (%d/%d)" % [int(bonds.love_xp(id)), LOVE_HOOVES])
	return ", ".join(why)

func propose(mare: Node3D, gem: String) -> void:
	var id := _id_of(mare)
	if C.young_node(mare) or not C.adult_ok(id): return   # adults only
	var handler: Variant = API.proposals.get(id)
	if handler is Callable and (handler as Callable).is_valid():   # another mod's own proposal for her
		print("[marry_that_mare] proposal: %s's proposal is handled by another mod" % id)
		(handler as Callable).call(mare, gem.trim_prefix("@") if gem.begins_with("@") else NECKLACE_PREFIX + gem); return
	var name := id.replace("_", " ").capitalize()
	var st := C.state()
	if st.get("fiancee") is Dictionary and not (st.fiancee as Dictionary).is_empty():
		dig.say("You're already engaged to %s." % str(st.fiancee.id).replace("_", " ").capitalize()); return
	var wait: Dictionary = st.get("proposal_wait", {})
	if not C.bypass and C.today() < int(wait.get(id, -1)):
		dig.say("Give %s time: you can ask her again on %s." % [name, C.day_label(int(wait[id]))]); return
	var others := other_partners(mare, id)
	if not others.is_empty():
		_demand_choice(mare, id, others); return
	var why := not_ready(mare)
	if why != "":
		dig.say("%s isn't ready to marry you: %s." % [name, why]); return
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director == null: dig.say("The AI isn't running."); return
	# Outside a chat she's told what she sees (a turn of her own). Already talking with him, that
	# opener is refused, so the kneel goes in as Anon's own line instead.
	if not bool(director.begin_player_greeting(id, (FORCED if C.bypass else KNEEL) % _what(gem))):
		if str(director.get("state")) != "idle" and not director.has_method("handle_text"):
			dig.say("%s is busy: try again in a moment." % name); return
		director.handle_text(SPOKEN % _what(gem))
	_asked_id = id; _asked_at = Time.get_ticks_msec() / 1000.0; _asked_gem = gem
	var chars: Variant = director.get("characters")
	var h: Variant = (chars[id] as Dictionary).get("history") if chars is Dictionary and (chars as Dictionary).has(id) else null
	_hist_mark = (h as Array).back() if h is Array and not (h as Array).is_empty() else null
	print("[marry_that_mare] proposal: Anon knelt to %s with the %s necklace" % [id, gem])

func _await_answer() -> void:
	var mare := C.pony(get_tree(), _asked_id)
	var stage := str(C.bond(mare).get("stage", ""))
	if stage in ["engaged", "married"]: _accepted(mare); return
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	var speaking: bool = director != null and str(director.get("state")) != "idle"
	if C.bypass and not speaking and Time.get_ticks_msec() / 1000.0 - _asked_at > 3.0:
		_force_engaged(mare); _accepted(mare); return
	if not speaking and Time.get_ticks_msec() / 1000.0 - _asked_at > 4.0 and _said_yes(director):
		var bonds: Variant = _bonds_of(mare)
		if bonds != null and bonds.has_method("agree") and bool(bonds.agree(_asked_id, "engagement")):
			print("[marry_that_mare] proposal: %s said yes without the tag; engaged through the game" % _asked_id)
			_accepted(mare); return
	if Time.get_ticks_msec() / 1000.0 - _asked_at > ANSWER_WAIT and not speaking:
		var st := C.state()
		var wait: Dictionary = st.get("proposal_wait", {}); wait[_asked_id] = C.today() + WEEK; st["proposal_wait"] = wait; C.save()
		dig.say("No engagement this time. You can ask %s again in a week (%s)." % [_asked_id.replace("_", " ").capitalize(), C.day_label(C.today() + WEEK)])
		_record("Anon knelt and asked %s to marry him, but she didn't say yes." % _asked_id.replace("_", " ").capitalize(), [_asked_id, "player"])
		_asked_id = ""

## Her replies since he knelt clearly say yes (and don't say not yet / no).
var _yes_checked: Variant = null
func _said_yes(director: Variant) -> bool:
	var chars: Variant = director.get("characters") if director != null else null
	if not chars is Dictionary or not (chars as Dictionary).has(_asked_id): return false
	var h: Variant = (chars[_asked_id] as Dictionary).get("history")
	if not h is Array or (h as Array).is_empty() or is_same((h as Array).back(), _yes_checked): return false
	_yes_checked = (h as Array).back()
	var yes := RegEx.new(); yes.compile("(?i)" + YES)
	var nope := RegEx.new(); nope.compile("(?i)" + NOT_YES)
	var start := maxi(0, (h as Array).size() - 2)   # mark trimmed away: only her latest reply
	for i in range((h as Array).size() - 1, -1, -1):
		if is_same(h[i], _hist_mark): start = i + 1; break
	for i in range(start, (h as Array).size()):
		var row: Variant = h[i]
		if not row is Dictionary or str(row.get("role", "")) != "assistant": continue
		var text := str(row.get("content", ""))
		if yes.search(text) != null and nope.search(text) == null: return true
	return false

func _bonds_of(mare: Node) -> Variant:
	var runtime: Variant = mare.get_meta("relationship_runtime") if mare != null and mare.has_meta("relationship_runtime") else null
	return runtime.get("bonds") if runtime is Object else null

## Other mares dating, engaged to or married to Anon in the game (not this one).
func other_partners(mare: Node, id: String) -> Array:
	if C.bypass: return []
	var bonds: Variant = _bonds_of(mare)
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if bonds == null or director == null or not director.get("characters") is Dictionary: return []
	var out: Array = []
	for other: String in (director.characters as Dictionary).keys():
		if other == id or other == "player": continue
		if str(bonds.record_for(other).get("stage", "")) in ["dating", "engaged", "married"]: out.append(other)
	return out

## Both of them want him to choose: she says so now; the other hears of it (and says so too, if near).
func _demand_choice(mare: Node3D, id: String, others: Array) -> void:
	var nice := func(x: String) -> String: return x.replace("_", " ").capitalize()
	var names := " and ".join(others.map(nice))
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director != null: _beat(director, id, DEMAND % names)
	var at := C.player_position(get_tree())
	for other: String in others:
		var p := C.pony(get_tree(), other)
		if p != null and director != null and p.global_position.distance_to(at) < 20.0: _beat(director, other, DEMAND_OTHER % nice.call(id))
		_record("Anon knelt and proposed to %s while still in a relationship with you. You want him to choose one of you." % nice.call(id), [other])
	_record("Anon knelt and proposed to you while still in a relationship with %s. You want him to choose one of you." % names, [id])
	dig.say("You're still with %s. Both of them want you to choose: end things with one before you propose." % names)
	print("[marry_that_mare] proposal: refused, Anon is still with %s" % names)

func _beat(director: Object, id: String, context: String) -> void:
	if director.has_method("queue_generated_intent") and bool(director.queue_generated_intent(id, context.trim_prefix("[Observed situation, not player speech] "), "mtm:choose:%s:%d" % [id, Time.get_ticks_msec()], func() -> bool: return true, func() -> void: pass, true, true)): return
	director.begin_player_greeting(id, context)

func _force_engaged(mare: Node, who := "") -> void:
	var id := who if who != "" else _asked_id
	var runtime: Variant = mare.get_meta("relationship_runtime") if mare != null and mare.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds == null:   # not loaded: the game's own bonds
		var game: Variant = Mods.get("game")
		var rt: Variant = game.get("relationship_runtime") if is_instance_valid(game) else null
		bonds = rt.get("bonds") if rt is Object else null
	if bonds == null: return
	if bonds.has_method("agree") and bool(bonds.agree(id, "engagement")): return
	var r: Dictionary = bonds.record_for(id)
	var day := float(bonds.day())
	if float(r.get("dating_since", -1.0)) < 0.0: r["dating_since"] = day
	r["stage"] = "engaged"; r["engaged_since"] = day
	bonds._save(id, r)

## api.gd engage(): another mod's engagement (she proposed, say).
func engage_from_api(id: String, item_id: String) -> void:
	if not C.adult_ok(id): return   # adults only
	var st := C.state()
	var mare := C.pony(get_tree(), id)
	_force_engaged(mare, id)
	var full := item_id if item_id == "" or item_id.contains(":") else "food:" + item_id
	var token := ""   # a necklace keeps its gem name, a ring "@food:..."
	if full.begins_with(NECKLACE_PREFIX): token = full.trim_prefix(NECKLACE_PREFIX)
	elif full != "": token = API.ring_token(full)
	st["fiancee"] = {"id": id, "gem": token}; C.save()
	if mare != null and token != "": _wear(mare, token)
	_record("Anon and %s are engaged!" % id.replace("_", " ").capitalize(), [])
	print("[marry_that_mare] api: %s and Anon are engaged (by another mod)" % id)
	if API.inst != null: API.inst.engaged.emit(id)

## Takes a heart necklace from Anon: the one in his hand, else one in his briefcase. Its gem, or "".
func _take_necklace() -> String:
	var b := C.briefcase(get_tree())
	if b != null and b.get("held") is Dictionary:
		for side: String in b.held.keys():
			var item: Variant = b.held[side]
			if not is_instance_valid(item): continue
			var iid := str((item as Node).get_meta("item_id", ""))
			var full := iid if iid.begins_with("food:") else "food:" + iid
			if not full.begins_with(NECKLACE_PREFIX) and not API.rings.has(full): continue
			var token := str((item as Node).get_meta("token", ""))
			if b.inventory.consume(token):
				b.held.erase(side); b.loose.erase(token); b._track.erase(side); b._claim(side, false)
				(item as Node).queue_free()
				if b.has_method("_refresh_holding"): b._refresh_holding()
				return API.ring_token(full) if API.rings.has(full) else full.trim_prefix(NECKLACE_PREFIX)
	for gem: String in ["diamond"] + C.COMMON_GEMS:
		if C.take_one(get_tree(), NECKLACE_PREFIX + gem): return gem
	for ring: String in API.rings:
		if C.take_one(get_tree(), ring): return API.ring_token(ring)
	return ""

func _accepted(mare: Node) -> void:
	if C.young_node(mare) or not C.adult_ok(_asked_id): _asked_id = ""; return   # adults only
	var name := _asked_id.replace("_", " ").capitalize()
	# The necklace leaves Anon's hand and goes round her neck.
	var taken := _take_necklace()
	if taken != "": _asked_gem = taken
	var st := C.state(); st["fiancee"] = {"id": _asked_id, "gem": _asked_gem}; C.save()
	if mare is Node3D: _wear(mare, _asked_gem)
	dig.say("%s said yes! You're engaged." % name)
	_record("Anon knelt with %s and asked %s to marry him, and she said yes. They're engaged!" % [_what(_asked_gem, false), name], [])
	var id := _asked_id
	_asked_id = ""
	if API.inst != null: API.inst.engaged.emit(id)

## The fiancée (later the wife) wears her necklace whenever she's loaded.
func _keep_necklace_on() -> void:
	var f: Variant = C.state().get("fiancee")
	if not f is Dictionary or (f as Dictionary).is_empty() or str(f.gem) == "": return
	var mare := C.pony(get_tree(), str(f.id))
	if mare == null or C.young_node(mare): return
	if str(f.gem).begins_with("@"): API.wear_ring(mare, str(f.gem))
	elif mare.get_node_or_null("MTMNecklace") == null: NECKLACE.wear(mare, str(f.gem))

const ASK_NECKLACE := "[Observed situation, not player speech] You and Anon are engaged, but he hasn't given you an engagement necklace yet: in Ponyville that's a gem heart Rarity makes. Bring it up with him in your own voice and manner (teasing, hopeful or matter-of-fact, as fits you). One or two sentences."
## Engaged in the game but not through the mod: she's his fiancée. With a necklace on him, she takes
## it (once she's near); without one, she brings it up (once a day, when near) and waits for it.
func _adopt_engaged() -> void:
	if _asked_id != "": return
	var st := C.state()
	var f: Variant = st.get("fiancee")
	var id := ""
	if f is Dictionary and not (f as Dictionary).is_empty():
		if str(f.gem) != "" and not (bool(f.get("game_married", false)) and not bool(st.get("wed", false))): return
		id = str(f.id)
	else:
		id = _engaged_in_game()
		if id == "": return
		var married := _stage_of(id) == "married"
		st["fiancee"] = {"id": id, "gem": "", "game_married": married}; C.save()
		print("[marry_that_mare] proposal: %s is already %s to Anon in the game; she's his fiancée for the mod" % [id, "married" if married else "engaged"])
	var mare := C.pony(get_tree(), id)
	var at := C.player_position(get_tree())
	if mare == null or at == Vector3.INF or mare.global_position.distance_to(at) > 4.0: return
	var name := id.replace("_", " ").capitalize()
	if bool((st.fiancee as Dictionary).get("game_married", false)) and not bool(st.get("wed", false)): _suggest_ceremony(id)
	if str((st.fiancee as Dictionary).get("gem", "")) != "": return
	var has_one := _held_gem() != ""
	if not has_one:
		for gem: String in C.GEMS:
			if C.count(get_tree(), NECKLACE_PREFIX + gem) > 0: has_one = true; break
		for ring: String in API.rings:
			if C.count(get_tree(), ring) > 0: has_one = true; break
	if has_one:
		var gem := _take_necklace()
		if gem == "": return
		st.fiancee = {"id": id, "gem": gem}; C.save()
		_wear(mare, gem)
		dig.say("%s took %s and put it on." % [name, _what(gem, false)])
		_record("%s, engaged to Anon, now wears %s he gave her." % [name, _what(gem, false)], [])
		return
	if int(st.get("necklace_asked_day", -1)) == C.today(): return
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director == null or str(director.get("state")) != "idle": return
	st["necklace_asked_day"] = C.today(); C.save()
	director.begin_player_greeting(id, ASK_NECKLACE)

const SUGGEST := "[Observed situation, not player speech] You and Anon are married, but you never had a proper wedding: in Ponyville that's a ceremony at the Town Hall with an officiant (Mayor Mare, Princess Celestia or Princess Luna) and your friends. Suggest having one, in your own voice and manner. One or two sentences."
## Married in the game without a ceremony: once a day, when near, she suggests one.
func _suggest_ceremony(id: String) -> void:
	var st := C.state()
	if int(st.get("ceremony_suggested_day", -1)) == C.today(): return
	var w: Variant = st.get("wedding")
	if w is Dictionary and str((w as Dictionary).get("status", "")) == "booked": return
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director == null or str(director.get("state")) != "idle": return
	st["ceremony_suggested_day"] = C.today(); C.save()
	director.begin_player_greeting(id, SUGGEST)

func _stage_of(id: String) -> String:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var bonds: Variant = context.get("player_bonds") if context != null else null
	return str(bonds.record_for(id).get("stage", "")) if bonds != null else ""

## A mare engaged or married to Anon in the game, or "".
func _engaged_in_game() -> String:
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var bonds: Variant = context.get("player_bonds") if context != null else null
	if director == null or bonds == null or not director.get("characters") is Dictionary: return ""
	for id: String in (director.characters as Dictionary).keys():
		if id != "player" and C.adult_ok(id) and str(bonds.record_for(id).get("stage", "")) in ["engaged", "married"]: return id
	return ""

func _record(text: String, witnesses: Array) -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if context == null: return
	var who: Array = witnesses
	if who.is_empty() and director != null and director.get("characters") is Dictionary: who = (director.characters as Dictionary).keys()
	context.record("event", text, who, ["player"])

## Test tools.
func propose_nearest() -> void:
	var at := C.player_position(get_tree())
	var best: Node3D = null; var bd := 6.0
	for n: Node in get_tree().get_nodes_in_group("ai_characters"):
		if not n is Node3D: continue
		var ident: Variant = n.get("identity")
		if ident is Resource and (bool(ident.get("filly")) or bool(ident.get("stallion"))): continue
		var d := (n as Node3D).global_position.distance_to(at)
		if d < bd: best = n; bd = d
	if best == null: dig.say("Test: no mare within 6 m"); return
	var gem := _held_gem()
	propose(best, gem if gem != "" else "sapphire")
func clear_waits() -> void:
	C.state().erase("proposal_wait"); C.save()
func forget_fiancee() -> void:
	var f: Variant = C.state().get("fiancee")
	if f is Dictionary and not (f as Dictionary).is_empty():
		var mare := C.pony(get_tree(), str(f.id))
		if mare != null and mare.get_node_or_null("MTMNecklace") != null: mare.get_node("MTMNecklace").queue_free()
	C.state().erase("fiancee"); C.save()
