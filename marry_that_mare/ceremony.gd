extends Node
## Marry that Mare, step 6: the wedding at the Town Hall.
## Layout (approved in Blender, assets/ceremony_layout.blend), in the hall's own frame with the
## scale taken out (Godot axes; the ramp-side doors are +Z, the arch stands at the far doors, -Z):
## officiant under a white-and-pink flower arch, the couple in the centre, 8 guests standing round
## the walls facing them, a petal aisle from the entrance. Decor is built in code (no models).
## Running order:
##  setup      wedding day, Anon within 60 m of the hall from an hour before: decor up, the chest
##             hidden, the bride, officiant and invited guests appear outside the doors and walk in
##  gathering  they take their places; each guest says her own AI-written remark aloud, one at a
##             time; the officiant waits until nopony is talking
##  speech     once Anon is on his mark (left of the bride): the officiant's speech (her AI)
##  vows       Anon says his vows (types or speaks; every 3 minutes without them the officiant
##             gently asks again); then the bride's vows (her AI); then the officiant pronounces
##             them and says he may kiss the bride. Guests stay quiet.
##  kiss       Anon kisses her (K, the Kissing mod): the officiant's flourish (Celestia a sunburst,
##             Luna stars, Mayor Mare confetti), the guests cheer. Failsafe: no kiss in 60 s and
##             the ceremony carries on as if he had.
##  pose       with his consent, "Smile!" 3-2-1: a photo of the couple, framed (a hangable print)
## A reload mid-ceremony puts the wedding back to booked; it starts again when Anon is at the hall,
## with everyone put straight onto their places (no walk-in, no remarks) and the officiant's speech.
## Anypony needed who isn't loaded (guests far away, or the bride/officiant) is brought in with the
## game's own `spawn` console command (command_console.gd execute), then placed.
##  married    the framed certificate; the game's married status; a world event
##  reception  3 in-game hours: guests drift round the hall in little groups, say AI-written lines
##             aloud one at a time (tipsier as they drink), and visit the 3 cider kegs by the door
##             (a short drinking pause; each cup makes them tipsier). The kegs (real, pourable) and
##             a stand of empty mugs are put out at the start and stay until they're empty. Anon
##             may leave: the bride comments on it when she next sees him. Then everyone goes home.
## Leaving the hall (over 15 m) before the end = abandoning her at the altar: she's furious.
const C := preload("res://mods/marry_that_mare/common.gd")
const DIG := preload("res://mods/marry_that_mare/dig.gd")
const OVERHEAD := preload("res://world/ai/overhead_dialogue.gd")
const LINES := preload("res://mods/marry_that_mare/wedding_lines.gd")
const REGISTRY := preload("res://world/painting/painting_registry.gd")
const LLM := preload("res://world/ai/llm_client.gd")
const HALL_FIX := preload("res://mods/marry_that_mare/hall_ceilings.gd")
const API := preload("res://mods/marry_that_mare/api.gd")   ## another mod's own ceremony (api.gd)
const HALL_SCENE := "res://world/buildings/town_hall/rnl_hall.scn"
const FLOOR := 0.79
const MARK_OFFICIANT := Vector3(0, FLOOR, -4.5)
const MARK_ANON := Vector3(-0.6, FLOOR, -2.4)
const MARK_BRIDE := Vector3(0.6, FLOOR, -2.4)
const COUPLE := Vector3(0, FLOOR, -2.4)
const ROOM_CENTRE := Vector3(0, FLOOR, -0.6)
const ARCH_Z := -5.25
const OUTSIDE := Vector3(0, 0.0, 14.0)
const GUEST_ANGLES := [70, 98, 126, 154, -70, -98, -126, -154]
## The bride's family (Mane 6 brides only), on top of the guests: her parents, or her siblings when
## no parent of hers is in the game (or a character mod). Front row behind the couple, either side
## of the aisle (approved renders renders/mtm_family_v1.png / mtm_family_top_v1.png, 2026-12-07).
const PARENTS := {"twilight_sparkle": ["night_light", "twilight_velvet"], "pinkie_pie": ["igneous_rock", "cloudy_quartz"],
	"fluttershy": ["mr_shy", "mrs_shy"], "rainbow_dash": ["bow_hothoof", "windy_whistles"],
	"rarity": ["hondo_flanks", "cookie_crumbles"], "applejack": ["granny_smith"]}
const SIBLINGS := {"twilight_sparkle": ["shining_armor"], "pinkie_pie": ["maud_pie", "limestone_pie"], "fluttershy": ["zephyr_breeze"],
	"rainbow_dash": [], "rarity": ["sweetie_belle"], "applejack": ["big_mcintosh", "apple_bloom"]}
const FAMILY_MARKS := [Vector3(-1.3, FLOOR, -1.2), Vector3(1.3, FLOOR, -1.2)]
const PHOTO_SPOT := Vector3(0, 1.75, 1.6)
const LEAVE_M := 15.0
const SCENE := "marry_that_mare:wedding"
const OWNER := "mod:marry_that_mare"
const SETUP_RANGE := 60.0
const ON_MARK := 1.3
const GATHER_LIMIT := 60.0
const COMMENTS := ["Oh, I can't believe this is finally happening!", "Doesn't the arch look lovely?", "I brought tissues. Just in case.",
	"They make such a cute couple!", "I knew it! I knew these two would end up together!", "Is it starting? I can't see!",
	"Look at those flowers!", "I've never been to a wedding at the Town Hall before.", "Somepony's going to cry, I just know it.",
	"Shh, shh, it's about to start!"]
const CHEERS := ["Hooray!", "Congratulations!", "Woohoo!", "Aww!", "They did it!", "Kiss! Kiss!", "*sniff* So beautiful!", "Three cheers for the newlyweds!"]
const SPEECH := "[Observed situation, not player speech] You are officiating Anon and %s's wedding at the Ponyville Town Hall, standing under a flower arch with the guests gathered round. Begin the ceremony now with a short, heartfelt speech in your own voice and manner (a few sentences: welcome the guests, say something true about love and these two). End by inviting Anon to say his vows to %s."
const BRIDE_VOWS := "[Observed situation, not player speech] At your wedding, under the flower arch at the Town Hall, Anon has just said his vows to you: \"%s\". Now say your vows to him, in your own voice, from the heart and true to who you are (a few sentences)."
const VOWS_WAIT := 180.0
const KISS_WAIT := 60.0
const ASK_AGAIN := "[Observed situation, not player speech] At the wedding you're officiating, Anon hasn't said his vows to %s yet. Gently and kindly prompt him to say them, in your own words. One short sentence."
const PRONOUNCE := "[Observed situation, not player speech] At the wedding you're officiating, Anon and %s have both said their vows. Pronounce them married in your own words and tell Anon he may kiss the bride. One or two sentences."
var dig: Node
var booking: Node
var cake: Node                   ## cake.gd: Pinkie's wedding cake (table, cutting, slices)
var stage := ""
var hall: Node3D
var root: Node3D
var _t := 0.0
var _bride: Node3D
var _officiant: Node3D
var _guests: Array = []          ## [{node, mark, id, said}]
var _vows := ""
var _waiting_speech := false
var _speech_nodes: Array = []
var _chest_hidden: Array = []
var _photo_cam: Camera3D
var _countdown := 0.0
var _entered := false          ## Anon has been inside the hall (the walk-out check starts then)
var force := false               ## test: start now
var _lines: Dictionary = {}      ## guest id -> her own AI-written remark (fallback: COMMENTS)
var _cheers: Dictionary = {}     ## guest id -> her cheer at the kiss (fallback: CHEERS)
var _party: Dictionary = {}      ## guest id -> [sober, tipsy, drunk] reception lines
static func _clean(t: Variant) -> String: return str(t).strip_edges().trim_prefix("\"").trim_suffix("\"").left(140)
var _llm: Node
var _ran_here := false           ## a ceremony was set up in this session (else a saved "started" is stale)
var _resumed := false            ## restarting after a reload: everyone straight to their places
var _console: Node               ## world/debug/command_console.gd (its `spawn` loads a pony near Anon)
const GUEST_SYSTEM := "You write what wedding guests say out loud, each in her own voice and true to her personality. For each guest write: remark (to another guest while waiting for the ceremony: the couple, the decor, her feelings, a small joke or worry), cheer (when the couple kiss: short and joyful), and party (three lines at the reception afterwards with cider going round: first sober, then tipsy, then quite drunk and silly, still in character and kind). Every line under 15 words, no quotation marks, no stage directions. Reply with JSON only: {\"<id>\": {\"remark\": \"...\", \"cheer\": \"...\", \"party\": [\"...\", \"...\", \"...\"]}, ...}."

