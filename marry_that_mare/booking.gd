extends Node
## Marry that Mare, step 5: booking the wedding.
## - Anon and his fiancée (within 8 m of him) ask an officiant to marry them: Mayor Mare, Celestia
##   or Luna, any hour; it's their job, so anyone can book. Luna's wedding is Celestia's to
##   officiate, Celestia's is Luna's, Mayor Mare's is Celestia's or Luna's.
## - The officiant's AI picks the day and time and agrees to it with the game's own meeting tag
##   ([meet: landmark:town_hall, DAY, HH:MM], her lore note asks for it). The mod reads her meeting
##   and gives the fiancée the same one, so both come to the Town Hall on their own. If she only
##   says it in words ("Sunday at two o'clock"), the mod reads the day and time from her replies
##   for 10 minutes after Anon asked (a weekday, today/tomorrow/in N days; 2pm, 14:00, two o'clock,
##   noon). Her day and time may come in different replies.
## - Guests: the 8 ponies with Anon's highest friendship (friend or closer; not the bride or the
##   officiant) are invited; every pony hears about the wedding.
## - A reminder letter from the officiant comes through the mail the morning before.
## - Missed (Anon not at the hall within an hour of the time): the wedding is off, she's upset
##   (trust down, a memory), and it has to be booked again.
## - Marriage only through a ceremony: if the game marries them any other way (her step tag), it's
##   put back to engaged and she wants a proper wedding.
## State (Mods.state "wedding"): officiant, bride, day, hour, guests, letter_sent, status.
const C := preload("res://mods/marry_that_mare/common.gd")
const OFFICIANTS := ["mayor_mare", "celestia", "luna"]
const API := preload("res://mods/marry_that_mare/api.gd")   ## officiants other mods add (api.gd)
static func officiant_ids() -> Array: return OFFICIANTS + API.officiants.keys()
const TOGETHER := 8.0
const NEAR := 6.0
const GUESTS := 8
const HALL := "landmark:town_hall"
const REMIND_HOUR := 7.0
const UPSET_TRUST := 15.0
const BOOK_WINDOW := 600.0   ## s after asking: her replies are read for the date
const MEET_TIME := preload("res://world/life/appointments/meet_time.gd")
const WEEKDAYS := ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]   ## pony_schedule.gd DAYS (day % 7)
const HOUR_WORDS := {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12}
var _said_day := -1          ## a day she named in words while booking (absolute day), or -1
var _said_hour := -1.0
var dig: Node
var ceremony: Node
var _seen: Dictionary = {}
var _clock := 0.0
var _waiting_for := ""      ## officiant who just agreed to book; her meeting is awaited
var _waiting_since := 0.0
var _before: Dictionary = {}  ## her open meeting when Anon asked (an older one doesn't count)
var _primed := false

static func allowed(officiant: String, bride: String) -> bool:
	var added: Variant = API.added_rule(officiant, bride)   # an added officiant: only its own rule
	if added != null: return bool(added)
	match bride:
		"luna": return officiant == "celestia"
		"celestia": return officiant == "luna"
		"mayor_mare": return officiant in ["celestia", "luna"]
	return officiant in OFFICIANTS

func wedding() -> Dictionary:
	var st := C.state()
	if not st.get("wedding") is Dictionary: st["wedding"] = {}
	return st.wedding

func fiancee() -> String:
	var f: Variant = C.state().get("fiancee")
	return str(f.id) if f is Dictionary and not (f as Dictionary).is_empty() else ""

func _process(dt: float) -> void:
	_clock -= dt
	if _clock > 0.0: return
	_clock = 1.0
	_listen()
	if _waiting_for != "": _await_meeting()
	_keep_engaged()
	_remind()
	_missed()

## New replies from an officiant after Anon's line about a wedding.
func _listen() -> void:
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director == null or not director.get("characters") is Dictionary or (director.characters as Dictionary).is_empty(): return
	if not _primed:   # old chats (from the save) are skipped once; after that every reply counts
		_primed = true
		for id: String in officiant_ids():
			var h: Variant = (director.characters[id] as Dictionary).get("history") if (director.characters as Dictionary).has(id) else null
			_seen[id] = (h as Array).back() if h is Array and not (h as Array).is_empty() else null
	for id: String in officiant_ids():
		if not (director.characters as Dictionary).has(id): continue
		var history: Variant = (director.characters[id] as Dictionary).get("history")
		if not history is Array: continue
		var n := (history as Array).size()
		if n == 0 or is_same(history[n - 1], _seen.get(id)): continue   # the last entry, not a count: histories are trimmed
		_seen[id] = history[n - 1]
		if str(history[n - 1].get("role", "")) != "assistant": continue
		var asked := ""
		for i in range(n - 2, -1, -1):
			if str(history[i].get("role", "")) == "user": asked = str(history[i].get("content", "")); break
		var reply := str(history[n - 1].get("content", ""))
		_on_officiant_line(id, asked)
		if id != _waiting_for: continue
		_read_words(reply)
		# Anon named the day and time himself and she agreed ("That is correct."): his date counts.
		if id == _waiting_for and _agrees(reply): _read_words(asked)

