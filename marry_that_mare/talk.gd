extends Node
## Marry that Mare: what Rarity and Maud do when Anon talks to them.
## - Rarity: asked about gems, digging or a necklace, she lends her gem shovel and a gem map: free on
##   good terms, otherwise for a 200-bit deposit paid with the Pay option. They're borrowed: Anon
##   gives them back as a normal gift (or they're collected from his briefcase when she takes the
##   gem and chain for the necklace); once both are back she returns the deposit, and he can borrow
##   them again whenever. Her lore line says what she'll actually do (_update_lore).
## - Maud: asked to trade while Anon has a dug-up rock, she swaps it for a rough gem.
## Reads each pony's chat history (director.characters[id].history), as Princess Teleport does:
## a new reply from her after a matching line from Anon triggers it.
const C := preload("res://mods/marry_that_mare/common.gd")
const NEAR := 6.0
var dig: Node
var proposal: Node
var _letter_clock := 0.0
var chain: Node
var order: Node
## pony id -> the last chat entry already looked at. Not a count: the game trims her history
## (conversation_director.gd trim_history, ~16 turns), so its size stops growing in long chats.
var _seen: Dictionary = {}
var _clock := 0.0
var _rx: Dictionary = {}
var _lore_clock := 0.0
var _facts_hooked: Node

## Rarity lends the shovel and map for LOAN_PRICE bits when she isn't close enough to give them
## free; Anon pays through the game's Pay option (pony inspector), read from its "paid" fact.
const LOAN_PRICE := 200
const LORE_ID := "mtm_rarity_gems"
const LORE_BASE := "You keep an old gem-digging shovel and a hand-drawn map of the best gem spots around Ponyville: the edge of the Everfree Forest, the east meadow beyond town, the riverbank east of town, and Rambling Rock Ridge, the richest of all. Your gem-finding spell tells you gems surface in new places each day; with the shovel in hoof a pony can spot their glint in the ground. "
const LORE_FREE := "If Anon wants to find a gem himself, you gladly lend him the shovel and the map, free; he gives them back when he brings you his gem and chain."
const LORE_LOAN := "You and Anon aren't on close enough terms for you to lend your shovel and map freely. If he asks about gems, digging or a necklace, tell him kindly, in your own words, that you don't know each other well enough for that yet, and offer to lend them for a deposit of %d bits, which he pays you with the Pay option and gets back when he returns them. Do not say you have handed them over until he has paid you."
const LORE_GIVEN := "You have lent Anon your shovel and gem map; he has them now and will give them back when he's done."
const LORE_GIVEN_DEPOSIT := "You have lent Anon your shovel and gem map for a deposit of %d bits; when he gives both back, you return his deposit."
const BITS := preload("res://world/ai/bit_payments.gd")
const MECHANICS := "res://world/mechanics/mechanics.gd"
const NECK_ID := "mtm_rarity_necklace"
## Her necklace line, following the order and what Anon has (order.gd routes).
func _necklace_line(free: bool) -> String:
	var o: Dictionary = C.state().get("order", {}) if C.state().get("order") is Dictionary else {}
	var stage := str(o.get("stage", ""))
	var buy := "free, as a gift" if free else "for 500 bits"
	var own := "free, as a gift" if free else "for 200 bits"
	var base := "You make engagement necklaces: a heart-cut gem in a silver setting on a chain. You're generous, the element of generosity: for a best friend it's always free. "
	match stage:
		"", "offered":
			var has_gem := false
			for g: String in C.GEMS:
				if C.count(get_tree(), C.gem_id(g)) > 0: has_gem = true
			var has_chain := C.count(get_tree(), "food:mtm-chain") > 0
			var have := ("Anon already has a rough gem and a chain. " if has_gem and has_chain else ("Anon has a rough gem but no chain yet (a friend may give him one). " if has_gem else ""))
			return base + have + "If Anon asks about a necklace, offer him two ways: you make it from your own gems and a chain %s, and he picks the gem (%s); or he finds a gem himself (you lend him your shovel and gem map, free) and brings a chain from a friend, and you make it %s. Ask which he'd like; don't agree to start until he has chosen." % [buy, ", ".join(C.GEMS), own]
		"choosing":
			return base + "Anon wants you to make it from your own gems. Show him your gems (%s) and ask which one he'd like." % ", ".join(C.GEMS)
		"quoted":
			return base + "You've agreed to make Anon's necklace for %d bits, which he pays you with the Pay option. You start once he has paid." % int(o.get("price", 0))
		"asked":
			return base + "You're making Anon's necklace from a gem he found and a chain from a friend: he still needs to hand you %s. A gem or chain he gives you is for the necklace, not a present." % ("the gem and the chain" if str(o.get("gem", "")) == "" and not bool(o.get("chain", false)) else ("the gem" if str(o.get("gem", "")) == "" else "the chain"))
		"making":
			return base + "You're making Anon's %s heart necklace; it will be ready tomorrow. Offer him the choice: he collects it at the Boutique, or you bring it to him." % str(o.get("gem", ""))
	return base + "You've already made Anon his necklace."
