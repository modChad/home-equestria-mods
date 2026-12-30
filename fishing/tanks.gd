extends Node
## Fishing: aquariums. The tank is an ordinary item (merge/world/food/definitions.json
## "aquarium") that the game's own furniture placement stands in Anon's home
## (ext/furnishing_rules.gd). This node
## - keeps one for sale on the ground beside the market's furniture tent, back each day at 06:00;
##   the display is ours and its stock is in the mod's state, never in the game's food section
##   (food_world.gd refuses a save that lists a counter it does not know);
## - gives every tank out in the world its water and fish (tank.gd);
## - keeps the fish with the tank: state.tanks {item token: [{id, length}]}. Put away in the
##   briefcase a tank loses its token, so its fish wait in state.tanks_packed for the next tank
##   taken out of the case (a newly bought one, token "food_...", starts empty).
const ID := "food:aquarium"
const TANK := preload("res://mods/fishing/tank.gd")
const DISPLAY := preload("res://world/food/food_display.gd")
const FURNISHING := preload("res://world/housing/home_furnishing.gd")
const ANCHOR := "RNLScenery/Town/Market/tent_friagram_pinkish_01"
const SHOP_ID := "horseville:market:aquarium"
const RESTOCK_HOUR := 6.0
## Places to stand it, in the tent's frame (its open front is +Z; counter at z 6.3, x -2.1 to 2.1).
## The first with flat, clear ground is used.
const SPOTS := [Vector2(3.6, 6.9), Vector2(4.2, 7.6), Vector2(3.6, 8.2), Vector2(4.9, 6.6), Vector2(-3.6, 8.2), Vector2(0.0, 9.2)]
## Held on the desktop: lower and further out, so it does not fill the view.
const HOLD := Transform3D(Basis.IDENTITY, Vector3(0, -.42, -.55))
var host: Node   # main.gd
var _game: Node
var _ready_world := false
var _scan := 0.0
var _shop_in := 0.0
var _display: Node3D
var _block: CollisionShape3D
var _missing: Dictionary = {}   # token -> scans it has been gone
var _told_no_room := false

func _ready() -> void:
	add_to_group("interaction_hint_sources")
	Mods.world_ready.connect(func(game: Node) -> void: _game = game; _ready_world = true; _missing.clear())
	Mods.world_closed.connect(func(_g: Node) -> void: _ready_world = false; _game = null; _display = null)

func inventory() -> Node:
	if not _ready_world or not is_instance_valid(_game) or not is_instance_valid(_game.get("world_context")): return null
	var inv: Variant = _game.get("inventory")
	return inv if is_instance_valid(inv) and (inv as Node).is_inside_tree() and (inv as Node).get("inventory") != null else null

func _physics_process(delta: float) -> void:
	if not _ready_world: return
	_scan -= delta; _shop_in -= delta
	if _scan <= 0.0:
		_scan = .25
		var inv := inventory()
		if inv != null: _keep(inv)
	if _shop_in <= 0.0:
		_shop_in = 1.0
		if inventory() != null: _shop()

# ---------------------------------------------------------------- the tanks

func _keep(inv: Node) -> void:
	var loans: Dictionary = inv.inventory.loans
	var st: Dictionary = host.state()
	if not st.get("tanks") is Dictionary: st["tanks"] = {}
	if not st.get("tanks_packed") is Array: st["tanks_packed"] = []
	var changed := false
	for token: String in st.tanks.keys():
		if loans.has(token): _missing.erase(token); continue
		_missing[token] = int(_missing.get(token, 0)) + 1
		if _missing[token] < 3: continue
		_missing.erase(token)
		if not (st.tanks[token] as Array).is_empty(): st.tanks_packed.append(st.tanks[token])
		st.tanks.erase(token); changed = true
	for token: Variant in inv.loose:
		var item: Variant = inv.loose[token]
		if not is_instance_valid(item) or str((item as Node).get_meta("item_id", "")) != ID or not loans.has(token): continue
		if not st.tanks.has(token):
			st.tanks[str(token)] = [] if str(token).begins_with("food_") or st.tanks_packed.is_empty() else st.tanks_packed.pop_back()
			changed = true
		if inv.held.get("desktop") == item and item.get_meta("hold_offset", HOLD) != HOLD: item.set_meta("hold_offset", HOLD)
		if (item as Node).get_node_or_null("FishTank") == null:
			var tank: Node3D = TANK.new(); tank.name = "FishTank"
			(item as Node).add_child(tank); tank.setup_tank(item, inv, host.state)
	if changed: Mods.save_changed()

