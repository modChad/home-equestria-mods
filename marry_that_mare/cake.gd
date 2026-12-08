extends Node
## Marry that Mare: the wedding cake (planned 2026-12-08).
## Ordering: once a wedding is booked, up to the day before, Pinkie Pie bakes the cake. She brings
##   it up herself the first time Anon is near her after the booking (her AI, one line), and her
##   lore line says what she'll do. Anon asks about a cake and she agrees: free when they're best
##   friends (or she's the bride), otherwise 100 bits through the Pay option (extra is refunded).
## No order: no cake, unless Pinkie is the bride or a guest (family included): then she brings one
##   anyway, free.
## At the wedding the cake stands on its own round table at the front right of the hall (spot B in
##   assets/ceremony_layout.blend), from the start. After the photo and the certificate the couple
##   go over and Anon presses E beside it to cut it together: the topper comes off, two slices are
##   cut (his goes in his briefcase), and the reception begins.
## Reception: Pinkie hands the slices out pony to pony; without her the guests help themselves.
##   16 pieces; with more ponies than that the slices are smaller (a piece comes off every few).
const C := preload("res://mods/marry_that_mare/common.gd")
const MODEL := preload("res://mods/marry_that_mare/cake_model.gd")
const BITS := preload("res://world/ai/bit_payments.gd")
const PINKIE := "pinkie_pie"
const PRICE := 100
const SLICE := "food:mtm-cake-slice"
const NEAR := 6.0
const LORE_ID := "mtm_pinkie_cake"
## The cake table in the hall's own frame (Godot axes; Blender spot B is (3.0, 3.6)).
const TABLE := Vector3(3.0, 0.79, -3.6)
const TABLE_R := 0.4
const TABLE_H := 0.6
const CUT_REACH := 1.8
const ROOM_CENTRE := Vector3(0, 0.79, -0.6)   ## ceremony.gd's
const LEAVE_M := 15.0
const REMIND_S := 60.0
const HINT := "Anon and %s are getting married at the Town Hall on %s! You've just remembered, and you're bursting to offer to bake their wedding cake (%s). Bring it up excitedly, in your own voice. One or two sentences."
const SERVE_LINES := ["Cake for you, %s!", "Here you go, %s! Extra frosting!", "One slice of wedding cake for %s!", "Ta-da! Cake, %s!", "%s! Cake time!"]
var dig: Node
var ceremony: Node
var booking: Node
var _seen: Variant = null
var _primed := false
var _clock := 0.0
var _facts_hooked: Node
var _rx := RegEx.create_from_string("(?i)\\b(cakes?|bake|baking)\\b")
var _yes := RegEx.create_from_string("(?i)\\b(yes|yeah|yay|sure|of course|absolutely|definitely|okie[ -]?dokie|you got it|i'?d love|i'?ll (bake|make|do)|count me in|deal|can do|leave it to me)")

## --- order state (its own key: rebooking a wedding clears the wedding's, not the cake order) -----
func order() -> Dictionary:
	var st := C.state()
	if not st.get("cake") is Dictionary: st["cake"] = {}
	return st.cake

func _wedding() -> Dictionary: return booking.wedding() if is_instance_valid(booking) else {}

## "ordered" (paid or free), "gift" (Pinkie's own, she's bride or guest), or "".
func cake_for_wedding() -> String:
	var o := order(); var wd := _wedding()
	if str(o.get("stage", "")) == "ordered" and str(o.get("bride", "")) == str(wd.get("bride", "")): return "ordered"
	var ids: Array = (wd.get("guests", []) as Array).map(func(g: Variant) -> String: return str(g))
	if is_instance_valid(ceremony): ids += ceremony.family_of(str(wd.get("bride", "")))
	if str(wd.get("bride", "")) == PINKIE or PINKIE in ids: return "gift"
	return ""

