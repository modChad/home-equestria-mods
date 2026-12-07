extends Node
## Marry that Mare, step 3: Rarity makes the necklace.
## 1. Anon asks Rarity about a necklace (within 6 m): she offers two routes (her live lore line,
##    talk.gd): buy it outright, 500 bits, from her own gems (she lists them, he picks one) and chain;
##    or find a gem himself (she lends her shovel and map, free) with a chain from a friend, and she
##    makes it for 200 bits. Both free for a best friend (Best Friend level or higher). His words
##    pick the route ("one of yours", a gem's name / "myself", "lend me the shovel"). Paid with the
##    game's Pay option; nothing is taken just for talking about it.
## 2. He hands her the gem and the chain with the game's own gift (holds them out). While the
##    order waits for them, those gifts go to the order, not her belongings: the finest gem is used
##    (a diamond over the rest), a second gem goes back to his briefcase.
## 3. She offers a choice (her lore note): collect it at the Boutique tomorrow, or she brings it.
##    His answer ("bring it", "deliver" / "pick it up", "collect") picks it; collecting is the default.
## 4. From the next day: collecting, she hands it over when he next talks to her; delivering, she
##    walks over to him with a line of her own (the AI) and hands it over.
## State (Mods.state "order"): stage offered|choosing|quoted|asked|making|ready|done, route buy|own, paid, price, gem, chain, way, ready_day, seen_n.
const C := preload("res://mods/marry_that_mare/common.gd")
const MECHANICS := "res://world/mechanics/mechanics.gd"
const CHAIN := "food:mtm-chain"
const NECKLACE_PREFIX := "food:mtm-necklace-"
const PRICE := 500          ## buying it outright: her own gem (he picks) and chain
const OWN_PRICE := 200      ## making it from a gem he dug and the chain a friend gave him
## Free for a best friend (common.gd best_friends): she is the element of generosity.
const BUY_WORDS := "\\b(buy|purchase|yours|your (own )?(gems?|stock|stones?)|one of yours|you (pick|choose|supply|provide)|from you|i'?ll pay|pay for)"
const OWN_WORDS := "\\b(myself|my own|(find|dig|get|bring) (it|one|a gem|my|you)|i'?ll (find|dig|bring|get)|lend|borrow|shovel|map)"
## A line about the necklace with one of these asks her to make it.
const ASK_WORDS := "\\b(make|making|made|craft|crafting|create|design|turn|set|forge|put|start|begin|work on|working on|get going|get started|need|want|could you|can you|would you|will you|please|do (it|one|the|a|me))"
const NEAR := 6.0
const GREET := 3.0
const WALK_LIMIT := 90.0
const DELIVERY := "[Observed situation, not player speech] Anon asked you to make him a necklace: you've finished it, a heart-cut %s in a silver setting on a fine silver chain, and you've come to deliver it as promised. Now that you're beside him, hand it over with a few lines in your own voice: pride in the work, and a knowing hint about who it might be for. Don't guess a name."
var dig: Node
var talk: Node
var _clock := 0.0
var _courier: Node3D = null
var _walked := 0.0

static func necklace_id(gem: String) -> String: return NECKLACE_PREFIX + gem

func order() -> Dictionary:
	var st := C.state()
	if not st.get("order") is Dictionary: st["order"] = {}
	return st.order

## Rarity just replied to Anon's line `asked` (talk.gd).
func on_rarity_line(asked: String) -> void:
	var o := order()
	var stage := str(o.get("stage", ""))
	var rarity := C.pony(get_tree(), "rarity")
	var near := rarity != null and rarity.global_position.distance_to(C.player_position(get_tree())) <= NEAR
	if stage == "":
		if not near or not _match(asked, "necklace") or not _match(asked, ASK_WORDS): return
		o.clear(); o.merge({"stage": "offered", "route": "", "price": 0, "paid": 0, "gem": "", "chain": false, "way": "pickup"})
		C.save()
		var free := C.best_friends(rarity)
		dig.say("Rarity can make it from her own gems (%s, you pick the gem), or lend you her shovel and map to find a gem yourself, with a chain from a friend (%s)." % ["free" if free else "%d bits" % PRICE, "free" if free else "%d bits" % OWN_PRICE])
		_record("Anon asked Rarity about making him a necklace.", ["rarity"])
		stage = "offered"
	if stage in ["offered", "choosing"]:
		if not near: return
		var gem := _gem_in(asked)
		if gem != "" and (stage == "choosing" or _match(asked, BUY_WORDS) or not _match(asked, OWN_WORDS)):
			o["route"] = "buy"; o["gem"] = gem; _quote(o); return
		if _match(asked, OWN_WORDS):
			o["route"] = "own"
			if is_instance_valid(talk): talk.lend()
			_quote(o); return
		if _match(asked, BUY_WORDS):
			o["route"] = "buy"; o["stage"] = "choosing"; C.save()
			dig.say("Pick one of Rarity's gems: %s." % ", ".join(C.GEMS)); return
		return
	if stage == "quoted": return
	if stage in ["asked", "making"]:
		if _match(asked, "\\b(bring|deliver|drop (it|by|round)|send|come (to|round|by) (me|my))"): o["way"] = "deliver"; C.save(); dig.say("Rarity will bring the necklace to you.")
		elif _match(asked, "\\b(pick (it )?up|collect|fetch|come (by|to the boutique|and get)|i'?ll come)"): o["way"] = "pickup"; C.save(); dig.say("You'll collect the necklace from Rarity.")
	if stage == "ready" and str(o.get("way", "pickup")) == "pickup" and near: _hand_over()