## Holding a tank or the trophy on the desktop, ahead of the game's own hint: where it goes and
## how, or why not.
func interaction_hint() -> Dictionary:
	var inv := inventory()
	if inv == null or not bool(inv.get("_desktop")): return {}
	var item: Variant = inv.held.get("desktop")
	if not is_instance_valid(item) or not str((item as Node).get_meta("item_id", "")) in [ID, "food:derby-trophy"]: return {}
	var spot: Dictionary = FURNISHING.plan(inv, "desktop")
	if not spot.is_empty():
		return {"target": item, "point": spot.point, "text": "Click or Shift+Q · Place it here   Wheel · Turn" if spot.ok else str(spot.why), "outline": null, "visible_pick": true}
	var home: Node3D = FURNISHING.nearest_home(get_tree(), (item as Node3D).global_position)
	var here: bool = home != null and home.has_method("contains") and home.contains(inv.camera.global_position + Vector3.DOWN * 1.2)
	return {"target": item, "text": ("Look at the floor to place it" if here else "Place it in your own home") + "   1-5 · Put away   Q · Throw",
		"point": (item as Node3D).global_position, "outline": null, "visible_pick": true}

## Placing a tank or the trophy with a left click on a green spot, as for the garden pond. The game's
## own Shift+Q works too.
func on_input(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return false
	var inv := inventory()
	if inv == null or not bool(inv.get("_desktop")) or not inv._mouse_captured() or preload("res://autoload/typing_guard.gd").active(): return false
	var item: Variant = inv.held.get("desktop")
	if not is_instance_valid(item) or not str((item as Node).get_meta("item_id", "")) in [ID, "food:derby-trophy"]: return false
	if inv.case == null or inv.case.visible or bool(inv.get("_desktop_wrist")): return false
	return bool(FURNISHING.plan(inv, "desktop").get("ok", false)) and FURNISHING.place(inv, "desktop")

## E on the desktop (main.gd routes the key here): the tank being looked at, if it wants it.
func desktop_use() -> bool:
	var inv := inventory()
	if inv == null: return false
	for item: Variant in inv.loose.values():
		if not is_instance_valid(item): continue
		var tank: Node = (item as Node).get_node_or_null("FishTank")
		if tank != null and tank.desktop_use(): return true
	return false

# ---------------------------------------------------------------- the one for sale

func _stock() -> Dictionary:
	var st: Dictionary = host.state()
	if not st.get("tank_shop") is Dictionary: st["tank_shop"] = {"sold_day": -1}
	return st.tank_shop

## Counts days from one 06:00 to the next.
func _trading_day() -> int:
	var clock: Node = get_node_or_null("/root/TimeOfDay")
	if clock == null: return 0
	return int(clock.get("day")) - (0 if float(clock.get("hours")) >= RESTOCK_HOUR else 1)

func _sold() -> bool:
	return int(_stock().get("sold_day", -1)) >= _trading_day() and int(_stock().get("sold_day", -1)) >= 0

func _shop() -> void:
	if is_instance_valid(_display):
		if not _display.is_inside_tree(): return
		if not _sold() and _display.available_count() == 0: _display.restock(); _block.disabled = false
		return
	var anchor := tent()
	# Wait for the tent's own goods, so the clear-ground test sees them.
	if anchor == null or not anchor.is_inside_tree() or anchor.get_node_or_null("ShopDisplay_furniture") == null: return
	var at := _spot(anchor)
	if not at.origin.is_finite(): return
	var display: Node3D = DISPLAY.new()
	display.name = "FoodShop_aquarium"; display.display_id = SHOP_ID
	display.item_ids = PackedStringArray([ID]); display.columns = 1; display.build_surface = false
	var slot: Array[Transform3D] = [Transform3D.IDENTITY]
	var card: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(.33, .002, .36))]
	display.slot_transforms = slot; display.card_transforms = card
	display.top_level = true
	if _sold(): display.restore_stock({"display_id": SHOP_ID, "taken": ["0:" + ID]})
	display.transform = at
	display.stock_changed.connect(_on_stock)
	anchor.add_child(display)
	_display = display
	# Solid, so nopony walks through it; inside the item's own box, which clicks reach first.
	var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0
	_block = CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(.88, .98, .36); _block.shape = box
	_block.position.y = .52; _block.disabled = _sold(); body.add_child(_block); display.add_child(body)
	print("[fishing] tank: for sale by the furniture tent at ", at.origin.snapped(Vector3.ONE * .01), " (sold out today)" if _sold() else "")