func w() -> Dictionary: return booking.wedding()

func _ready() -> void:
	call_deferred("_connect_director")
	Mods.on_node("res://world/debug/command_console.gd", func(n: Node) -> void: _console = n)

func _connect_director() -> void:
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director != null and director.has_signal("transcript") and not director.transcript.is_connected(_on_transcript):
		director.transcript.connect(_on_transcript)
	else: get_tree().create_timer(3.0).timeout.connect(_connect_director)

func _director() -> Object:
	var game: Variant = Mods.get("game")
	return game.get("director") if is_instance_valid(game) else null

func _idle() -> bool:
	var d := _director()
	return d == null or str(d.get("state")) == "idle"

## --- hall frame ---------------------------------------------------------------------------------
func _find_hall() -> Node3D:
	if is_instance_valid(hall): return hall
	for n: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if n.scene_file_path == HALL_SCENE: hall = n; return hall
	return null

func _frame() -> Transform3D:
	var t := hall.global_transform
	t.basis = t.basis.orthonormalized()
	return t

func at(local: Vector3) -> Vector3: return _frame() * local

func _anon() -> Vector3: return C.player_position(get_tree())

## --- main loop ----------------------------------------------------------------------------------
func _process(dt: float) -> void:
	_t += dt
	match stage:
		"": _maybe_start()
		"loading": pass
		"gathering": _gather(dt)
		"vows_anon": _hold(); _check_left(); _vows_wait()
		"speech", "vows_bride", "pronounce": _hold(); _check_left()
		"kiss": _hold(); _check_left(); _watch_kiss()
		"after_kiss": _hold(); _after_kiss(); _speak_queued()
		"asking": _hold(); _speak_queued()
		"pose": _hold(); _pose(dt); _speak_queued()
		"married": _speak_queued()
		"external": pass   # another mod's ceremony is running (api.gd); it calls complete_marriage
		"cake": _hold(_bride); cake.cut_tick(dt); _speak_queued()
		"reception": _reception(dt); _speak_queued()

func _maybe_start() -> void:
	if fmod(_t, 2.0) > get_process_delta_time() and not force: return
	var wd := w()
	if bool(wd.get("started", false)) and not _ran_here and str(wd.get("status", "")) == "booked":
		wd["started"] = false; C.save()   # saved mid-ceremony and reloaded: it starts again
		_resumed = true
		print("[marry_that_mare] ceremony: reloaded mid-wedding; it's booked again")
	if str(wd.get("status", "")) != "booked" or bool(wd.get("started", false)) and not force: return
	if not C.adult_ok(str(wd.get("bride", ""))): return   # adults only
	var clock := get_node_or_null("/root/TimeOfDay")
	var today := clock != null and int(clock.day) == int(wd.get("day", -1))
	if clock == null or _find_hall() == null:
		_why("no %s" % ("clock" if clock == null else "Town Hall found (scene %s)" % HALL_SCENE), today); return
	var now := float(clock.day) + float(clock.hours) / 24.0
	var start := float(wd.get("day", 0)) + (float(wd.get("hour", 12.0)) - 1.0) / 24.0
	if not force and (now < start or int(clock.day) != int(wd.day)):
		# the walk grid fix goes in early (Anon near on the day), so the game has re-read the hall by the walk-in
		if today and _anon().distance_to(at(ROOM_CENTRE)) <= SETUP_RANGE: HALL_FIX.apply(hall)
		_why("not time yet (now %s %s, starts %s %s)" % [C.day_label(int(clock.day)), booking.clock_text(float(clock.hours)), C.day_label(int(wd.day)), booking.clock_text(float(wd.hour) - 1.0)], today); return
	var gap := _anon().distance_to(at(ROOM_CENTRE))
	if gap > SETUP_RANGE and not force:
		_why("Anon is %.0f m from the hall (needs %.0f m; hall centre %s)" % [gap, SETUP_RANGE, str(at(ROOM_CENTRE).round())], today); return
	force = false
	var own: Variant = API.ceremonies.get(str(wd.get("bride", "")))
	if own is Callable and (own as Callable).is_valid():   # another mod holds this wedding its own way
		wd["started"] = true; C.save(); _ran_here = true; stage = "external"
		print("[marry_that_mare] ceremony: %s's wedding is run by another mod" % str(wd.get("bride", "")))
		(own as Callable).call(wd.duplicate(true)); return
	stage = "loading"
	var pick := C.guest_pick()
	if bool(pick.on): wd["guests"] = (pick.ids as Array).duplicate()
	await _bring_in([str(wd.get("bride", "")), str(wd.get("officiant", ""))] + Array(wd.get("guests", [])).map(func(g: Variant) -> String: return str(g)) + family_of(str(wd.get("bride", ""))))
	_bride = C.pony(get_tree(), str(wd.get("bride", "")))
	_officiant = C.pony(get_tree(), str(wd.get("officiant", "")))
	if _bride == null or _officiant == null:   # couldn't be loaded: try again (booking.gd postpones if they never come)
		stage = ""
		_why("waiting for %s to load" % ("the bride" if _bride == null else "the officiant"), true)
		if not bool(wd.get("anon_waited", false)): wd["anon_waited"] = true; C.save()
		return
	_setup()

## The bride's family: her parents in the game's catalogue (or a character mod), else her siblings.
func family_of(bride: String) -> Array:
	if not PARENTS.has(bride): return []
	var known := _known_ponies()
	var out: Array = (PARENTS[bride] as Array).filter(func(id: String) -> bool: return id in known)
	if out.is_empty(): out = (SIBLINGS.get(bride, []) as Array).filter(func(id: String) -> bool: return id in known)
	return out.slice(0, FAMILY_MARKS.size())

func _known_ponies() -> Array:
	var ids: Array = (load("res://world/population/pony_population_config.gd") as Script).call("catalogue").keys()
	var d := _director()
	if d != null and d.get("characters") is Dictionary: ids += (d.characters as Dictionary).keys()
	return ids.map(func(x: Variant) -> String: return str(x))

## Loads anypony on the list who isn't in the world yet, one at a time, with the game's `spawn`
## command (it appears near Anon; the wedding places her after). Ground navigation still loading
## (just after a load) is waited out, a few tries each.
func _bring_in(ids: Array) -> void:
	if not is_instance_valid(_console) or not _console.has_method("execute"): return
	for id: String in ids:
		if id == "" or C.pony(get_tree(), id) != null: continue
		for attempt in 6:
			var reply: String = str(await _console.execute("spawn " + id))
			print("[marry_that_mare] ceremony: loading %s: %s" % [id, reply])
			if C.pony(get_tree(), id) != null or reply.begins_with("Spawned") or reply.begins_with("Brought") or reply.begins_with("Unknown"): break
			await get_tree().create_timer(2.0).timeout
		await get_tree().create_timer(0.3).timeout

## On the wedding day, every 30 s until it starts: why it hasn't (the log).
var _why_at := -100.0
func _why(reason: String, today: bool) -> void:
	if not today: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _why_at < 30.0: return
	_why_at = now
	print("[marry_that_mare] ceremony: not starting yet: ", reason)

func _setup() -> void:
	var wd := w(); wd["started"] = true; wd["anon_waited"] = false
	var pick := C.guest_pick()   # test tool: the Settings page's own guest list wins
	if bool(pick.on):
		wd["guests"] = (pick.ids as Array).filter(func(g: Variant) -> bool: return str(g) != str(wd.get("bride", "")) and str(g) != str(wd.get("officiant", "")))
		print("[marry_that_mare] ceremony: guests from your list: %s" % str(wd.guests))
	C.save()
	_ran_here = true
	stage = "gathering"; _t = 0.0; _entered = false
	HALL_FIX.apply(hall)
	_build_decor()
	_build_mug_stand()
	if is_instance_valid(cake): cake.build(root)
	_place_drinks()
	_hide_chest(true)
	_guests.clear()
	var centre2 := Vector2(ROOM_CENTRE.x, ROOM_CENTRE.z)
	var i := 0
	var family := family_of(str(wd.get("bride", "")))
	for gid: Variant in wd.get("guests", []):
		var g := C.pony(get_tree(), str(gid))
		if g == null or i >= GUEST_ANGLES.size() or str(gid) in family: continue
		var a := deg_to_rad(float(GUEST_ANGLES[i]))
		var p := centre2 + Vector2(sin(a), -cos(a)) * 4.0
		_guests.append({"node": g, "mark": Vector3(p.x, FLOOR, p.y), "id": str(gid), "said": false, "go_at": 6.0 + 3.5 * i})   # the hall door lets one pony through at a time (house_travel.gd door queue)
		i += 1
	var f := 0
	for fid: String in family:
		var fp := C.pony(get_tree(), fid)
		if fp == null or f >= FAMILY_MARKS.size(): continue
		_guests.append({"node": fp, "mark": FAMILY_MARKS[f], "id": fid, "said": false, "go_at": 4.5 + 0.8 * f, "family": true})
		f += 1
	if f > 0: print("[marry_that_mare] ceremony: the bride's family: %s" % ", ".join(family))
	_ask_guest_lines()
	for m: Array in _marks(): _reserve(m[0], true)
	if _resumed:   # after a reload: everyone straight onto their places, no remarks again
		for m: Array in _marks(): _snap(m[0], m[1], m[2])
		for r: Dictionary in _guests: r.said = true
	else:
		var k := 0
		for who: Node3D in [_officiant, _bride] + _guests.map(func(r: Dictionary) -> Node3D: return r.node):
			_place_outside(who, k); k += 1
	_since_move.clear(); _sent.clear(); _remarks.clear(); _say_queue.clear(); _rec.clear(); _speaking_until = 0.0; _wait_since = -1.0
	dig.say(("Your wedding carries on. Stand to the left of %s." if _resumed else "Your wedding is about to begin. Go in and stand to the left of %s.") % _name(_bride))
	_resumed = false
	_record("Anon and %s's wedding is starting at the Town Hall." % _name(_bride), [])