func _on_officiant_line(officiant: String, asked: String) -> void:
	var rx := RegEx.new(); rx.compile("(?i)\\b(marry|married|marriage|wedding|wed|officiate|ceremony)")
	# a wedding word, or (engaged, nothing booked) a day and a time in his line: "so, Sunday at 2pm?"
	if rx.search(asked) == null and not (fiancee() != "" and _day_in(asked) >= 0 and _hour_in(asked) >= 0.0): return
	var w := wedding()
	if str(w.get("status", "")) == "booked": return
	# married with the ceremony done (or one running): nothing to book, say nothing
	if bool(C.state().get("wed", false)) or str(w.get("status", "")) == "done": return
	if is_instance_valid(ceremony) and str(ceremony.stage) != "": return
	var bride := fiancee()
	if bride != "" and not C.adult_ok(bride): return   # adults only
	var name := officiant.replace("_", " ").capitalize()
	if bride == "": dig.say("You're not engaged yet: kneel with the necklace first."); return
	var at := C.player_position(get_tree())
	var off := C.pony(get_tree(), officiant)
	if off == null or off.global_position.distance_to(at) > NEAR: return
	if not allowed(officiant, bride):
		dig.say("%s can't officiate this wedding: %s" % [name, "ask Princess Celestia." if bride == "luna" else "ask Princess Luna." if bride == "celestia" else "ask Princess Celestia or Princess Luna."]); return
	var her := C.pony(get_tree(), bride)
	if not C.bypass and (her == null or her.global_position.distance_to(at) > TOGETHER):
		dig.say("Book it together: bring %s with you." % bride.replace("_", " ").capitalize()); return
	if _waiting_for != officiant:
		var ap := _appointments()
		_before = ap.open_for(officiant) if ap != null else {}
		_said_day = -1; _said_hour = -1.0
	_waiting_for = officiant; _waiting_since = Time.get_ticks_msec() / 1000.0
	_check_meeting()

func _appointments() -> Node:
	return get_tree().get_first_node_in_group("appointments")

## The officiant's meeting at the Town Hall, made by her [meet] tag.
func _check_meeting() -> bool:
	var ap := _appointments()
	if ap == null: return false
	var row: Dictionary = ap.open_for(_waiting_for)
	if row.is_empty() or str(row.get("place", "")) != HALL: return false
	# only a meeting she made (or moved) after Anon asked
	if not _before.is_empty() and str(row.get("id", "")) == str(_before.get("id", "")) and int(row.day) == int(_before.get("day", -1)) and is_equal_approx(float(row.hour), float(_before.get("hour", -1.0))): return false
	var name := _waiting_for.replace("_", " ").capitalize()
	if _now() >= float(row.day) + float(row.hour) / 24.0:
		dig.say("%s picked a time that's already passed. Ask her for another time." % name)
		_waiting_for = ""; _before = {}
		return true
	_book(_waiting_for, int(row.day), float(row.hour))
	_waiting_for = ""; _before = {}
	return true

func _now() -> float:
	var clock := get_node_or_null("/root/TimeOfDay")
	return float(clock.day) + float(clock.hours) / 24.0 if clock != null else 0.0

func _await_meeting() -> void:
	if _check_meeting(): return
	if Time.get_ticks_msec() / 1000.0 - _waiting_since > BOOK_WINDOW:
		dig.say("%s didn't set a date. Ask her again when the wedding can be." % _waiting_for.replace("_", " ").capitalize())
		_waiting_for = ""