## The market's furniture tent, or null while it isn't there. The shops exist for a few seconds of a
## new world before their setup() gives them the game; asking them for the tent then calls a method
## on nothing, which a player's build answers with a segfault (0.8.0 crashed on every load).
func tent() -> Node3D:
	var shops: Variant = _game.get("shop_world") if is_instance_valid(_game) else null
	if not is_instance_valid(shops) or not (shops as Node).is_inside_tree() or not shops.has_method("_anchor") or not is_instance_valid(shops.get("game")): return null
	return shops._anchor(ANCHOR)

func _on_stock(state: Dictionary) -> void:
	if (state.get("taken", []) as Array).is_empty(): return
	_stock()["sold_day"] = _trading_day()
	if is_instance_valid(_block): _block.set_deferred("disabled", true)
	Mods.save_changed()

## The first spot with flat ground and nothing standing on it, or a non-finite origin.
func _spot(anchor: Node3D) -> Transform3D:
	var at := clear_ground(anchor, SPOTS, Vector3(1.3, 1.1, .9))
	if not at.origin.is_finite() and _streamed and not _told_no_room: _told_no_room = true; print("[fishing] tank: no clear ground by the furniture tent, so none is for sale")
	return at

var _streamed := false
## The first of `spots` (in the tent's frame) with flat ground and `room` metres free above it.
func clear_ground(anchor: Node3D, spots: Array, room: Vector3) -> Transform3D:
	var space := anchor.get_world_3d().direct_space_state
	var turn := Basis(Vector3.UP, anchor.global_rotation.y)
	for spot: Vector2 in spots:
		var foot: Vector3 = anchor.global_position + turn * Vector3(spot.x, 0, spot.y)
		var low := INF; var high := -INF
		for corner: Vector2 in [Vector2.ZERO, Vector2(-room.x, -room.z) * .38, Vector2(room.x, -room.z) * .38, Vector2(-room.x, room.z) * .42, Vector2(room.x, room.z) * .42]:
			var from := foot + turn * Vector3(corner.x, 2.2, corner.y)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1))
			if hit.is_empty(): high = INF; break
			low = minf(low, hit.position.y); high = maxf(high, hit.position.y)
		if not is_finite(high) or not is_finite(low): continue
		_streamed = true
		# Flat, and the ground the tent stands on: never on top of a crate, a counter or an awning.
		if high - low > .06 or absf(high - anchor.global_position.y) > .35: continue
		var query := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new(); box.size = room; query.shape = box
		query.transform = Transform3D(turn, Vector3(foot.x, high + .12 + room.y * .5, foot.z) + turn.z * .1)
		query.collision_mask = 1 | (1 << 17)
		if space.intersect_shape(query, 1).is_empty(): return Transform3D(turn, Vector3(foot.x, high, foot.z))
	return Transform3D(Basis.IDENTITY, Vector3.INF)

func _exit_tree() -> void:
	if is_instance_valid(_display): _display.queue_free()
	var inv := inventory()
	if inv == null: return
	for item: Variant in inv.loose.values():
		if is_instance_valid(item) and (item as Node).get_node_or_null("FishTank") != null: item.get_node("FishTank").queue_free()