func _name(p: Node) -> String:
	var ident: Variant = p.get("identity")
	if ident is Resource and ident.get("display_name") != null: return str(ident.get("display_name"))
	return str(p.get_meta("relationship_id", p.name)).replace("_", " ").capitalize()

func _place_outside(p: Node3D, k: int) -> void:
	var local := OUTSIDE + Vector3((k % 5 - 2) * 1.4, 0, (k / 5) * 1.6)
	var pos := at(local)
	if is_instance_valid(WorldTerrain.instance): pos.y = WorldTerrain.instance.height_at(pos) + 0.1
	var face := (at(ROOM_CENTRE) - pos); face.y = 0.0
	var xf := Transform3D(Basis.looking_at(face.normalized() if face.length() > 0.1 else Vector3.FORWARD, Vector3.UP), pos)
	if p.has_method("reset_motion"): p.reset_motion(xf)
	else: p.global_position = pos

func _marks() -> Array:
	var out: Array = [[_officiant, MARK_OFFICIANT, COUPLE, 2.0], [_bride, MARK_BRIDE, MARK_OFFICIANT, 3.5]]
	for r: Dictionary in _guests: out.append([r.node, r.mark, COUPLE, float(r.get("go_at", 6.0))])
	return out

var _since_move: Dictionary = {}   ## pony -> [last position, seconds without progress]

func _gather(dt: float) -> void:
	_check_left()
	if stage != "gathering": return
	var all_there := true
	var reassert := fmod(_t, 1.0) < dt
	for m: Array in _marks():
		var p: Node3D = m[0]
		if not is_instance_valid(p): continue
		if reassert: _reserve(p, true)
		var target := at(m[1])
		var nav: Node = p.get_node_or_null("Navigator")
		if p.global_position.distance_to(target) > 0.6:
			all_there = false
			if _t < float(m[3]): continue          # waits her turn outside
			if nav != null and _should_walk(p, nav): _walk_to(p, nav, target)
			if nav != null and fmod(_t, 4.0) < dt:
				print("[marry_that_mare] walk: %s %.1f m to go · %s · %s" % [_name(p), p.global_position.distance_to(target), str(nav.get("state")), str(nav.get("reason"))])
			var row: Array = _since_move.get(p, [p.global_position, 0.0])
			if p.global_position.distance_to(row[0]) > 0.4: row = [p.global_position, 0.0]
			else: row[1] = float(row[1]) + dt
			_since_move[p] = row
			if float(row[1]) > 10.0: _snap(p, m[1], m[2]); print("[marry_that_mare] ceremony: %s was stuck: moved to her place" % _name(p))
		else:
			_stand(p, m[2])
	# guests who have arrived say their remark aloud, one after another
	for r: Dictionary in _guests:
		if not bool(r.said) and is_instance_valid(r.node) and (r.node as Node3D).global_position.distance_to(at(r.mark)) < 1.2:
			r.said = true; _remarks.append(r)
	_speak_next_remark()
	var anon_ready := _anon().distance_to(at(MARK_ANON)) < ON_MARK
	if anon_ready and (all_there or _t > GATHER_LIMIT):
		for m: Array in _marks():   # anyone still walking is put in place
			if is_instance_valid(m[0]) and (m[0] as Node3D).global_position.distance_to(at(m[1])) > 0.6: _snap(m[0], m[1], m[2])
		# the officiant waits until every guest has had her say and nopony is talking
		if _wait_since < 0.0: _wait_since = _t
		if _remarks_done() or _t - _wait_since > REMARKS_LIMIT: _begin_speech()

## The game's scene reservation (as its story encounters do): her routines are refused while the
## wedding holds her; only the wedding's own walks (and the AI's small -approach/-stay moves) go.
## The wedding comes first: another scene holding her (a story encounter, another mod's event) is
## released, and her day plans and routines are refused, until the wedding lets her go. Re-asserted
## every second, as a scene may try to take her back.
func _reserve(p: Node3D, on: bool) -> void:
	if not is_instance_valid(p): return
	var nav: Node = p.get_node_or_null("Navigator")
	if nav == null or not nav.has_method("reserve"): return
	if not on: nav.release_reservation(SCENE); return
	var other := str(nav.get("reserved_by"))
	if other != "" and other != SCENE:
		nav.release_reservation(other)
		print("[marry_that_mare] ceremony: %s left %s for the wedding" % [_name(p), other])
	var owners: Array = [OWNER, "kiss", "kissing", "affection"] if p == _bride else [OWNER]   # the kiss runs as "kiss:<id>"
	if stage == "reception": owners.append("ai:")   # her AI may take her along or home (navigator_ownership: model tag ids)
	if str(nav.get("reserved_by")) != SCENE or (nav.get("_reserved_owners") is Array and (nav.get("_reserved_owners") as Array).size() != owners.size()):
		nav.reserve(SCENE, owners)

## The walk is sent once and left alone: every go_to re-plans her route from scratch (pony_navigator
## go_to cancels the running one), and re-sending it every 1.5 s kept them planning and turning
## round instead of walking (wedding test 2026-12-06). Sent again only when she has stopped
## (navigator state 0) for 3 s, or made no progress for 8 s.
var _sent: Dictionary = {}   ## pony -> [time sent, position then]
func _should_walk(p: Node3D, nav: Node) -> bool:
	var row: Variant = _sent.get(p)
	if row == null: return true
	var since := _t - float(row[0])
	if int(nav.get("state")) == 0 and since > 3.0: return true
	if since > 8.0 and p.global_position.distance_to(row[1]) < 1.0: return true
	if since > 8.0: _sent[p] = [_t, p.global_position]   # moving: check progress again later
	return false

func _walk_to(p: Node3D, nav: Node, target: Vector3) -> void:
	_sent[p] = [_t, p.global_position]
	nav.set("command_owner", OWNER)
	nav.go_to(target)

func _stand(p: Node3D, face_local: Vector3) -> void:
	var nav: Node = p.get_node_or_null("Navigator")
	if nav != null: nav.stay()
	var d := at(face_local) - p.global_position; d.y = 0.0
	if d.length() > 0.1 and p.has_method("face_direction"): p.face_direction(d.normalized())

func _snap(p: Node3D, mark: Vector3, face_local: Vector3) -> void:
	var d := at(face_local) - at(mark); d.y = 0.0
	var xf := Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), at(mark))
	if p.has_method("reset_motion"): p.reset_motion(xf)

func _hold(except: Node = null) -> void:
	if fmod(_t, 1.0) > get_process_delta_time(): return
	for m: Array in _marks():
		if not is_instance_valid(m[0]): continue
		_reserve(m[0], true)
		if m[0] != except: _stand(m[0], m[2])

## --- the spoken parts ---------------------------------------------------------------------------
func _begin_speech() -> void:
	stage = "speech"; _t = 0.0
	var gids: Array = _guests.map(func(r: Dictionary) -> String: return str(r.id))
	if not gids.is_empty(): _record("Anon and %s's wedding ceremony has begun at the Town Hall. You're a guest: stay quiet and let the officiant, Anon and %s speak until they kiss, then celebrate." % [_name(_bride), _name(_bride)], gids)
	_greet(_officiant, SPEECH % [_name(_bride), _name(_bride)], func() -> void:
		stage = "vows_anon"; _t = 0.0
		dig.say("Say your vows to %s: press Enter and type them (or speak)." % _name(_bride)))