## The date in her own words (no meeting tag): a day and a time, maybe in different replies.
func _read_words(text: String) -> void:
	var day := _day_in(text)
	var hour := _hour_in(text)
	if day >= 0: _said_day = day
	if hour >= 0.0: _said_hour = hour
	if _said_day < 0 or _said_hour < 0.0: return
	print("[marry_that_mare] booking: %s named %s at %s in words (calendar day %d)" % [_waiting_for, C.day_label(_said_day), clock_text(_said_hour), _said_day])
	var name := _waiting_for.replace("_", " ").capitalize()
	if _now() >= float(_said_day) + _said_hour / 24.0:
		dig.say("%s picked a time that's already passed. Ask her for another time." % name)
		_said_hour = -1.0; return
	var officiant := _waiting_for
	_waiting_for = ""; _before = {}
	_book(officiant, _said_day, _said_hour)

## Her reply agrees to what he said.
func _agrees(text: String) -> bool:
	return RegEx.create_from_string("(?i)\\b(yes|yep|correct|right|indeed|agreed|certainly|of course|absolutely|that works|sounds (good|fine|perfect)|perfect|splendid|confirmed|it'?s a date|done)\\b").search(text) != null \
		and RegEx.create_from_string("(?i)\\b(not|no|can'?t|cannot|isn'?t|won'?t)\\b").search(text) == null

## A day named in text, as an absolute day number, or -1.
func _day_in(text: String) -> int:
	var clock := get_node_or_null("/root/TimeOfDay")
	if clock == null: return -1
	var today := int(clock.day)
	var low := text.to_lower()
	var rx := RegEx.create_from_string("\\b(next\\s+)?(sunday|monday|tuesday|wednesday|thursday|friday|saturday)\\b")
	var m := rx.search(low)
	if m != null:
		var ahead := posmod(WEEKDAYS.find(m.get_string(2)) - posmod(today, 7), 7)
		if ahead == 0 and m.get_string(1) != "": ahead = 7
		return today + ahead
	var word: String = MEET_TIME.find_day(text)
	if word != "":
		var off: int = MEET_TIME.day_offset(word, float(clock.hours))
		if off >= 0: return today + off
	return -1

## A clock time named in text (hours, 14.5 = 2:30 pm), or -1. Bare small hours read as afternoon.
func _hour_in(text: String) -> float:
	var low := text.to_lower().replace("’", "'").replace("a.m.", "am").replace("p.m.", "pm")
	if RegEx.create_from_string("\\b(noon|midday)\\b").search(low) != null: return 12.0
	if RegEx.create_from_string("\\bmidnight\\b").search(low) != null: return 0.0
	var m := RegEx.create_from_string("\\b(\\d{1,2})(?::(\\d{2}))?\\s*(am|pm|o'?clock)").search(low)
	if m == null: m = RegEx.create_from_string("\\b(\\d{1,2}):(\\d{2})\\b()").search(low)
	if m == null:   # "2 in the afternoon", "at 2"
		var p := RegEx.create_from_string("\\b(\\d{1,2})(?::(\\d{2}))?\\s+in the (morning|afternoon|evening)").search(low)
		if p != null:
			var hh := float(p.get_string(1)) + (float(p.get_string(2)) / 60.0 if p.get_string(2) != "" else 0.0)
			if p.get_string(3) != "morning" and hh < 12.0: hh += 12.0
			return hh if hh < 24.0 else -1.0
		m = RegEx.create_from_string("\\bat (\\d{1,2})(?::(\\d{2}))?\\b()").search(low)
	var h := -1.0; var suffix := ""
	if m != null:
		h = float(m.get_string(1)) + (float(m.get_string(2)) / 60.0 if m.get_string(2) != "" else 0.0); suffix = m.get_string(3)
	else:
		var w := RegEx.create_from_string("\\b(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)(?:[ -](thirty|fifteen|forty-five))?\\s*(o'?clock|in the (morning|afternoon|evening))").search(low)
		if w == null: return -1.0
		h = float(HOUR_WORDS[w.get_string(1)]) + {"": 0.0, "fifteen": 0.25, "thirty": 0.5, "forty-five": 0.75}[w.get_string(2)]
		suffix = "pm" if w.get_string(4) in ["afternoon", "evening"] else ("am" if w.get_string(4) == "morning" else "")
	if h < 0.0 or h >= 24.0: return -1.0
	if suffix == "pm" and h < 12.0: h += 12.0
	elif suffix == "am" and h >= 12.0: h -= 12.0
	elif suffix not in ["am", "pm"] and h < 8.0: h += 12.0   # "two o'clock": the afternoon
	return h

static func clock_text(hour: float) -> String:
	return "%02d:%02d" % [int(hour), int(round(fmod(hour, 1.0) * 60.0)) % 60]