## --- talking to Pinkie ------------------------------------------------------------------------------
func _process(dt: float) -> void:
	_clock -= dt
	if _clock > 0.0: return
	_clock = 0.5
	_hook_facts()
	_listen()
	_hint()
	if fmod(Time.get_ticks_msec() / 1000.0, 3.0) < 0.5: _update_lore()

func _open() -> bool:   ## a wedding is booked and it's still before the day
	var wd := _wedding()
	return str(wd.get("status", "")) == "booked" and C.today() < int(wd.get("day", 0))

func _listen() -> void:
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director == null or not director.get("characters") is Dictionary: return
	var chars: Dictionary = director.characters
	var history: Variant = (chars[PINKIE] as Dictionary).get("history") if chars.has(PINKIE) else null
	if not history is Array or (history as Array).is_empty(): return
	var last: Variant = (history as Array).back()
	if not _primed: _primed = true; _seen = last; return   # old chats (from the save) are skipped
	if is_same(last, _seen): return
	_seen = last
	if str(last.get("role", "")) != "assistant": return
	var asked := ""
	for i in range((history as Array).size() - 2, -1, -1):
		if str(history[i].get("role", "")) == "user": asked = str(history[i].get("content", "")); break
	if _rx.search(asked) == null: return
	var o := order()
	if str(o.get("stage", "")) in ["quoted", "ordered"] and str(o.get("bride", "")) == str(_wedding().get("bride", "")): return
	var pinkie := C.pony(get_tree(), PINKIE)
	var at := C.player_position(get_tree())
	if pinkie == null or at == Vector3.INF or pinkie.global_position.distance_to(at) > NEAR: return
	if str(_wedding().get("status", "")) != "booked":
		dig.say("Book your wedding first: then Pinkie can bake the cake."); return
	if not _open():
		dig.say("Too late to order a cake: Pinkie needs at least a day to bake it."); return
	if _yes.search(str(last.get("content", ""))) == null: return   # she hasn't agreed (yet)
	var free := C.best_friends(pinkie) or str(_wedding().get("bride", "")) == PINKIE
	o.clear()
	o.merge({"stage": "ordered" if free else "quoted", "price": 0 if free else PRICE, "paid": 0, "bride": str(_wedding().get("bride", ""))})
	C.save()
	if free:
		_ordered()
	else:
		dig.say("Pinkie will bake your wedding cake for %d bits: pay her with the Pay option." % PRICE)
		print("[marry_that_mare] cake: quoted %d bits" % PRICE)
	_update_lore()

func _ordered() -> void:
	var wd := _wedding()
	dig.say("Pinkie is baking your wedding cake! It'll be at the Town Hall on %s." % C.day_label(int(wd.get("day", 0))))
	_record("Anon ordered a wedding cake from you for his wedding to %s on %s. You're baking it and bringing it to the Town Hall before the ceremony." % [str(wd.get("bride", "")).replace("_", " ").capitalize(), C.day_label(int(wd.get("day", 0)))], [PINKIE])
	print("[marry_that_mare] cake: ordered (%d bits)" % int(order().get("price", 0)))

## Pinkie brings it up herself, once per booking, the first time Anon is near her (her AI's words).
func _hint() -> void:
	var wd := _wedding()
	if not _open() or bool(wd.get("cake_hinted", false)) or cake_for_wedding() == "ordered" or str(wd.get("bride", "")) == PINKIE: return
	var pinkie := C.pony(get_tree(), PINKIE)
	var at := C.player_position(get_tree())
	if pinkie == null or at == Vector3.INF or pinkie.global_position.distance_to(at) > 4.0: return
	var game: Variant = Mods.get("game")
	var d: Variant = game.get("director") if is_instance_valid(game) else null
	if d == null or str(d.get("state")) != "idle" or not d.has_method("queue_generated_intent"): return
	var text := HINT % [str(wd.get("bride", "")).replace("_", " ").capitalize(), C.day_label(int(wd.get("day", 0))), _price_words(pinkie)]
	if bool(d.queue_generated_intent(PINKIE, text, "mtm:cake_hint:%d" % int(wd.get("day", 0)), func() -> bool: return _open(), func() -> void: pass, true, false)):
		wd["cake_hinted"] = true; C.save()
		print("[marry_that_mare] cake: Pinkie will bring up the cake")