## Her line through the game's own story-beat queue (director queue_generated_intent, firm: she
## waits her turn, holds the floor, isn't talked over, and is retried if interrupted); `next` once
## it has been spoken to its end. Falls back to her opening turn if the queue isn't there.
var _beat := 0
func _greet(p: Node3D, context: String, next: Callable) -> void:
	var d := _director()
	if d == null or not is_instance_valid(p): next.call(); return
	var id := str(p.get_meta("relationship_id", p.name))
	var ident: Variant = p.get("identity")
	if ident is Resource and ident.get("id") != null: id = str(ident.get("id"))
	_beat += 1
	var key := "mtm:wedding:%s:%d" % [id, _beat]
	var running := stage
	var intent := context.trim_prefix("[Observed situation, not player speech] ")
	if d.has_method("queue_generated_intent") and bool(d.queue_generated_intent(id, intent, key, func() -> bool: return stage == running, func() -> void:
			if stage == running: get_tree().create_timer(0.6).timeout.connect(next), true, true)):
		print("[marry_that_mare] ceremony: %s's turn queued (%s)" % [id, stage]); return
	if not _idle() or not bool(d.begin_player_greeting(id, context)):
		get_tree().create_timer(0.7).timeout.connect(_greet.bind(p, context, next)); return
	_after_speaking(next)

func _after_speaking(next: Callable) -> void:
	await get_tree().create_timer(1.0).timeout
	while not _idle() or (is_instance_valid(_officiant) and _officiant.has_method("is_speaking") and _officiant.is_speaking()) or (is_instance_valid(_bride) and _bride.has_method("is_speaking") and _bride.is_speaking()):
		await get_tree().create_timer(0.4).timeout
	await get_tree().create_timer(0.8).timeout
	if stage != "" : next.call()

func _on_transcript(text: String) -> void:
	if stage != "vows_anon" or text.strip_edges().length() < 3: return
	_vows = text.strip_edges()
	stage = "vows_bride"
	# Whoever the game answers with first, the bride then says her vows.
	_after_speaking(func() -> void:
		_greet(_bride, BRIDE_VOWS % _vows.left(400), func() -> void:
			stage = "pronounce"
			_greet(_officiant, PRONOUNCE % _name(_bride), func() -> void:
				stage = "kiss"; _t = 0.0
				dig.say("Kiss your bride! (K)"))))

## Every 3 minutes without vows, the officiant gently asks again (not while anypony is talking).
func _vows_wait() -> void:
	if _t < VOWS_WAIT or not _idle(): return
	_t = 0.0
	_greet(_officiant, ASK_AGAIN % _name(_bride), func() -> void: dig.say("Say your vows to %s: press Enter and type them (or speak)." % _name(_bride)))

func _watch_kiss() -> void:
	if not is_instance_valid(_bride): return
	var aff: Node = _bride.get_node_or_null("Affection")
	var kissed := aff != null and str(aff.get("kind")) == "kiss"
	if not kissed and _t >= KISS_WAIT:   # failsafe (the Kissing mod off, or no kiss): carry on
		print("[marry_that_mare] ceremony: no kiss after %d s; carrying on" % int(KISS_WAIT))
		kissed = true
	if kissed:
		_flourish()
		var order := _guests.duplicate(); order.shuffle()
		for r: Dictionary in order:   # each in her own voice, quickly one after another
			if is_instance_valid(r.node): _say_queue.append({"node": r.node, "id": str(r.id), "text": str(_cheers.get(r.id, CHEERS[randi() % CHEERS.size()])), "gap": 0.4})
		stage = "after_kiss"; _t = 0.0

## The photo only with consent, and only once the kiss is over.
var _ask: CanvasLayer
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
func _after_kiss() -> void:
	var aff: Node = _bride.get_node_or_null("Affection") if is_instance_valid(_bride) else null
	if aff != null and str(aff.get("kind")) == "kiss": _t = 0.0; return
	if _t < 1.5 or is_instance_valid(_ask): return
	stage = "asking"
	_ask = CanvasLayer.new(); _ask.layer = 96; add_child(_ask)
	var panel := PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER_TOP); panel.position = Vector2(-220, 90); panel.custom_minimum_size = Vector2(440, 0)
	_ask.add_child(panel)
	var box := VBoxContainer.new(); panel.add_child(box)
	var q := Label.new(); q.text = "A wedding photo with %s?" % _name(_bride); q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(q)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; box.add_child(row)
	var yes := Button.new(); yes.text = "Pose for a photo"; row.add_child(yes)
	var no := Button.new(); no.text = "No photo"; row.add_child(no)
	_prev_mouse = Input.mouse_mode; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	yes.pressed.connect(_answer.bind(true)); no.pressed.connect(_answer.bind(false))
	get_tree().create_timer(30.0).timeout.connect(func() -> void: if stage == "asking": _answer(false))

func _answer(pose: bool) -> void:
	if stage != "asking": return
	if is_instance_valid(_ask): _ask.queue_free()
	Input.mouse_mode = _prev_mouse
	if pose:
		stage = "pose"; _t = 0.0; _countdown = 4.5
	else:
		stage = "married"; dig.say("No photo, then.")
		get_tree().create_timer(1.5).timeout.connect(_certificate)

func _pose(dt: float) -> void:
	var before := int(ceil(_countdown - 1.0))
	_countdown -= dt
	var shown := int(ceil(_countdown - 1.0))
	if shown != before and shown >= 1 and shown <= 3: dig.say("Smile! %d…" % shown)
	if is_instance_valid(_bride):
		var d := at(PHOTO_SPOT) - _bride.global_position; d.y = 0.0
		if _bride.has_method("face_direction"): _bride.face_direction(d.normalized())
	if _countdown <= 0.0:
		stage = "married"
		_take_photo()

## --- photo, certificate, marriage ----------------------------------------------------------------
func _take_photo() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(1024, 768); vp.world_3d = get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new(); cam.fov = 40.0; vp.add_child(cam); add_child(vp)
	cam.global_transform = Transform3D(Basis.IDENTITY, at(PHOTO_SPOT))
	cam.look_at(at(COUPLE + Vector3(0, 0.9, 0)), Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	var photo := ""
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
		photo = "%x-%04x" % [int(Time.get_unix_time_from_system()), randi() & 0xffff]
		if REGISTRY.write_png(img, "art_%s.png" % photo):
			REGISTRY.add_art(photo, "L", "Our wedding day", REGISTRY.KIND_PHOTO); REGISTRY.mark_printed(photo)
			C.grant(get_tree(), "art:" + photo)
		else: photo = ""
	dig.say("Click! The wedding photo is in your briefcase, framed and ready to hang.")
	await get_tree().create_timer(3.0).timeout
	_certificate()

func _certificate() -> void:
	var wd := w()
	var vp := SubViewport.new(); vp.size = Vector2i(768, 1024); vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(vp)
	var bg := ColorRect.new(); bg.color = Color(0.95, 0.9, 0.78); bg.size = Vector2(768, 1024); vp.add_child(bg)
	var frame := Panel.new(); frame.position = Vector2(30, 30); frame.size = Vector2(708, 964)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0, 0, 0, 0); sb.border_color = Color(0.72, 0.55, 0.2); sb.set_border_width_all(6)
	sb.corner_radius_top_left = 18; sb.corner_radius_top_right = 18; sb.corner_radius_bottom_left = 18; sb.corner_radius_bottom_right = 18
	frame.add_theme_stylebox_override("panel", sb); vp.add_child(frame)
	var off := str(wd.get("officiant", ""))
	var sign := API.officiant_name(off)
	var lines := [["Certificate of Marriage", 54, 110], ["~ Ponyville Town Hall ~", 26, 190], ["This certifies that", 28, 330],
		["Anon", 52, 400], ["and", 28, 480], [_name(_bride), 52, 550], ["were joined in marriage", 28, 650], ["on %s, before friends and family." % C.day_label(int(wd.get("day", 0))), 26, 700],
		["Officiated by %s" % sign, 30, 860]]
	for l: Array in lines:
		var lab := Label.new(); lab.text = l[0]; lab.add_theme_font_size_override("font_size", int(l[1]))
		lab.add_theme_color_override("font_color", Color(0.3, 0.18, 0.1)); lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.size = Vector2(768, 80); lab.position = Vector2(0, float(l[2]) - 40.0); vp.add_child(lab)
	var heart := Label.new(); heart.text = "♥"; heart.add_theme_font_size_override("font_size", 64); heart.add_theme_color_override("font_color", Color(0.85, 0.3, 0.45))
	heart.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; heart.size = Vector2(768, 90); heart.position = Vector2(0, 740); vp.add_child(heart)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image(); vp.queue_free()
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
		var id := "%x-%04x" % [int(Time.get_unix_time_from_system()), randi() & 0xffff]
		if REGISTRY.write_png(img, "art_%s.png" % id):
			REGISTRY.add_art(id, "P", "Marriage certificate")
			C.grant(get_tree(), "art:" + id)
	_married()