func _book(officiant: String, day: int, hour: float) -> void:
	var bride := fiancee()
	if not C.adult_ok(bride): return   # adults only
	var w := wedding()
	w.clear()
	w.merge({"status": "booked", "officiant": officiant, "bride": bride, "day": day, "hour": hour, "letter_sent": false})
	var ap := _appointments()
	var ahead := str(day - C.today())
	if ap != null:
		ap.propose(bride, HALL, ahead, clock_text(hour), "mod:marry_that_mare", "Your wedding to Anon, officiated by %s." % officiant.replace("_", " ").capitalize())
		var mine: Dictionary = ap.open_for(officiant)
		if mine.is_empty() or int(mine.get("day", -1)) != day:
			ap.propose(officiant, HALL, ahead, clock_text(hour), "mod:marry_that_mare", "Officiate Anon's wedding to %s." % bride.replace("_", " ").capitalize())
	w["guests"] = _pick_guests(bride, officiant)
	var pick := C.guest_pick()   # test tool: the Settings page's own list
	if bool(pick.on):
		w["guests"] = (pick.ids as Array).filter(func(g: Variant) -> bool: return str(g) != bride and str(g) != officiant)
		print("[marry_that_mare] booking: guests from your list: %s" % str(w.guests))
	C.save()
	var bride_name := bride.replace("_", " ").capitalize()
	var off_name := API.officiant_name(officiant)
	if API.inst != null: API.inst.booked.emit(w.duplicate(true))
	dig.say("Wedding booked: %s at %s at the Town Hall, officiated by %s." % [C.day_label(day), clock_text(hour), off_name])
	_record("Anon and %s are getting married at the Town Hall on %s at %s, officiated by %s." % [bride_name, C.day_label(day), clock_text(hour), off_name], [])
	for g: String in w.guests:
		_record("You're invited to Anon and %s's wedding at the Town Hall on %s at %s." % [bride_name, C.day_label(day), clock_text(hour)], [g])