## The route is chosen: her price (free for a best friend), paid with the Pay option.
func _quote(o: Dictionary) -> void:
	var rarity := C.pony(get_tree(), "rarity")
	var price := 0 if C.best_friends(rarity) else (PRICE if str(o.route) == "buy" else OWN_PRICE)
	o["price"] = price; o["paid"] = 0
	if price <= 0: _start(o); return
	o["stage"] = "quoted"; C.save()
	dig.say(("Rarity will make a %s necklace for %d bits" % [o.gem, price] if str(o.route) == "buy" else "Rarity will make the necklace from your gem and chain for %d bits" % price) + ": pay her with the Pay option (inspect her).")

## The gem named in a line ("the ruby one"), or "".
func _gem_in(text: String) -> String:
	for g: String in C.GEMS:
		if _match(text, "\\b" + g + "s?\\b"): return g
	return ""

## Paid (or free): buying, she sets to work at once with her own gem and chain; bringing your own,
## she waits for the gem and chain (any already given count: every unused one in her belongings).
func _start(o: Dictionary) -> void:
	if str(o.get("route", "own")) == "buy":
		o["stage"] = "making"; o["chain"] = true; o["ready_day"] = C.today() + 1; C.save()
		dig.say("Rarity is making your %s necklace from her own stock. It'll be ready tomorrow." % o.gem)
		_record("Rarity is making Anon a necklace with a %s heart. The rumour that he's going to propose is all over town." % o.gem, [])
		return
	o["stage"] = "asked"; o["seen_n"] = 0; C.save()
	dig.say("Rarity will make the necklace. Hand her your gem and the chain.")
	_record("Rarity agreed to make Anon a necklace from a gem and chain he brings her.", ["rarity"])

## A payment to Rarity (talk.gd, from the game's "paid" fact). true when it went to the order.
func on_paid(amount: int) -> bool:
	var o := order()
	if str(o.get("stage", "")) != "quoted": return false
	o["paid"] = int(o.get("paid", 0)) + amount
	var price := int(o.get("price", PRICE))
	print("[marry_that_mare] order: paid Rarity %d bits for the necklace (%d/%d)" % [amount, int(o.paid), price])
	if int(o.paid) < price:
		C.save(); dig.say("Rarity needs %d more bits for the necklace." % (price - int(o.paid))); return true
	var extra := int(o.paid) - price
	o["paid"] = price
	_start(o)
	if is_instance_valid(talk):
		talk.settled()
		talk.refund(extra, "The necklace is %d bits" % price)
	return true

func _match(text: String, pattern: String) -> bool:
	var rx := RegEx.new(); rx.compile("(?i)" + pattern)
	return rx.search(text) != null

func _belongings() -> Node:
	var mech: Node = load(MECHANICS).of(get_tree())
	return mech.get("belongings") if mech != null else null

func _last_serial() -> int:
	var b := _belongings()
	var n := 0
	if b != null:
		for row: Dictionary in b.items("rarity"): n = maxi(n, int(row.get("n", 0)))
	return n

func _process(dt: float) -> void:
	if _courier != null: _walk(dt); return
	_clock -= dt
	if _clock > 0.0: return
	_clock = 1.0
	var o := order()
	match str(o.get("stage", "")):
		"asked": _collect_gifts(o)
		"making":
			if C.today() >= int(o.get("ready_day", 0)):
				o["stage"] = "ready"; C.save()
				dig.say("Rarity has finished your necklace." + (" She's bringing it over." if str(o.way) == "deliver" else " Collect it from her."))
		"ready":
			if str(o.get("way", "pickup")) == "deliver": _send_rarity()