func _married() -> void:
	var wd := w()
	var bride := str(wd.get("bride", ""))
	C.state()["wed"] = true; C.state()["wife"] = bride
	wd["status"] = "done"; C.save()
	var runtime: Variant = _bride.get_meta("relationship_runtime") if is_instance_valid(_bride) and _bride.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds != null and not (bonds.has_method("agree") and bool(bonds.agree(bride, "marriage"))):
		var r: Dictionary = bonds.record_for(bride); r["stage"] = "married"; bonds._save(bride, r)
	dig.say("You and %s are married! Your marriage certificate is in your briefcase." % _name(_bride))
	_record("Anon and %s were married at the Ponyville Town Hall, officiated by %s, before their friends." % [_name(_bride), API.officiant_name(str(wd.get("officiant", "")))], [])
	if API.inst != null: API.inst.married.emit(bride)
	_record("You married Anon today at the Town Hall. He said his vows to you: \"%s\"." % _vows.left(300), [bride])
	if is_instance_valid(cake) and cake.has_cake():
		stage = "cake"; _t = 0.0
		cake.start_cutting(_start_reception)
	else: _start_reception()

func _check_left() -> void:
	if not is_instance_valid(hall): return
	var d := _anon().distance_to(at(ROOM_CENTRE))
	if not _entered:
		if d < 6.0: _entered = true
		return
	if d <= LEAVE_M: return
	var wd := w(); var bride := str(wd.get("bride", ""))
	wd["status"] = "abandoned"; C.save()
	var runtime: Variant = _bride.get_meta("relationship_runtime") if is_instance_valid(_bride) and _bride.has_meta("relationship_runtime") else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds != null:
		var r: Dictionary = bonds.record_for(bride); r["trust"] = maxf(0.0, float(r.get("trust", 0.0)) - 40.0); bonds._save(bride, r)
	var game: Variant = Mods.get("game")
	var imp: Variant = game.world_context.get("impressions") if is_instance_valid(game) and game.get("world_context") != null else null
	if imp != null and imp.has_method("commit"): imp.commit(bride, {"friendship": -30}, "mtm_abandoned_%d" % C.today())
	_record("Anon walked out of his own wedding and left %s standing at the altar in front of everypony." % _name(_bride), [])
	_record("Anon abandoned you at the altar in front of all your friends. You are furious with him, humiliated and hurt.", [bride])
	dig.say("You walked out of your own wedding. %s is furious. You'll have to book it again, if she'll still have you." % _name(_bride))
	_release()

## Everyone goes back to their day: the reservation is released and the wedding's own walk/stay
## command is dropped, so their routines (which wait while another owner holds them) take over.
func _release() -> void:
	var everyone: Array = _marks().map(func(m: Array) -> Node: return m[0])
	stage = ""
	_release_in_twos(everyone)
	_hide_chest(false)
	# the decor stays up for the rest of the day, then goes
	var t := get_tree().create_timer(600.0)
	t.timeout.connect(func() -> void: if is_instance_valid(root): root.queue_free())
	_watch_exit(everyone)

## The hall's door lets one pony through at a time (house_travel.gd door queue): they're let go two
## at a time, 6 s apart, so the queue keeps moving instead of everypony jamming the doorway.
func _release_in_twos(ponies: Array) -> void:
	for i in ponies.size():
		var p: Variant = ponies[i]
		if is_instance_valid(p):
			_reserve(p, false)
			var nav: Node = (p as Node).get_node_or_null("Navigator")
			if nav != null and str(nav.get("command_owner")) == OWNER: nav.set("command_owner", "")
		if i % 2 == 1 and i < ponies.size() - 1:
			await get_tree().create_timer(6.0).timeout
			if not is_inside_tree(): return

## For a minute after the wedding lets them go: anypony whose door path is blocked is logged with
## what stands in the hall's doorway (diagnostics).
func _watch_exit(ponies: Array) -> void:
	var travel: Script = load("res://world/characters/navigation/house_travel.gd")
	var home: Node3D = travel.house_at(get_tree(), at(ROOM_CENTRE)) if travel != null else null
	for i in 12:
		await get_tree().create_timer(5.0).timeout
		for p: Variant in ponies:
			if not is_instance_valid(p): continue
			var nav: Node = (p as Node).get_node_or_null("Navigator")
			var why := str(nav.get("reason")) if nav != null else ""
			var inside := home != null and home.has_method("contains") and bool(home.contains((p as Node3D).global_position))
			if not inside: continue
			var stuck := "obstructed" in why.to_lower() or "blocked" in why.to_lower()
			print("[marry_that_mare] leaving: %s still inside (state %s, %s)%s" % [_name(p), str(nav.get("state")) if nav else "?", why, ("; in the doorway: " + _doorway_contents(home, p)) if stuck else ""])

func _doorway_contents(home: Node3D, me: Node) -> String:
	if home == null or not home.has_method("inside"): return "?"
	var names := PackedStringArray()
	for spot: Vector3 in [home.inside(), home.outside() if home.has_method("outside") else home.inside()]:
		var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 1.0; q.shape = s
		q.transform = Transform3D(Basis(), spot + Vector3.UP * 0.6); q.collide_with_areas = false
		for hit: Dictionary in get_viewport().world_3d.direct_space_state.intersect_shape(q, 16):
			var c: Object = hit.collider
			if c == me or c == null: continue
			var n := str((c as Node).name) if c is Node else str(c)
			if not n in names: names.append(n)
	return ", ".join(names) if not names.is_empty() else "nothing"

## --- decor --------------------------------------------------------------------------------------
func _build_decor() -> void:
	if is_instance_valid(root): root.queue_free()
	root = Node3D.new(); root.name = "MTMWeddingDecor"; add_child(root); root.global_transform = _frame()
	var white := _mat(Color(0.96, 0.94, 0.9)); var pink := _mat(Color(0.95, 0.55, 0.7)); var green := _mat(Color(0.25, 0.5, 0.22))
	var wood := _mat(Color(0.92, 0.9, 0.86))
	var R := 1.2; var H := 2.0
	var post := CylinderMesh.new(); post.top_radius = 0.07; post.bottom_radius = 0.07; post.height = H; post.radial_segments = 10
	for sx: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new(); mi.mesh = post; mi.material_override = wood; root.add_child(mi); mi.position = Vector3(sx * R, FLOOR + H * 0.5, ARCH_Z)
	var path: Array = []
	for i in 20: path.append(Vector3(-R, FLOOR + i * 0.1, ARCH_Z))
	for i in 25:
		var a := PI * i / 24.0; path.append(Vector3(cos(a) * R, FLOOR + H + sin(a) * R * 0.7, ARCH_Z))
	for i in 20: path.append(Vector3(R, FLOOR + H - i * 0.1, ARCH_Z))
	for i in range(20, 44):
		var seg := CylinderMesh.new(); var p0: Vector3 = path[i]; var p1: Vector3 = path[i + 1]
		seg.top_radius = 0.06; seg.bottom_radius = 0.06; seg.height = p0.distance_to(p1) + 0.02; seg.radial_segments = 8
		var mi := MeshInstance3D.new(); mi.mesh = seg; mi.material_override = wood; root.add_child(mi)
		mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (p1 - p0).normalized())), (p0 + p1) * 0.5)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var flowers: Array = []; var leaves: Array = []
	for p: Vector3 in path:
		for k in 3:
			var off := Vector3(rng.randf_range(-0.13, 0.13), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.12, 0.12))
			if rng.randf() < 0.75: flowers.append([p + off, rng.randf_range(0.05, 0.085), rng.randf() < 0.33])
			else: leaves.append([p + off, rng.randf_range(0.04, 0.07)])
	_spheres(flowers.filter(func(f: Array) -> bool: return not f[2]), white)
	_spheres(flowers.filter(func(f: Array) -> bool: return f[2]), pink)
	_spheres(leaves, green)
	# the petal aisle, from the entrance to the couple
	var petals: Array = [[], []]
	for i in 900:
		var x := rng.randfn(0.0, 0.32); if absf(x) > 0.65: continue
		petals[0 if rng.randf() < 0.65 else 1].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(x, FLOOR + 0.006, rng.randf_range(-1.7, 4.6))))
	for j in 2:
		var q := QuadMesh.new(); q.size = Vector2(0.07, 0.06); q.orientation = PlaneMesh.FACE_Y
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = (petals[j] as Array).size()
		for k in mm.instance_count: mm.set_instance_transform(k, petals[j][k])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = pink if j == 0 else white
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mmi)