func _price_words(pinkie: Node) -> String:
	if C.best_friends(pinkie): return "free, for her best friend"
	return "for %d bits, paid with the Pay option; she starts baking once he's paid" % PRICE

## Her lore line follows the order, so her AI says what the mod will do.
func _update_lore() -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	if not is_instance_valid(context) or not context.has_method("set_lore"): return
	var wd := _wedding(); var o := order()
	var status := str(wd.get("status", ""))
	var text := ""
	if status == "booked":
		var bride := str(wd.get("bride", "")).replace("_", " ").capitalize()
		var when := C.day_label(int(wd.get("day", 0)))
		var base := "Anon and %s are getting married at the Ponyville Town Hall on %s. " % [bride, when]
		if str(wd.get("bride", "")) == PINKIE: base = "You and Anon are getting married at the Ponyville Town Hall on %s! " % when
		match cake_for_wedding():
			"ordered": text = base + "You're baking their wedding cake (ordered%s): three tiers of white icing with peach roses and a heart on top. You'll have it on its own table at the Town Hall before the ceremony." % (", and paid" if int(o.get("price", 0)) > 0 else "")
			"gift": text = base + "You're baking them a wedding cake as your gift: three tiers of white icing with peach roses and a heart on top, ready at the Town Hall before the ceremony."
			_:
				if str(o.get("stage", "")) == "quoted": text = base + "You've offered to bake their wedding cake for %d bits, which Anon pays you with the Pay option. You start baking once he has paid; don't say it's being baked before then." % PRICE
				elif _open():
					var pinkie := C.pony(get_tree(), PINKIE)
					text = base + "You'd love to bake their wedding cake. If Anon talks about a cake, offer to bake it %s." % _price_words(pinkie)
				else: text = base + "Nopony ordered a wedding cake in time, and it's too late to bake one now."
	elif status == "done":
		text = "You were at Anon's wedding; if there was a cake, you remember it fondly."
	else: return
	var lore: Variant = context.get("lore")
	if lore is Dictionary and (lore as Dictionary).has(LORE_ID) and str(lore[LORE_ID].get("text", "")) == text: return
	var row: Dictionary = lore[LORE_ID].duplicate(true) if lore is Dictionary and (lore as Dictionary).has(LORE_ID) else {
		"id": LORE_ID, "scope": "authored", "viewers": [PINKIE], "priority": 40, "provenance": "Marry that Mare mod",
		"triggers": ["cake", "cakes", "bake", "baking", "wedding", "marry", "married", "marriage", "order", "party"]}
	row.text = text
	context.set_lore(row)

## --- paying Pinkie ----------------------------------------------------------------------------------
func _hook_facts() -> void:
	var facts: Node = get_tree().get_first_node_in_group("mechanics_facts")
	if facts == null or facts == _facts_hooked or not facts.has_method("subscribe"): return
	_facts_hooked = facts
	facts.subscribe(PackedStringArray(["paid"]), _on_paid)

func _on_paid(row: Dictionary) -> void:
	if str(row.get("actor", "")) != "player" or str(row.get("target", "")) != PINKIE: return
	var o := order()
	if str(o.get("stage", "")) != "quoted": return
	var paid := int(o.get("paid", 0)) + int(row.get("amount", 0))
	var price := int(o.get("price", PRICE))
	if paid < price:
		o["paid"] = paid; C.save()
		dig.say("Pinkie needs %d more bits for the cake." % (price - paid)); return
	o["paid"] = price; o["stage"] = "ordered"; C.save()
	if paid > price: _refund(paid - price)
	_ordered(); _update_lore()

