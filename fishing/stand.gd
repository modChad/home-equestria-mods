extends Node
## Fishing: one thing for sale on the ground by the market's furniture tent, back each day at 06:00
## (as tanks.gd does for the aquarium): your own rod, the garden pond. The display is ours and its
## stock is in the mod's state, never in the game's food section.
const DISPLAY := preload("res://world/food/food_display.gd")
var host: Node                  # main.gd
var id := ""                    # the item
var key := ""                   # state key: {"sold_day"}
var spots: Array = []           # Vector2, in the tent's frame
var clear := Vector3(1, 1, 1)   # room it needs
var solid := Vector3.ONE        # its block for ponies. Always inside the item or behind it: buying needs a clear line to it
var solid_at := Vector3.ZERO    # moved from standing in the middle
var card := Vector3.ZERO
var item_at := Transform3D.IDENTITY
var dress: Callable             # -> Node3D it stands in or on
var _in := 0.0
var _display: Node3D
var _block: CollisionShape3D

func _physics_process(delta: float) -> void:
	_in -= delta
	if _in > 0.0: return
	_in = 1.0
	if host.tanks.inventory() == null: return
	if is_instance_valid(_display):
		if _display.is_inside_tree() and not sold() and _display.available_count() == 0: _display.restock(); _block.disabled = false
		return
	var anchor: Node3D = host.tanks.tent()
	# The tank first, so its place is taken before ours is chosen.
	if anchor == null or not anchor.is_inside_tree() or not is_instance_valid(host.tanks._display): return
	var at: Transform3D = host.tanks.clear_ground(anchor, spots, clear)
	if at.origin.is_finite(): _put_up(anchor, at)

func _stock() -> Dictionary:
	var st: Dictionary = host.state()
	if not st.get(key) is Dictionary: st[key] = {"sold_day": -1}
	return st[key]

func sold() -> bool:
	var day := int(_stock().get("sold_day", -1))
	return day >= 0 and day >= host.tanks._trading_day()

func _put_up(anchor: Node3D, at: Transform3D) -> void:
	var display: Node3D = DISPLAY.new()
	display.name = "FoodShop_" + key; display.display_id = "horseville:market:" + key
	display.item_ids = PackedStringArray([id]); display.columns = 1; display.build_surface = false
	var slot: Array[Transform3D] = [item_at]; var cards: Array[Transform3D] = [Transform3D(Basis.IDENTITY, card)]
	display.slot_transforms = slot; display.card_transforms = cards; display.top_level = true
	if sold(): display.restore_stock({"display_id": display.display_id, "taken": ["0:" + id]})
	display.transform = at
	display.stock_changed.connect(func(state: Dictionary) -> void:
		if (state.get("taken", []) as Array).is_empty(): return
		_stock()["sold_day"] = host.tanks._trading_day(); _block.set_deferred("disabled", not dress.is_valid()); Mods.save_changed())
	anchor.add_child(display); _display = display
	if dress.is_valid(): display.add_child(dress.call())
	var body := StaticBody3D.new(); body.collision_layer = 1; body.collision_mask = 0
	_block = CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = solid; _block.shape = box
	_block.position = solid_at + Vector3.UP * (solid.y * .5 + .02); _block.disabled = sold() and not dress.is_valid(); body.add_child(_block); display.add_child(body)
	print("[fishing] ", key, ": for sale by the furniture tent at ", at.origin.snapped(Vector3.ONE * .01), " (sold out today)" if sold() else "")

func _exit_tree() -> void: if is_instance_valid(_display): _display.queue_free()