func _spheres(list: Array, m: Material) -> void:
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 8; s.rings = 4
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = s; mm.instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * float(list[i][1])), list[i][0]))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = m; root.add_child(mmi)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.7; return m

## The hall's chest, hidden for the wedding (any node inside the room named or made from a chest).
func _hide_chest(hide: bool) -> void:
	if not hide:
		for n: Variant in _chest_hidden:
			if is_instance_valid(n): (n as Node3D).visible = true
		_chest_hidden.clear(); return
	var centre := at(ROOM_CENTRE)
	for n: Node in get_tree().root.find_children("*", "Node3D", true, false):
		var key := (String(n.name) + " " + n.scene_file_path).to_lower()
		if not ("chest" in key or "trunk" in key): continue
		if (n as Node3D).global_position.distance_to(centre) > 7.0 or not (n as Node3D).visible: continue
		(n as Node3D).visible = false; _chest_hidden.append(n)
		print("[marry_that_mare] ceremony: hid ", n.get_path())

## --- flourish -----------------------------------------------------------------------------------
func _flourish() -> void:
	var off := str(w().get("officiant", ""))
	var p := CPUParticles3D.new(); add_child(p)
	p.one_shot = true; p.explosiveness = 0.85; p.lifetime = 3.0
	var q := QuadMesh.new(); p.mesh = q
	var m := StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true
	match off:
		"celestia":
			p.global_position = at(COUPLE + Vector3(0, 2.6, -0.6)); p.amount = 90; q.size = Vector2(0.12, 0.12)
			p.direction = Vector3.DOWN; p.spread = 180.0; p.initial_velocity_min = 2.5; p.initial_velocity_max = 4.0; p.gravity = Vector3.ZERO; p.damping_min = 2.0; p.damping_max = 3.0
			m.albedo_texture = DIG._star_texture(); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			p.color = Color(1.0, 0.82, 0.35)
			var light := OmniLight3D.new(); light.light_color = Color(1.0, 0.85, 0.5); light.omni_range = 9.0; light.light_energy = 0.0
			add_child(light); light.global_position = p.global_position
			var tw := create_tween(); tw.tween_property(light, "light_energy", 3.0, 0.4); tw.tween_property(light, "light_energy", 0.0, 2.5); tw.tween_callback(light.queue_free)
		"luna":
			p.global_position = at(COUPLE + Vector3(0, 3.6, 0)); p.amount = 70; q.size = Vector2(0.1, 0.1); p.lifetime = 4.0; p.explosiveness = 0.3
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(2.5, 0.2, 2.0)
			p.direction = Vector3.DOWN; p.spread = 10.0; p.initial_velocity_min = 0.4; p.initial_velocity_max = 0.8; p.gravity = Vector3(0, -0.3, 0)
			m.albedo_texture = DIG._star_texture(); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			p.color = Color(0.6, 0.75, 1.0)
		_:
			p.global_position = at(COUPLE + Vector3(0, 1.6, 0)); p.amount = 140; q.size = Vector2(0.05, 0.035); p.lifetime = 3.5
			p.direction = Vector3.UP; p.spread = 50.0; p.initial_velocity_min = 3.0; p.initial_velocity_max = 5.0; p.gravity = Vector3(0, -2.5, 0); p.damping_min = 0.5; p.damping_max = 1.0
			m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED; m.cull_mode = BaseMaterial3D.CULL_DISABLED
			p.angular_velocity_min = -360.0; p.angular_velocity_max = 360.0
			var ramp := Gradient.new(); ramp.colors = PackedColorArray([Color(1, 0.4, 0.6), Color(0.4, 0.8, 1), Color(1, 0.9, 0.3), Color(0.6, 1, 0.5), Color(0.9, 0.6, 1)])
			p.color_initial_ramp = ramp
	p.material_override = m
	p.emitting = true
	get_tree().create_timer(6.0).timeout.connect(p.queue_free)

## --- guests' remarks: one AI request for all of them, guided by the wedding and each persona ------
func _ask_guest_lines() -> void:
	_lines.clear()
	var director := _director()
	if director == null or _guests.is_empty() or not director.has_method("_llm_section"): return
	if not is_instance_valid(_llm):
		_llm = LLM.new(); _llm.name = "MTMGuestLlm"; add_child(_llm)
	if _llm.has_method("configure"): _llm.configure(director._llm_section())
	var post := get_tree().get_first_node_in_group("letter_post")
	var who: Array = []
	for r: Dictionary in _guests:
		var persona := str(post.persona(r.id)) if post != null and post.has_method("persona") else ""
		var relation := " (the bride's family)" if bool(r.get("family", false)) else ""
		who.append("- %s (id %s)%s: %s" % [_name(r.node), r.id, relation, persona.left(320).replace("\n", " ")])
	var user := "The wedding of Anon (a human, the groom) and %s, officiated by %s, at the Ponyville Town Hall. A white-and-pink flower arch, a petal aisle. The guests:\n%s" % [_name(_bride), _name(_officiant), "\n".join(who)]
	var ok: bool = _llm.complete(GUEST_SYSTEM, [{"role": "user", "content": user}], func(reply: String, error: String) -> void:
		if not error.is_empty(): print("[marry_that_mare] ceremony: guest lines failed: ", error); return
		var text := reply.strip_edges()
		var a := text.find("{"); var b := text.rfind("}")
		if a < 0 or b <= a: return
		var parsed: Variant = JSON.parse_string(text.substr(a, b - a + 1))
		if parsed is Dictionary:
			for k: Variant in parsed:
				var v: Variant = parsed[k]
				if v is String: _lines[str(k)] = _clean(v); continue
				if not v is Dictionary: continue
				if v.get("remark") is String: _lines[str(k)] = _clean(v.remark)
				if v.get("cheer") is String: _cheers[str(k)] = _clean(v.cheer)
				if v.get("party") is Array: _party[str(k)] = (v.party as Array).map(func(x: Variant) -> String: return _clean(str(x)))
		print("[marry_that_mare] ceremony: %d guest lines ready" % _lines.size()))
	if not ok: print("[marry_that_mare] ceremony: guest lines not requested (AI busy)")

## --- guests speak in turn ------------------------------------------------------------------------
## Each remark is spoken in her own voice (the game's voice setting: Ponese, or TTS if set up),
## through the director's speech engine as the Fishing mod's comments are, with the words over her
## head; the next guest waits until she has finished. Not while the AI is talking.
var _remarks: Array = []
var _speaking_until := 0.0
var _wait_since := -1.0
const REMARKS_LIMIT := 120.0   # failsafe: a stuck voice can't hold the wedding forever

func _remarks_done() -> bool:
	if not _remarks.is_empty(): return false
	if Time.get_ticks_msec() / 1000.0 < _speaking_until: return false
	for r: Dictionary in _guests:
		if not is_instance_valid(r.node): continue
		if not bool(r.said): return false
		if r.node.has_method("is_speaking") and r.node.is_speaking(): return false
	return _idle()
func _speak_next_remark() -> void:
	if _remarks.is_empty() or stage != "gathering": return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _speaking_until: return
	for r: Dictionary in _guests:
		if is_instance_valid(r.node) and r.node.has_method("is_speaking") and r.node.is_speaking(): return
	if not _idle(): return
	var r: Dictionary = _remarks.pop_front()
	if not is_instance_valid(r.node): return
	var text := str(_lines.get(r.id, COMMENTS[randi() % COMMENTS.size()]))
	_speaking_until = now + 2.5 + text.length() * 0.06   # until her voice starts (is_speaking then holds the rest)
	_overhead(r.node, text)
	_voice(r.node, str(r.id), text)

func _voice(p: Node3D, id: String, text: String) -> void:
	var d := _director()
	var tts: Variant = d.get("tts") if d != null else null
	if not is_instance_valid(tts) or not tts.has_method("synthesize_profile"): return
	var cast: Variant = d.get("characters")
	if not cast is Dictionary or not (cast as Dictionary).has(id): return
	var profile: Dictionary = cast[id].get("profile", {})
	tts.synthesize_profile(text, profile, "happy", func(path: String, error: String) -> void:
		if error != "" or path.is_empty() or not is_instance_valid(p) or not p.has_method("say"): return
		if not _idle(): return
		p.say(path, text))