func _refund(amount: int) -> void:
	var game: Variant = Mods.get("game")
	var error := str(BITS.pay_player(game, C.pony(get_tree(), PINKIE), PINKIE, amount)) if is_instance_valid(game) else "no game"
	if not error.is_empty():
		var store: Object = C.store(get_tree())
		if store != null: store.credit_bits(amount)
	dig.say("That's more than the cake costs: Pinkie gave you %d bits back." % amount)

## --- at the wedding -----------------------------------------------------------------------------------
var cake: Node3D        ## the cake model (cake_model.gd), under the ceremony's decor
var _served := 0         ## slices given (Anon's and the bride's included)
var _needed := 16        ## everypony at the reception (more than 16: smaller slices)
var _had: Dictionary = {}

## Builds the table and the cake in the decor (hall frame), if there's a cake for this wedding.
func build(root: Node3D) -> void:
	cake = null
	if cake_for_wedding() == "": return
	var table := StaticBody3D.new(); table.name = "MTMCakeTable"; root.add_child(table)
	table.position = TABLE
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color(0.55, 0.36, 0.2); wood.roughness = 0.7
	for part: Array in [[TABLE_R, 0.05, TABLE_H - 0.025], [0.05, TABLE_H - 0.05, (TABLE_H - 0.05) * 0.5], [0.25, 0.03, 0.015]]:
		var mi := MeshInstance3D.new(); mi.mesh = MODEL._cylinder(float(part[0]), float(part[1]), 24, wood)
		mi.position.y = float(part[2]); table.add_child(mi)
	var cs := CollisionShape3D.new(); var shape := CylinderShape3D.new(); shape.radius = TABLE_R; shape.height = TABLE_H
	cs.shape = shape; cs.position.y = TABLE_H * 0.5; table.add_child(cs)
	cake = MODEL.build_cake()
	table.add_child(cake); cake.position.y = TABLE_H
	var face := ROOM_CENTRE - TABLE; face.y = 0.0   # the front faces the room centre
	cake.rotation.y = atan2(face.x, face.z)
	MODEL.show_cut(cake, int(_wedding().get("cake_cut", 0)))
	print("[marry_that_mare] cake: on its table (%s)" % cake_for_wedding())

func has_cake() -> bool: return is_instance_valid(cake)

## In front of the cake, between it and the room centre (hall frame); `side` shifts along the table.
func front_local(side := 0.0) -> Vector3:
	var to_room := (ROOM_CENTRE - TABLE); to_room.y = 0.0; to_room = to_room.normalized()
	return TABLE + to_room * (TABLE_R + 0.55) + to_room.cross(Vector3.UP) * side

## --- the couple cut it --------------------------------------------------------------------------------
var _cut_next: Callable
var _cut_t := 0.0
var _remind_at := 0.0
var _e_was := false

func start_cutting(next: Callable) -> void:
	_cut_next = next; _cut_t = 0.0; _remind_at = REMIND_S; _e_was = true
	var bride: Node3D = ceremony._bride
	var nav: Node = bride.get_node_or_null("Navigator") if is_instance_valid(bride) else null
	if nav != null: ceremony._walk_to(bride, nav, ceremony.at(front_local(0.45)))
	dig.say("Time to cut the cake! Go over to it with %s and press E." % ceremony._name(bride))
	print("[marry_that_mare] cake: waiting for the couple to cut it")

## ceremony.gd stage "cake", every frame.
func cut_tick(dt: float) -> void:
	_cut_t += dt
	var bride: Node3D = ceremony._bride
	if is_instance_valid(bride) and bride.global_position.distance_to(ceremony.at(front_local(0.45))) < 0.9: ceremony._stand(bride, TABLE)
	var anon: Vector3 = ceremony._anon()
	if anon.distance_to(ceremony.at(ROOM_CENTRE)) > LEAVE_M:   # he walked off: no cutting, the party starts
		print("[marry_that_mare] cake: Anon left before cutting it"); _done_cutting(); return
	if _cut_t >= _remind_at:
		_remind_at = _cut_t + REMIND_S
		dig.say("The cake's waiting! Stand by it with %s and press E to cut it." % ceremony._name(bride))
	var e := Input.is_physical_key_pressed(KEY_E)
	var pressed := e and not _e_was
	_e_was = e
	if not pressed or anon.distance_to(ceremony.at(TABLE)) > CUT_REACH: return
	var b: Vector3 = ceremony.at(TABLE)
	if not is_instance_valid(bride) or bride.global_position.distance_to(b) > CUT_REACH + 1.0:
		dig.say("Wait for %s: you cut it together." % ceremony._name(bride)); return
	_cut()

