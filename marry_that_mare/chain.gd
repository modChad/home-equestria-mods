extends Node
## Marry that Mare, step 2: the chain. Once Rarity has the necklace rumour going (she gave Anon
## her shovel), 1-2 in-game days after his first gem a random friend walks up to him, says a line
## of her own (the AI, in her voice, hinting she knows what it's for) and hands him a plain
## silver chain. Never Rarity (she makes the necklace) and never a mare he's dating, engaged to or
## married to. If no friend is near when the day comes, it waits until one is.
## State (Mods.state): first_gem_day, chain_due, chain_given, chain_from, rumour.
const C := preload("res://mods/marry_that_mare/common.gd")
const CHAIN := "food:mtm-chain"
const LOOK := 70.0          ## m: friends this close can be sent
const GREET := 3.0          ## m: she speaks from here
const WALK_LIMIT := 60.0    ## s: gives up the walk (tries again later)
const RUMOUR := "Word is going round Ponyville that Anon has been asking Rarity about gems and digging for one himself, for a necklace. Everypony suspects he's planning to propose to someone special."
const GREETING := "[Observed situation, not player speech] You heard the rumour going round Ponyville: Anon has been hunting gems for a necklace, and everypony suspects he's going to propose to someone special. You had a plain silver chain to spare, so you walked up to give it to him for that necklace. Now that you're beside him, hand it over with one or two short lines in your own voice and manner, hinting (playfully, in character) that you know what it's for. Don't guess who he'll propose to."
var dig: Node
var _clock := 0.0
var _courier: Node3D = null
var _courier_id := ""
var _walked := 0.0
var force := false   ## test: send one now (ignores the day)

func _process(dt: float) -> void:
	_clock -= dt
	if _courier != null: _walk(dt); return
	if _clock > 0.0: return
	_clock = 5.0
	var st := C.state()
	_note_first_gem(st)
	if bool(st.get("chain_given", false)) or C.count(get_tree(), CHAIN) > 0: return
	if not force and (not st.has("chain_due") or C.today() < int(st.chain_due)): return
	var pick := _pick_friend()
	if pick.is_empty(): return
	_courier = pick.node; _courier_id = pick.id; _walked = 0.0
	print("[marry_that_mare] chain: %s is bringing the chain" % _courier_id)

## Records the day of the first gem and when the chain is due (1-2 days later).
func _note_first_gem(st: Dictionary) -> void:
	if st.has("first_gem_day"): return
	var found: Dictionary = st.get("found", {})
	var any := false
	for g: String in C.GEMS:
		if int(found.get(C.gem_id(g), 0)) > 0 or C.count(get_tree(), C.gem_id(g)) > 0: any = true
	if not any: return
	st["first_gem_day"] = C.today(); st["chain_due"] = C.today() + 1 + randi() % 2; C.save()

## Called when Rarity hands over the shovel: the rumour goes round town.
func spread_rumour() -> void:
	var st := C.state()
	if bool(st.get("rumour", false)): return
	var game: Variant = Mods.get("game")
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	if context == null or director == null: return
	var everypony: Array = (director.get("characters") as Dictionary).keys() if director.get("characters") is Dictionary else []
	context.record("rumour", RUMOUR, everypony, ["rarity"])
	st["rumour"] = true; C.save()
	print("[marry_that_mare] rumour spread to %d ponies" % everypony.size())

func _pick_friend() -> Dictionary:
	var at := C.player_position(get_tree())
	if at == Vector3.INF: return {}
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	var options: Array = []
	for n: Node in get_tree().get_nodes_in_group("ai_characters"):
		if not n is Node3D: continue
		var id := str(n.get_meta("relationship_id", n.name)).to_lower()
		if id == "rarity" or id.is_empty(): continue
		var ident: Variant = n.get("identity")
		if ident is Resource and bool(ident.get("filly")): continue
		var r := C.bond(n)
		var stage := str(r.get("stage", "acquaintance"))
		if stage in ["dating", "engaged", "married"]: continue
		if not C.bypass and stage not in ["friend", "close_friend"]: continue
		if (n as Node3D).global_position.distance_to(at) > LOOK: continue
		if director != null and director.has_method("engaged") and director.engaged(id): continue
		if n.get_node_or_null("Navigator") == null: continue
		options.append({"id": id, "node": n})
	if options.is_empty(): return {}
	return options[randi() % options.size()]

func _walk(dt: float) -> void:
	_walked += dt
	var at := C.player_position(get_tree())
	if not is_instance_valid(_courier) or at == Vector3.INF or _walked > WALK_LIMIT:
		print("[marry_that_mare] chain: %s didn't reach Anon; trying again later" % _courier_id)
		_end(); return
	var nav: Node = _courier.get_node_or_null("Navigator")
	var gap := _courier.global_position.distance_to(at)
	if gap > GREET:
		if fmod(_walked, 1.0) < dt and nav != null: nav.go_to(at)
		return
	if nav != null: nav.stay()
	var offset := at - _courier.global_position; offset.y = 0.0
	if offset.length() > 0.1 and _courier.has_method("face_direction"): _courier.face_direction(offset.normalized())
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	var spoke: bool = director == null or bool(director.begin_player_greeting(_courier_id, GREETING))
	if not spoke: return   # the director is busy: she waits beside him and tries again next frame
	if not C.grant(get_tree(), CHAIN):
		dig.say("Your briefcase is full: no room for the chain."); _end(); return
	var st := C.state(); st["chain_given"] = true; st["chain_from"] = _courier_id; C.save()
	var name := str(_courier_id).replace("_", " ").capitalize()
	dig.say("%s gave you a plain silver chain." % name)
	var context: Variant = game.get("world_context") if is_instance_valid(game) else null
	if context != null: context.record("gift", "%s gave Anon a plain silver chain for the necklace everypony thinks he's making." % name, [_courier_id], ["player"])
	force = false
	_end()

func _end() -> void:
	_courier = null; _courier_id = ""; _walked = 0.0