const NECK_BASE := "If Anon asks you to make him a necklace, you can: a heart-cut gem in a silver setting on a chain. He hands you the rough gem and a chain (you'd use the finest gem he gives you, a diamond above all). Once you have both, it takes you until tomorrow. Offer him the choice: he can collect it from you at the Boutique tomorrow, or you can bring it to him. You suspect who it's for, but you're discreet. A rough gem or a silver chain Anon hands you is for his necklace, not a present for you. "
const NECK_FREE := "You and Anon are close: you'll make it for free."
const NECK_PAID := "You and Anon aren't close yet: you charge 500 bits for the work, which he pays you with the Pay option. You start once he has paid; until then, don't take his gem or chain."

func _process(dt: float) -> void:
	_lore_clock -= dt
	if _lore_clock <= 0.0:
		_lore_clock = 3.0
		_hook_facts()
		_check_returned()
		_update_lore()
		_letter_clock -= 3.0
		if _letter_clock <= 0.0: _letter_clock = 30.0; _rarity_letter()   # reads every loaded mare's levels: not often
	_clock -= dt
	if _clock > 0.0: return
	_clock = 0.5
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if director == null or not is_instance_valid(director): return
	var chars: Variant = director.get("characters")
	if not chars is Dictionary or (chars as Dictionary).is_empty(): return
	if not _primed: _prime(chars)
	for id: String in ["rarity", "maud_pie"]:
		if not (chars as Dictionary).has(id): continue
		var history: Variant = (chars[id] as Dictionary).get("history")
		if not history is Array: continue
		var n := (history as Array).size()
		if n == 0 or is_same(history[n - 1], _seen.get(id)): continue
		_seen[id] = history[n - 1]
		var last: Dictionary = history[n - 1]
		if str(last.get("role", "")) != "assistant": continue
		var asked := ""
		for i in range(n - 2, -1, -1):
			if str(history[i].get("role", "")) == "user": asked = str(history[i].get("content", "")); break
		if asked.is_empty(): continue
		if id == "rarity":
			_rarity(asked)
			if is_instance_valid(order): order.on_rarity_line(asked)
		else: _maud(asked)

## Old chats (from the save) are skipped once; anything after that counts, the first chat too.
var _primed := false
func _prime(chars: Dictionary) -> void:
	_primed = true
	for id: String in ["rarity", "maud_pie"]:
		var history: Variant = (chars[id] as Dictionary).get("history") if chars.has(id) else null
		_seen[id] = (history as Array).back() if history is Array and not (history as Array).is_empty() else null

func _match(text: String, pattern: String) -> bool:
	if not _rx.has(pattern):
		var rx := RegEx.new(); rx.compile("(?i)" + pattern); _rx[pattern] = rx
	return (_rx[pattern] as RegEx).search(text) != null

func _close_to(id: String) -> Node3D:
	var p := C.pony(get_tree(), id)
	var at := C.player_position(get_tree())
	if p == null or at == Vector3.INF or p.global_position.distance_to(at) > NEAR: return null
	return p

func _rarity(asked: String) -> void:
	var st := C.state()
	if bool(st.get("has_shovel", false)): return
	if not _match(asked, "\\b(gems?|jewel|sapphire|ruby|emerald|amethyst|topaz|diamond|shovel|dig|digging|necklace|propos)"): return
	var rarity := _close_to("rarity")
	if rarity == null: return
	# asked about digging or finding a gem himself (the necklace order handles "a necklace")
	if not _match(asked, "\\b(shovel|dig|digging|map|find (a |my own |some )?gems?|look for (a )?gems?)"): return
	lend()

## Lends the shovel and map (free; given back with the gem and chain, or as a gift).
func lend() -> void:
	if bool(C.state().get("has_shovel", false)): return
	_hand_over(0)

## Lends the shovel and map; `deposit` bits come back when both are returned.
func _hand_over(deposit: int) -> bool:
	var st := C.state()
	var ok := C.grant(get_tree(), C.SHOVEL) and C.grant(get_tree(), C.GEM_MAP)
	if not ok: dig.say("Your briefcase is full: make room and ask Rarity again."); return false
	st["has_shovel"] = true; st.erase("loan_paid"); st["deposit"] = deposit; st["returned"] = {}
	st["loan_seen_n"] = _last_serial(); C.save()
	dig.say("Rarity lent you her gem shovel and a gem map%s. Hold the shovel to find glints; the map shows the dig zones. Give them back to her when you're done." % (" (deposit %d bits)" % deposit if deposit > 0 else ""))
	if is_instance_valid(chain): chain.spread_rumour()
	_update_lore()
	return true