func _cut() -> void:
	var wd := _wedding()
	var bride: Node3D = ceremony._bride
	_had.clear(); _served = 0
	_give_slice("player"); _give_slice(ceremony._pid(bride))
	if C.grant(get_tree(), SLICE): dig.say("You cut the cake together! Your slice is in your briefcase.")
	else: dig.say("You cut the cake together! (Your briefcase is full: no room for your slice.)")
	var name: String = ceremony._name(bride)
	ceremony._record("Anon and %s cut their wedding cake together at the Town Hall, and everypony cheered." % name, [])
	ceremony._record("You and Anon cut your wedding cake together, and you had the first slice.", [ceremony._pid(bride)])
	for r: Dictionary in ceremony._guests:
		if is_instance_valid(r.node) and randf() < 0.5: ceremony._say_queue.append({"node": r.node, "id": str(r.id), "text": ["Cake!", "Ooh, look at that!", "Yay, cake!", "Save me a slice!", "It's beautiful!"][randi() % 5], "gap": 0.4})
	wd["cake_cut_done"] = true; C.save()
	print("[marry_that_mare] cake: cut by the couple")
	get_tree().create_timer(2.5).timeout.connect(_done_cutting)

func _done_cutting() -> void:
	if not _cut_next.is_valid(): return
	var next := _cut_next; _cut_next = Callable()
	next.call()

## --- slices at the reception ----------------------------------------------------------------------
## The reception has begun: how many ponies want a slice (sets the slice size).
func reception_started(ponies: int) -> void:
	_needed = maxi(MODEL.PIECES, ponies + 1)   # + Anon
	_server_state = "" ; _target = null
	if is_instance_valid(cake): print("[marry_that_mare] cake: %d to feed (%s)" % [_needed, "Pinkie serves" if serving() else "help yourselves"])

func slices_left() -> bool: return is_instance_valid(cake) and _served < _needed
func had(id: String) -> bool: return _had.has(id)

## One slice for `id`: a piece comes off the cake every (needed / 16) slices.
func _give_slice(id: String) -> void:
	if id == "" or _had.has(id) or not slices_left(): return
	_had[id] = true; _served += 1
	var cut := mini(MODEL.PIECES, int(ceil(float(_served) * MODEL.PIECES / float(_needed))))
	var wd := _wedding(); wd["cake_cut"] = cut
	MODEL.show_cut(cake, cut)

## A guest walked up and took one herself (ceremony.gd's "eat" pause): true if there was one.
func take_slice(p: Node3D, id: String) -> bool:
	if not slices_left() or had(id): return false
	_give_slice(id)
	ceremony._record("You had a slice of Anon's wedding cake at the reception. It was delicious.", [id])
	print("[marry_that_mare] cake: %s had a slice (%d/%d)" % [id, _served, _needed])
	return true

## --- Pinkie hands them out ------------------------------------------------------------------------
var _server_state := ""
var _target: Node3D
var _state_until := 0.0
var _tries: Dictionary = {}
var _follow_at := 0.0
var _sent_to := Vector3.ZERO

func _pinkie() -> Node3D:
	if not is_instance_valid(ceremony): return null
	for p: Variant in ceremony._rec:
		if is_instance_valid(p) and ceremony._pid(p) == PINKIE: return p
	return null

## Pinkie is at the reception and there's cake to hand out: ceremony.gd leaves her to us.
func serving() -> bool: return slices_left() and _pinkie() != null and _next_guest(_pinkie()) != null

func is_server(p: Node) -> bool: return serving() and p == _pinkie()