## Anon's closest friends by friendship XP (friend or closer), not the bride or the officiant.
func _pick_guests(bride: String, officiant: String) -> Array:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var impressions: Variant = context.get("impressions") if context != null else null
	var bonds: Variant = context.get("player_bonds") if context != null else null
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if impressions == null or bonds == null or director == null: return []
	var rows: Array = []
	for id: String in (director.characters as Dictionary).keys():
		if id in [bride, officiant, "player"]: continue
		var stage := str(bonds.record_for(id).get("stage", "acquaintance"))
		if stage == "acquaintance": continue
		rows.append([int(impressions.xp_for(id).get("friendship", 0)), id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = []
	for r: Array in rows.slice(0, GUESTS): out.append(r[1])
	return out

## The officiant's reminder letter, the morning before (or at once if that's already past).
func _remind() -> void:
	var w := wedding()
	if str(w.get("status", "")) != "booked" or bool(w.get("letter_sent", false)): return
	var clock := get_node_or_null("/root/TimeOfDay")
	if clock == null: return
	var now := float(clock.day) + float(clock.hours) / 24.0
	if now < float(int(w.day) - 1) + REMIND_HOUR / 24.0: return
	var post := get_tree().get_first_node_in_group("letter_post")
	if post == null or not post.has_method("pony_sends"): return
	var off := str(w.officiant)
	var sign: String = {"mayor_mare": "Mayor Mare", "celestia": "Princess Celestia", "luna": "Princess Luna"}.get(off, off)
	var when := "today" if C.today() >= int(w.day) else "tomorrow"
	var text := "Dear Anon,\n\nA reminder that your wedding to %s is %s, %s, at %s at the Town Hall. Please arrive a little early; your guests have been invited.\n\nWith warm wishes,\n%s" % [str(w.bride).replace("_", " ").capitalize(), when, C.day_label(int(w.day)), clock_text(float(w.hour)), sign]
	post.pony_sends(off, text, "a reminder of Anon's wedding", "You sent Anon a reminder letter about his wedding.")
	w["letter_sent"] = true; C.save()

## An hour past the time and Anon isn't at the hall: the wedding is off.
func _missed() -> void:
	var w := wedding()
	if str(w.get("status", "")) != "booked": return
	var clock := get_node_or_null("/root/TimeOfDay")
	if clock == null: return
	var now := float(clock.day) + float(clock.hours) / 24.0
	if now < float(w.day) + (float(w.hour) + 1.0) / 24.0: return
	if bool(w.get("started", false)) or (is_instance_valid(ceremony) and str(ceremony.stage) != ""): return   # the ceremony began (ceremony.gd handles leaving)
	var bride := str(w.bride)
	if bool(w.get("anon_waited", false)): _postpone(w); return
	w["status"] = "missed"; C.save()
	var her := C.pony(get_tree(), bride)
	var runtime: Variant = her.get_meta("relationship_runtime") if her != null and her.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds != null:
		var r: Dictionary = bonds.record_for(bride); r["trust"] = maxf(0.0, float(r.get("trust", 0.0)) - UPSET_TRUST); bonds._save(bride, r)
	_record("Anon didn't turn up to his own wedding with %s at the Town Hall. The wedding is off until they book it again." % bride.replace("_", " ").capitalize(), [])
	_record("Anon didn't turn up to your wedding. You waited at the Town Hall and you're hurt and upset with him.", [bride])
	dig.say("You missed your wedding. %s is upset; you'll have to book it again." % bride.replace("_", " ").capitalize())

## Anon came to the hall but the bride or the officiant never arrived (not loaded): the wedding moves
## to the same time tomorrow and the officiant writes to say so. Nopony is upset.
func _postpone(w: Dictionary) -> void:
	w["day"] = int(w.day) + 1; w["anon_waited"] = false; w["started"] = false; w["letter_sent"] = true
	C.save()
	var off := str(w.officiant)
	var sign := API.officiant_name(off)
	var text := "Dear Anon,\n\nI'm so sorry: we couldn't hold your wedding to %s today. It's moved to tomorrow, %s, at %s at the Town Hall. Your guests have been told.\n\nWith warm wishes,\n%s" % [str(w.bride).replace("_", " ").capitalize(), C.day_label(int(w.day)), clock_text(float(w.hour)), sign]
	var post := get_tree().get_first_node_in_group("letter_post")
	if post != null and post.has_method("pony_sends"): post.pony_sends(off, text, "the postponed wedding", "You wrote to Anon that his wedding is moved to tomorrow.")
	_record("Anon and %s's wedding at the Town Hall has been moved to tomorrow, %s, at %s." % [str(w.bride).replace("_", " ").capitalize(), C.day_label(int(w.day)), clock_text(float(w.hour))], [])
	dig.say("The wedding couldn't go ahead today: it's moved to tomorrow at %s. A letter is on its way." % clock_text(float(w.hour)))

## Only a ceremony marries them: a "married" step anywhere else goes back to engaged.
func _keep_engaged() -> void:
	var bride := fiancee()
	if bride == "" or bool(C.state().get("wed", false)): return
	if bool((C.state().get("fiancee", {}) as Dictionary).get("game_married", false)): return   # married in the game before: left as is
	if is_instance_valid(ceremony) and str(ceremony.stage) != "": return   # married at the ceremony: let it finish
	var her := C.pony(get_tree(), bride)
	var runtime: Variant = her.get_meta("relationship_runtime") if her != null and her.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds == null: return
	var r: Dictionary = bonds.record_for(bride)
	if str(r.get("stage", "")) != "married": return
	r["stage"] = "engaged"; bonds._save(bride, r)
	_record("You and Anon agreed to marry, but a proper wedding needs an officiant at the Town Hall: you both still need to book it.", [bride, "player"])
	dig.say("%s wants a proper wedding: book an officiant together." % bride.replace("_", " ").capitalize())

func _record(text: String, witnesses: Array) -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if context == null: return
	var who: Array = witnesses
	if who.is_empty() and director != null and director.get("characters") is Dictionary: who = (director.characters as Dictionary).keys()
	context.record("event", text, who, ["player"])

## Test tools.
func book_now(officiant := "") -> void:
	var bride := fiancee()
	if bride == "": dig.say("Test: get engaged first"); return
	if officiant == "": officiant = "mayor_mare" if allowed("mayor_mare", bride) else ("luna" if allowed("luna", bride) else "celestia")
	var clock := get_node_or_null("/root/TimeOfDay")
	var day := int(clock.day) if clock else 0
	var hour := minf(float(clock.hours) + 1.0, 22.0) if clock else 15.0
	_book(officiant, day, float(int(hour)))
func send_letter_now() -> void:
	var w := wedding()
	if str(w.get("status", "")) != "booked": dig.say("Test: book a wedding first"); return
	w["day"] = C.today() + 1; w["letter_sent"] = false; C.save(); _clock = 0.0
func cancel() -> void:
	C.state().erase("wedding"); C.save()