## Gifts to Rarity since the order: the gem and the chain go to the order.
func _collect_gifts(o: Dictionary) -> void:
	var b := _belongings()
	if b == null: return
	# Every gem or chain from him still among her gifts (used ones are taken out, so whatever is
	# there is unused). Not by serial: the game reuses a taken gift's number for the next one
	# (2026-12-07: the chain got the gem's number and was skipped).
	for row: Dictionary in b.items("rarity").duplicate():
		if str(row.get("from", "")) != "player": continue
		var id := str(row.get("id", ""))
		if id == CHAIN and not bool(o.chain):
			b.take("rarity", id); o["chain"] = true; dig.say("Rarity took the chain.")
			_take_the_rest(o)
		elif id.begins_with(C.GEM_PREFIX):
			var gem := id.trim_prefix(C.GEM_PREFIX)
			b.take("rarity", id)
			var had := str(o.gem)
			if had == "":
				o["gem"] = gem; dig.say("Rarity took the rough %s." % gem)
				_take_the_rest(o)
			elif gem == "diamond" and had != "diamond":
				C.grant(get_tree(), C.gem_id(had)); o["gem"] = gem; dig.say("Rarity swapped in the diamond and gave back the %s." % had)
			else:
				C.grant(get_tree(), id); dig.say("Rarity already has a gem: the %s went back in your briefcase." % gem)
	if bool(o.chain) and str(o.gem) != "":
		o["stage"] = "making"; o["ready_day"] = C.today() + 1
		if is_instance_valid(talk): talk.collect_loan()
		dig.say("Rarity is making your %s necklace. It'll be ready tomorrow." % o.gem)
		_record("Rarity is making Anon a necklace with a %s heart. The rumour that he's going to propose is all over town." % o.gem, [])
	C.save()

## Handed the gem: the chain, shovel and gem map in his briefcase go to her with it (players
## wouldn't think to hand the shovel and map back). Held in a hand, they stay with him.
## Handed the chain first: likewise the finest gem in his briefcase (a diamond over the rest).
func _take_the_rest(o: Dictionary) -> void:
	if not bool(o.chain) and C.take_one(get_tree(), CHAIN):
		o["chain"] = true; dig.say("Rarity took the chain from your briefcase too.")
	if str(o.get("gem", "")) == "":
		for g: String in ["diamond"] + C.COMMON_GEMS:
			if C.take_one(get_tree(), C.gem_id(g)):
				o["gem"] = g; dig.say("Rarity took the rough %s from your briefcase too." % g); break
	if is_instance_valid(talk): talk.collect_loan()

func _hand_over() -> void:
	var o := order()
	var id := necklace_id(str(o.gem))
	if not C.grant(get_tree(), id): dig.say("Your briefcase is full: no room for the necklace."); return
	o["stage"] = "done"; C.save()
	dig.say("Rarity gave you the %s heart necklace." % o.gem)
	_record("Rarity gave Anon the necklace she made him: a %s heart on a silver chain." % o.gem, ["rarity"])

func _send_rarity() -> void:
	var rarity := C.pony(get_tree(), "rarity")
	var at := C.player_position(get_tree())
	if rarity == null or at == Vector3.INF or rarity.global_position.distance_to(at) > 400.0: return
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director != null and director.has_method("engaged") and director.engaged("rarity"): return
	_courier = rarity; _walked = 0.0
	print("[marry_that_mare] order: Rarity is bringing the necklace")

func _walk(dt: float) -> void:
	_walked += dt
	var at := C.player_position(get_tree())
	if not is_instance_valid(_courier) or at == Vector3.INF or _walked > WALK_LIMIT:
		_courier = null; _clock = 60.0; return   # try again in a minute
	var nav: Node = _courier.get_node_or_null("Navigator")
	if _courier.global_position.distance_to(at) > GREET:
		if fmod(_walked, 1.0) < dt and nav != null: nav.go_to(at)
		return
	if nav != null: nav.stay()
	var offset := at - _courier.global_position; offset.y = 0.0
	if offset.length() > 0.1 and _courier.has_method("face_direction"): _courier.face_direction(offset.normalized())
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director != null and not bool(director.begin_player_greeting("rarity", DELIVERY % str(order().gem))): return
	_hand_over(); _courier = null

func _record(text: String, witnesses: Array) -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if context == null: return
	var who: Array = witnesses
	if who.is_empty() and director != null and director.get("characters") is Dictionary: who = (director.characters as Dictionary).keys()
	context.record("rumour" if witnesses.is_empty() else "event", text, who, ["player", "rarity"])

## Test tools.
func make_ready() -> void:
	var o := order()
	if str(o.get("gem", "")) == "": o["gem"] = "sapphire"
	o["chain"] = true; o["stage"] = "ready"; o["ready_day"] = C.today(); C.save()
func reset() -> void:
	C.state().erase("order"); C.save(); _courier = null