## Rarity's lore line follows the mod's own rule (common.gd good_terms), so her AI offers the shovel
## free, or offers the loan, as the mod will actually do. Rewritten only when it changes.
func _update_lore() -> void:
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	if not is_instance_valid(context) or not context.has_method("set_lore"): return
	var rarity := C.pony(get_tree(), "rarity")
	var tail := LORE_GIVEN if bool(C.state().get("has_shovel", false)) else LORE_FREE
	var lore: Variant = context.get("lore")
	if rarity != null: _set_line(context, lore, NECK_ID, _necklace_line(C.best_friends(rarity)), ["necklace", "pendant", "jewelry", "jewellery", "gem", "chain"])
	var text: String = LORE_BASE + tail
	if lore is Dictionary and (lore as Dictionary).has(LORE_ID) and str(lore[LORE_ID].get("text", "")) == text: return
	var seed: Dictionary = lore[LORE_ID].duplicate(true) if lore is Dictionary and (lore as Dictionary).has(LORE_ID) else {
		"id": LORE_ID, "scope": "authored", "viewers": ["rarity"], "priority": 40, "provenance": "Marry that Mare mod",
		"triggers": ["gem", "gems", "jewel", "sapphire", "ruby", "emerald", "amethyst", "topaz", "diamond", "shovel", "dig", "digging", "necklace", "propose", "proposal"]}
	seed.text = text
	context.set_lore(seed)

func _set_line(context: Object, lore: Variant, id: String, text: String, triggers: Array) -> void:
	if lore is Dictionary and (lore as Dictionary).has(id) and str(lore[id].get("text", "")) == text: return
	var row: Dictionary = lore[id].duplicate(true) if lore is Dictionary and (lore as Dictionary).has(id) else {
		"id": id, "scope": "authored", "viewers": ["rarity"], "priority": 40, "provenance": "Marry that Mare mod", "triggers": triggers}
	row.text = text
	context.set_lore(row)

## Rarity's letter (once): when Anon is ready to propose (a mare at Kindred Soul friendship and Head
## Over Hooves love), or engaged in the game without a necklace; never once he's married.
const LETTER := "Darling Anon,\n\nA little bird tells me things have become rather serious between you and a certain somepony. Should you ever wish to ask her a very special question, in Ponyville it's done on one knee with a gem heart necklace, and making those happens to be my specialty.\n\nCome and see me at the Carousel Boutique. I can make you one from my own gems, or lend you my shovel and gem map so you can find a gem of your own.\n\nYours, with a wink,\nRarity"
func _rarity_letter() -> void:
	var st := C.state()
	if bool(st.get("rarity_letter", false)) or bool(st.get("wed", false)): return
	var f: Variant = st.get("fiancee")
	var engaged_no_necklace := f is Dictionary and not (f as Dictionary).is_empty() and str(f.get("gem", "")) == "" and not bool(f.get("game_married", false))
	if f is Dictionary and not (f as Dictionary).is_empty() and not engaged_no_necklace: return   # already has one, or married
	var ready := engaged_no_necklace
	if not ready and is_instance_valid(proposal):
		for n: Node in get_tree().get_nodes_in_group("ai_characters"):
			var who: Variant = n.get("identity")
			if who is Resource and (bool(who.get("filly")) or bool(who.get("stallion"))): continue
			var saved := C.bypass; C.bypass = false
			var why: String = proposal.not_ready(n)
			C.bypass = saved
			if why == "": ready = true; break
	if not ready: return
	var post := get_tree().get_first_node_in_group("letter_post")
	if post == null or not post.has_method("pony_sends"): return
	post.pony_sends("rarity", LETTER, "a letter to Anon about engagement necklaces", "You wrote to Anon offering to make him an engagement necklace, from your own gems or one he finds with your shovel and map.")
	st["rarity_letter"] = true; C.save()
	print("[marry_that_mare] Rarity's letter about the necklace is on its way")

## Payments through the Pay option arrive as "paid" facts (world/mechanics/facts.gd).
func _hook_facts() -> void:
	var facts: Node = get_tree().get_first_node_in_group("mechanics_facts")
	if facts == null or facts == _facts_hooked or not facts.has_method("subscribe"): return
	_facts_hooked = facts
	facts.subscribe(PackedStringArray(["paid"]), _on_paid)

func _on_paid(row: Dictionary) -> void:
	if str(row.get("actor", "")) != "player" or str(row.get("target", "")) != "rarity": return
	var amount := int(row.get("amount", 0))
	if is_instance_valid(order) and order.on_paid(amount): return
	# Just after the necklace or the deposit was paid in full, more bits are an overpayment.
	if Time.get_ticks_msec() / 1000.0 - _settled_at < OVERPAY_S:
		refund(amount, "You'd already paid Rarity in full"); return
	# (the shovel loan is free now: other payments to Rarity are hers)