## --- spoken lines after the vows (cheers, the reception): one at a time, like the remarks ---------
var _say_queue: Array = []   ## [{node, id, text, gap}]
func _speak_queued() -> void:
	if _say_queue.is_empty(): return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _speaking_until: return
	for m: Array in _marks():
		var p: Variant = m[0]
		if is_instance_valid(p) and p.has_method("is_speaking") and p.is_speaking(): return
	if not _idle(): return
	var q: Dictionary = _say_queue.pop_front()
	if not is_instance_valid(q.node): return
	var text := str(q.text)
	_speaking_until = now + float(q.get("gap", 1.5)) + text.length() * 0.05
	_overhead(q.node, text)
	_voice(q.node, str(q.id), text)

## --- cider: one table with 3 real kegs and 6 empty mugs (the kegs and mugs stay until used up) ---
## From the real hall (assets/ceremony_layout.blend, CIDER_* proxies; approved renders
## renders/mtm_cider_table_v3.png and mtm_cider_table_top_v3.png, 2026-12-07): a 1.5 x 0.55 m wooden
## table, 0.6 m high, along the side wall between two guests, ~0.45 m clear of the wall and well
## away from the doors (kegs by the doors sat on the hall's own door path: "House passage
## obstructed"). Kegs along the back (wall side), frozen once settled; mugs in a row in front.
const TABLE := Vector3(2.893, FLOOR, 2.847)
const TABLE_YAW := 40.0
const TABLE_SIZE := Vector3(1.5, 0.6, 0.55)
const KEG_ALONG := [-0.5, 0.0, 0.5]
const MUG_ALONG := [-0.6, -0.36, -0.12, 0.12, 0.36, 0.6]
const KEG_ID := "goods:cider-keg"
const MUG_EMPTY := "food-empty:sweet-apple-acres-cider"
const MUG_FULL := "food:sweet-apple-acres-cider"
## Spots on the table top in hall-local space: `along` the table, `across` (+ = towards the wall).
static func _table_spot(along: float, across: float, up: float) -> Vector3:
	return TABLE + Basis(Vector3.UP, deg_to_rad(TABLE_YAW)) * Vector3(along, TABLE_SIZE.y + up, across)
## Where the kegs stand (floor level, for the guests' walks to them).
var KEGS: Array:
	get: return KEG_ALONG.map(func(a: float) -> Vector3: return _table_spot(a, 0.12, -TABLE_SIZE.y))

func _place_drinks() -> void:
	var wd := w()
	if bool(wd.get("drinks_placed", false)): return
	var b := C.briefcase(get_tree())
	if b == null or not b.has_method("spawn_owned_drop"): return
	var kegs: Array = []
	for a: float in KEG_ALONG:
		var keg: RigidBody3D = b.spawn_owned_drop(KEG_ID, Transform3D(Basis(), at(_table_spot(a, 0.12, 0.05))))
		if keg != null: kegs.append(keg)
	for a: float in MUG_ALONG:
		b.spawn_owned_drop(MUG_EMPTY, Transform3D(Basis(), at(_table_spot(a, -0.15, 0.05))))
	wd["drinks_placed"] = true; C.save()
	print("[marry_that_mare] ceremony: 3 cider kegs and 6 mugs put out on the cider table")
	# let them settle on the table top, then hold the kegs there (still pourable)
	await get_tree().create_timer(1.5).timeout
	for keg: Variant in kegs:
		if is_instance_valid(keg): (keg as RigidBody3D).freeze = true

## The cider table: part of the decor, so it's built whenever the decor is (a reload included);
## the kegs and mugs on it are world items, put out only once.
func _build_mug_stand() -> void:
	var table := StaticBody3D.new(); table.name = "MTMCiderTable"; root.add_child(table)
	table.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(TABLE_YAW)), TABLE + Vector3.UP * TABLE_SIZE.y * 0.5)
	var mi := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = TABLE_SIZE; mi.mesh = box
	mi.material_override = _mat(Color(0.55, 0.36, 0.2)); table.add_child(mi)
	var cs := CollisionShape3D.new(); var shape := BoxShape3D.new(); shape.size = TABLE_SIZE; cs.shape = shape; table.add_child(cs)

## --- the reception ----------------------------------------------------------------------------
const RECEPTION_HOURS := 3.0
static var AI_MOVE := RegEx.create_from_string("^t\\d+-\\d+-[a-z_]+$")
var _rec: Dictionary = {}          ## pony -> {mode, until, next_at, target, drinks, id}
var _rec_end := 0.0                ## in-game hours (day * 24 + hours)
var _chat_at := 0.0
var _left_noted := false
var _facts_hooked: Node

func _game_hours() -> float:
	var clock := get_node_or_null("/root/TimeOfDay")
	return float(clock.day) * 24.0 + float(clock.hours) if clock != null else 0.0

func _start_reception() -> void:
	stage = "reception"; _t = 0.0
	_rec_end = _game_hours() + RECEPTION_HOURS
	_chat_at = 8.0; _left_noted = false
	for m: Array in _marks():
		var p: Variant = m[0]
		if not is_instance_valid(p): continue
		_rec[p] = {"mode": "", "until": 0.0, "next_at": randf_range(2.0, 10.0), "target": Vector3.ZERO, "drinks": 0, "id": _pid(p)}
	var gids: Array = _guests.map(func(r: Dictionary) -> String: return str(r.id))
	_record("Anon and %s's wedding ceremony is over; it's the reception now at the Town Hall. Chat, mingle, congratulate them and have a cider from the kegs." % _name(_bride), gids + [_pid(_bride), _pid(_officiant)])
	var with_cake: bool = is_instance_valid(cake) and cake.has_cake()
	if with_cake: cake.reception_started(_rec.size())
	dig.say("The reception has begun! Mingle, grab a cider from the kegs%s." % (" and a slice of cake" if with_cake else ""))
	var facts: Node = get_tree().get_first_node_in_group("mechanics_facts")
	if facts != null and facts != _facts_hooked and facts.has_method("subscribe"):
		_facts_hooked = facts
		facts.subscribe(PackedStringArray(["gave"]), _on_gave)

func _pid(p: Node) -> String:
	var ident: Variant = p.get("identity") if is_instance_valid(p) else null
	if ident is Resource and ident.get("id") != null: return str(ident.get("id"))
	return str(p.get_meta("relationship_id", p.name)) if is_instance_valid(p) else ""

## A full mug Anon hands a guest counts as a drink (hand_feeding.gd's "gave" fact).
func _on_gave(row: Dictionary) -> void:
	if stage != "reception" or str(row.get("actor", "")) != "player" or str(row.get("item", "")) != MUG_FULL: return
	for p: Variant in _rec:
		if is_instance_valid(p) and str(_rec[p].id) == str(row.get("target", "")): _drink(p); return

func _reception(dt: float) -> void:
	if _game_hours() >= _rec_end: _end_reception(); return
	_reception_left()
	for p: Variant in _rec.keys():
		if not is_instance_valid(p): _rec.erase(p); continue
		_rec_tick(p as Node3D, _rec[p])
	if is_instance_valid(cake): cake.serve_tick(_t)
	if _t >= _chat_at: _chat_at = _t + randf_range(14.0, 24.0); _party_line()
	if fmod(_t, 10.0) < get_process_delta_time(): _log_routes()

## Diagnostics: each pony's reception mode and the game's route state for her.
func _log_routes() -> void:
	var parts := PackedStringArray()
	for p: Variant in _rec:
		if not is_instance_valid(p): continue
		var r: Dictionary = _rec[p]
		var nav: Node = (p as Node).get_node_or_null("Navigator")
		var gap := (p as Node3D).global_position.distance_to(r.target) if str(r.mode) == "walk" else 0.0
		parts.append("%s %s%s [%s %s]" % [str(r.id), str(r.mode), (" %.1fm" % gap) if str(r.mode) == "walk" else "", str(nav.get("state")) if nav else "?", str(nav.get("reason")) if nav else ""])
	print("[marry_that_mare] reception routes: ", " | ".join(parts))