## Who's next: the nearest pony at the reception without a slice (tried fewer than 3 times).
func _next_guest(pinkie: Node3D) -> Node3D:
	var best: Node3D = null; var bd := INF
	for p: Variant in ceremony._rec:
		if not is_instance_valid(p): continue
		var id: String = ceremony._pid(p)
		if had(id) or int(_tries.get(id, 0)) >= 3: continue
		if p == pinkie: continue
		var d := (p as Node3D).global_position.distance_to(pinkie.global_position)
		if d < bd: bd = d; best = p
	if best == null and not had(PINKIE): return pinkie   # last of all, her own
	return best

## ceremony.gd's reception, every frame.
func serve_tick(t: float) -> void:
	var pinkie := _pinkie()
	if pinkie == null or not serving(): return
	var nav: Node = pinkie.get_node_or_null("Navigator")
	if nav == null: return
	match _server_state:
		"":
			_server_state = "to_cake"; _state_until = t + 25.0
			ceremony._walk_to(pinkie, nav, ceremony.at(front_local(-0.35)))
		"to_cake":
			if pinkie.global_position.distance_to(ceremony.at(front_local(-0.35))) < 0.9 or t > _state_until:
				nav.stay(); ceremony._face(pinkie, ceremony.at(TABLE))
				_server_state = "slicing"; _state_until = t + 2.5
		"slicing":
			if t < _state_until: return
			_target = _next_guest(pinkie)
			if _target == null: _server_state = ""; return
			if _target == pinkie:
				take_slice(pinkie, PINKIE); ceremony._overhead(pinkie, "And one for me!"); _server_state = ""; return
			_server_state = "to_guest"; _state_until = t + 30.0; _follow_at = t + 6.0; _sent_to = _target.global_position
			ceremony._walk_to(pinkie, nav, _beside(pinkie, _target))
		"to_guest":
			if not is_instance_valid(_target): _server_state = ""; return
			var gap := pinkie.global_position.distance_to(_target.global_position)
			if gap < 1.6:
				nav.stay(); ceremony._face(pinkie, _target.global_position)
				var id: String = ceremony._pid(_target)
				take_slice(_target, id)
				var line: String = SERVE_LINES[randi() % SERVE_LINES.size()] % ceremony._name(_target)
				ceremony._say_queue.append({"node": pinkie, "id": PINKIE, "text": line, "gap": 0.6})
				_server_state = "giving"; _state_until = t + 3.0
			elif t > _state_until:
				var id: String = ceremony._pid(_target)
				_tries[id] = int(_tries.get(id, 0)) + 1
				print("[marry_that_mare] cake: Pinkie couldn't reach %s (try %d)" % [id, int(_tries[id])])
				_server_state = "to_cake"; _state_until = t + 25.0
				ceremony._walk_to(pinkie, nav, ceremony.at(front_local(-0.35)))
			elif t >= _follow_at:
				_follow_at = t + 6.0
				if _target.global_position.distance_to(_sent_to) > 1.5:   # she moved: follow
					_sent_to = _target.global_position
					ceremony._walk_to(pinkie, nav, _beside(pinkie, _target))
		"giving":
			if t >= _state_until: _server_state = "to_cake"; _state_until = t + 25.0; ceremony._walk_to(pinkie, nav, ceremony.at(front_local(-0.35)))

func _beside(from: Node3D, to: Node3D) -> Vector3:
	var d := from.global_position - to.global_position; d.y = 0.0
	return to.global_position + (d.normalized() if d.length() > 0.1 else Vector3.FORWARD) * 1.0

func _record(text: String, witnesses: Array) -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	if context != null: context.record("event", text, witnesses, ["player"])

## Test tools (Settings page).
func order_now() -> void:
	var o := order(); o.clear()
	o.merge({"stage": "ordered", "price": 0, "paid": 0, "bride": str(_wedding().get("bride", ""))}); C.save()
	dig.say("Test: wedding cake ordered."); _update_lore()