## Bits paid in full a moment ago: more within OVERPAY_S seconds go back (order.gd sets it too).
const OVERPAY_S := 60.0
var _settled_at := -1000.0
func settled() -> void: _settled_at = Time.get_ticks_msec() / 1000.0

## Rarity hands `amount` bits back to Anon from her purse (or, if her purse can't, they come back anyway).
func refund(amount: int, why: String) -> void:
	if amount <= 0: return
	var game: Variant = Mods.get("game")
	var error := str(BITS.pay_player(game, C.pony(get_tree(), "rarity"), "rarity", amount)) if is_instance_valid(game) else "no game"
	if not error.is_empty():
		var store: Object = C.store(get_tree())
		if store != null: store.credit_bits(amount)
	dig.say("%s: she gave you %d bits back." % [why, amount])
	print("[marry_that_mare] refund: %d bits back to Anon (%s)" % [amount, why])

## --- giving them back ---------------------------------------------------------------------------
func _belongings() -> Node:
	var mech: Node = load(MECHANICS).of(get_tree())
	return mech.get("belongings") if mech != null else null

func _last_serial() -> int:
	var b := _belongings()
	var n := 0
	if b != null:
		for row: Dictionary in b.items("rarity"): n = maxi(n, int(row.get("n", 0)))
	return n

## The shovel or map handed to Rarity as a gift goes back to her (out of her gift belongings).
func _check_returned() -> void:
	var st := C.state()
	if not bool(st.get("has_shovel", false)): return
	var b := _belongings()
	if b == null: return
	# any shovel or map from him still among her gifts (not by serial: the game reuses numbers)
	for row: Dictionary in b.items("rarity").duplicate():
		var id := str(row.get("id", ""))
		if str(row.get("from", "")) != "player" or not id in [C.SHOVEL, C.GEM_MAP]: continue
		b.take("rarity", id)
		_mark_returned(id)
	C.save()

## When Rarity takes the gem and chain (order.gd), a shovel or map in the briefcase goes back too.
func collect_loan() -> void:
	if not bool(C.state().get("has_shovel", false)): return
	for id: String in [C.SHOVEL, C.GEM_MAP]:
		if not bool((C.state().get("returned", {}) as Dictionary).get(id, false)) and C.take_one(get_tree(), id):
			_mark_returned(id)

func _mark_returned(id: String) -> void:
	var st := C.state()
	var back: Dictionary = st.get("returned", {})
	back[id] = true; st["returned"] = back
	var both := bool(back.get(C.SHOVEL, false)) and bool(back.get(C.GEM_MAP, false))
	if not both:
		dig.say("Rarity has her %s back. Return the %s too%s." % ["shovel" if id == C.SHOVEL else "gem map", "gem map" if id == C.SHOVEL else "shovel", " for your deposit" if int(st.get("deposit", 0)) > 0 else ""])
		C.save(); return
	var deposit := int(st.get("deposit", 0))
	st["has_shovel"] = false; st["deposit"] = 0; st["returned"] = {}; C.save()
	var refund := ""
	if deposit > 0:
		var game: Variant = Mods.get("game")
		var error := str(BITS.pay_player(game, C.pony(get_tree(), "rarity"), "rarity", deposit)) if is_instance_valid(game) else "no game"
		if not error.is_empty():   # her purse can't cover it: the deposit comes back anyway
			var store: Object = C.store(get_tree())
			if store != null: store.credit_bits(deposit)
		refund = " She gave you your %d-bit deposit back." % deposit
	dig.say("Rarity has her shovel and gem map back.%s You can borrow them again any time." % refund)
	var context: Variant = Mods.get("game").get("world_context") if is_instance_valid(Mods.get("game")) else null
	if context != null: context.record("gift", "Anon gave Rarity back the gem shovel and map she lent him.", ["rarity"], ["player"])
	print("[marry_that_mare] loan: shovel and map returned (deposit %d)" % deposit)
	_update_lore()

func _maud(asked: String) -> void:
	if not _match(asked, "\\b(trade|swap|exchange|rock|rocks|gem|gems)\\b"): return
	if _close_to("maud_pie") == null: return
	if C.count(get_tree(), C.ROCK) <= 0: return
	if not C.take_one(get_tree(), C.ROCK): return
	var gem: String = C.COMMON_GEMS[randi() % C.COMMON_GEMS.size()]
	if not C.grant(get_tree(), C.gem_id(gem)): C.grant(get_tree(), C.ROCK); dig.say("No room for the gem in your briefcase."); return
	dig.say("Maud traded your rock for a rough %s." % gem)