func _rec_tick(p: Node3D, r: Dictionary) -> void:
	var nav: Node = p.get_node_or_null("Navigator")
	var owner := str(nav.get("command_owner")) if nav != null else ""
	if AI_MOVE.search(owner) != null and not owner.ends_with("-approach") and not owner.ends_with("-stay") and not owner.ends_with("-stand"):
		_rec.erase(p); _reserve(p, false)   # following Anon, going home...: she leaves the reception
		print("[marry_that_mare] reception: %s leaves (%s)" % [str(r.id), owner])
		return
	if fmod(_t, 1.0) < get_process_delta_time(): _reserve(p, true)
	if is_instance_valid(cake) and cake.is_server(p): return   # Pinkie handing out the cake (cake.gd)
	match str(r.mode):
		"walk":
			var near := p.global_position.distance_to(r.target) < 0.9
			if near or _t > float(r.until):
				if nav != null: nav.stay()
				if str(r.get("goal", "")) == "keg":
					r.mode = "drink"; r.until = _t + 4.0
					_face(p, r.get("keg", r.target))
				elif str(r.get("goal", "")) == "cake":
					r.mode = "eat"; r.until = _t + 4.0
					_face(p, at(cake.TABLE))
				else:
					r.mode = "chat"; r.until = _t + randf_range(10.0, 22.0); r.next_at = r.until
					var other := _nearest_other(p)
					if other != null: _face(p, other.global_position)
		"drink":
			if _t >= float(r.until): _drink(p); r.mode = "chat"; r.next_at = _t + randf_range(4.0, 10.0)
		"eat":
			if _t >= float(r.until): cake.take_slice(p, str(r.id)); r.mode = "chat"; r.next_at = _t + randf_range(4.0, 10.0)
		_:
			if _t < float(r.next_at): return
			# drift to a little group, or go for a cider (less often once she's had a few)
			var keg_chance := 0.3 if int(r.drinks) < 3 else 0.18
			var go_keg := false
			# no Pinkie to hand it out: they help themselves to a slice (once each)
			if is_instance_valid(cake) and not cake.serving() and cake.slices_left() and not cake.had(str(r.id)) and randf() < 0.35:
				var front := at(cake.front_local(randf_range(-0.5, 0.5)))
				if _clear_line(p.global_position, front):
					r.goal = "cake"; r.target = front; go_keg = true
			if not go_keg and p != _officiant and randf() < keg_chance:
				var k: Vector3 = KEGS[randi() % KEGS.size()]
				var front := at(k.lerp(ROOM_CENTRE, 0.7 / maxf(0.01, k.distance_to(ROOM_CENTRE))))
				if _clear_line(p.global_position, front):
					r.goal = "keg"; r.keg = at(k); r.target = front; go_keg = true
			if not go_keg:
				var spot := _mingle_spot(p)
				if not spot.is_finite(): r.next_at = _t + 4.0; return   # nowhere clear right now: stay a little
				r.goal = "mingle"; r.target = spot
			r.mode = "walk"; r.until = _t + 25.0
			if nav != null: _walk_to(p, nav, r.target)

func _face(p: Node3D, where: Vector3) -> void:
	var d := where - p.global_position; d.y = 0.0
	if d.length() > 0.1 and p.has_method("face_direction"): p.face_direction(d.normalized())

func _nearest_other(p: Node3D) -> Node3D:
	var best: Node3D = null; var bd := INF
	for q: Variant in _rec:
		if q == p or not is_instance_valid(q): continue
		var dd := (q as Node3D).global_position.distance_to(p.global_position)
		if dd < bd: bd = dd; best = q
	return best

## Beside another pony (a little group), kept inside the room, and only where the straight walk
## there is clear: inside a building the game walks straight lines and, when furniture is in the
## way, detours back to the spot inside the door (house_routing.gd), so a blocked spot sends her to
## the doorway. Up to 8 tries; INF when none is clear.
func _mingle_spot(p: Node3D) -> Vector3:
	var others: Array = _rec.keys().filter(func(q: Variant) -> bool: return q != p and is_instance_valid(q))
	for attempt in 8:
		var base := at(ROOM_CENTRE)
		if not others.is_empty(): base = (others[randi() % others.size()] as Node3D).global_position
		var a := randf() * TAU
		var spot := base + Vector3(cos(a), 0, sin(a)) * randf_range(0.9, 1.4)
		var local := _frame().affine_inverse() * spot
		var flat := Vector2(local.x - ROOM_CENTRE.x, local.z - ROOM_CENTRE.z)
		if flat.length() > 3.6: flat = flat.normalized() * 3.6
		spot = at(Vector3(ROOM_CENTRE.x + flat.x, FLOOR, ROOM_CENTRE.z + flat.y))
		if _clear_line(p.global_position, spot): return spot
	return Vector3.INF

## The game's own indoor line test (house_routing.gd _blocked_line): a 0.22 m sphere at chest
## height (0.5 m over the floor) swept along the line against layer 1 (walls, furniture, the table).
func _clear_line(a: Vector3, b: Vector3) -> bool:
	var level := at(Vector3(0, FLOOR, 0)).y + 0.5
	var shape := SphereShape3D.new(); shape.radius = 0.22
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = shape; q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, Vector3(a.x, level, a.z))
	q.motion = Vector3(b.x - a.x, 0, b.z - a.z)
	var motion := get_viewport().world_3d.direct_space_state.cast_motion(q)
	return not (motion.size() == 2 and motion[0] < 0.999)

## A cup of cider: she gets tipsier (a blush, tipsier lines, and her AI knows how many she's had).
func _drink(p: Node3D) -> void:
	var r: Dictionary = _rec.get(p, {})
	if r.is_empty(): return
	r.drinks = int(r.drinks) + 1
	var ex: Variant = p.get("expressions")
	if int(r.drinks) >= 2 and ex != null and ex.has_method("fluster"): ex.fluster(3.0 + float(r.drinks))
	var n := int(r.drinks)
	if n == 2: _record("You've had a couple of ciders at Anon's wedding reception and you're feeling tipsy and giggly.", [str(r.id)])
	elif n == 4: _record("You've had a lot of cider at Anon's wedding reception: you're quite drunk, wobbly and silly.", [str(r.id)])
	print("[marry_that_mare] reception: %s had cider no. %d" % [str(r.id), n])

func _tipsy(p: Node3D) -> int:
	var n := int((_rec.get(p, {}) as Dictionary).get("drinks", 0))
	return 0 if n < 2 else (1 if n < 4 else 2)

## Now and then one guest says a line aloud (her AI-written one for how much she's had).
func _party_line() -> void:
	var pool: Array = _guests.filter(func(g: Dictionary) -> bool: return is_instance_valid(g.node) and _party.has(g.id) and str((_rec.get(g.node, {}) as Dictionary).get("mode", "")) != "walk")
	if pool.is_empty(): return
	var g: Dictionary = pool[randi() % pool.size()]
	var lines: Array = _party[g.id]
	if lines.is_empty(): return
	var i := mini(_tipsy(g.node), lines.size() - 1)
	var text := str(lines[i])
	lines.remove_at(i)
	_say_queue.append({"node": g.node, "id": str(g.id), "text": text, "gap": 1.5})

## Anon leaving the reception is fine, but she comments on it when she next sees him.
const LEFT_RECEPTION := "Anon slipped away from your wedding reception at the Town Hall before it was over. When you next see him, bring it up in your own voice and manner (hurt, teasing, curious or understanding, as fits you). One or two sentences."
func _reception_left() -> void:
	if _left_noted or _anon().distance_to(at(ROOM_CENTRE)) <= LEAVE_M: return
	_left_noted = true
	var id := _pid(_bride)
	_record("Anon left your wedding reception early.", [id])
	var d := _director()
	if d != null and d.has_method("queue_generated_intent"):
		d.queue_generated_intent(id, LEFT_RECEPTION, "mtm:reception_left:%d" % Time.get_ticks_msec(), func() -> bool: return true, func() -> void: pass, true, false)
	print("[marry_that_mare] reception: Anon left early; %s will mention it" % id)

func _end_reception() -> void:
	dig.say("The reception winds down and the guests head home.")
	_record("Anon and %s's wedding reception at the Town Hall has finished." % _name(_bride), [])
	_rec.clear(); _say_queue.clear()
	_release()

## --- small helpers -------------------------------------------------------------------------------
## The wedding's lines over her head (wedding_lines.gd): always there, even when Anon looks away (no
## bottom caption); several from one pony stack, the newest on top.
func _overhead(p: Node3D, text: String) -> void:
	if not is_instance_valid(p) or text.strip_edges().is_empty(): return
	LINES.for_pony(self, p).push(text)

func _record(text: String, witnesses: Array) -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if context == null: return
	var who: Array = witnesses
	if who.is_empty() and director != null and director.get("characters") is Dictionary: who = (director.characters as Dictionary).keys()
	context.record("event", text, who, ["player"])

## Test tools.
func start_now() -> void:
	booking.book_now()
	var wd := w(); wd["started"] = false; force = true
func skip_to_kiss() -> void:
	if stage in ["speech", "vows_anon", "vows_bride", "pronounce"]: stage = "kiss"; dig.say("Test: kiss your bride! (K)")
func skip_kiss() -> void:
	if stage == "kiss": _flourish(); stage = "after_kiss"; _t = 0.0
