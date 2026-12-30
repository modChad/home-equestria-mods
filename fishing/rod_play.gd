extends Node
## Fishing, desktop: the clicks of whichever rod you hold, the pier's or your own. Hold the left
## button to draw the rod back and throw farther (a tap throws as before); right click changes the
## bait, from what is in your briefcase. One piece of bait goes with each fish that bites.
const TABLE := preload("res://mods/fishing/catch_table.gd")
const CHARGE_TIME := 1.1
const TAP := .18
const FAR := 1.35
var host: Node
var bait := ""
var _drawn := -1.0         # seconds the button has been down, or < 0
var _drawn_rod: Node3D
var _hud_in := 0.0

## The hands that hold the player's rod now, desktop or VR, or null.
func hands() -> Node:
	if host.own_in_hand(): return host.own.hands
	for r: Node in host._rods:
		if not is_instance_valid(r) or host.is_own(r): continue
		var h: Node = host._hands_for(r)
		return h if is_instance_valid(h) and is_instance_valid(h.get("rod")) else null
	return null

func _can(h: Node) -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and (h.can_act() if h.has_method("can_act") else bool(h.call("_available")))

func on_input(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton): return false
	var h := hands()
	if h == null or str(h.get("side")) != "desktop" or not _can(h): _cancel(); return false
	var rod: Node3D = h.rod; var own: bool = host.is_own(rod); var state := str(rod.line.state)
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				if state == "ready": _drawn = 0.0; _drawn_rod = rod; return true
				if state == "bite" and own: rod.line.hook(); h.set("_cast_pose", -.4)
				return own
			if _drawn >= 0.0:
				var held := _drawn; _cancel()
				if state == "ready": throw(rod, h, held)
				return true
			return own
		MOUSE_BUTTON_RIGHT:
			if event.pressed and state == "ready": next_bait(h.inventory); return true
			return own
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if own:
				if event.pressed: rod.reel(.22)
				return true
	return false

func throw(rod: Node3D, h: Node, held: float) -> void:
	var power := 1.0 if held < TAP else lerpf(1.0, FAR, clampf((held - TAP) / CHARGE_TIME, 0.0, 1.0))
	rod.cast(-h.inventory.camera.global_basis.z, power); h.set("_cast_pose", .6)

func _cancel() -> void:
	if _drawn < 0.0: return
	_drawn = -1.0; _drawn_rod = null; host.hud.charge(-1.0)

func _process(delta: float) -> void:
	var h := hands()
	if _drawn >= 0.0:
		if h == null or h.rod != _drawn_rod or not _can(h) or str(h.rod.line.state) != "ready": _cancel()
		else:
			_drawn += delta
			var k := clampf((_drawn - TAP) / CHARGE_TIME, 0.0, 1.0)
			if _drawn > TAP: host.hud.charge(k); h.set("_cast_pose", -.55 * k)
	_hud_in -= delta
	if _hud_in > 0.0: return
	_hud_in = .2
	var show := h != null and str(h.get("side")) == "desktop" and _can(h) and str(h.rod.line.state) == "ready"
	if bait != "" and h != null and count(h.inventory, bait) <= 0 and str(h.rod.line.state) == "ready": bait = ""
	if h != null and str(h.rod.line.state) == "ready": h.rod.line.bait = bait
	host.hud.bait(_label(h.inventory) if show else "")

func _label(inv: Node) -> String:
	if bait != "": return "On the hook: %s (%d left)   [RMB] Change" % [str(TABLE.baits()[bait].name).to_lower(), count(inv, bait)]
	for id: String in TABLE.baits(): if count(inv, id) > 0: return "Bare hook   [RMB] Add bait"
	return ""

func _slot(inv: Node, id: String) -> int:
	var slots: Array = inv.inventory.slots
	for i in slots.size():
		if not (slots[i] as Dictionary).is_empty() and str(slots[i].id) in TABLE.baits()[id].items and inv.inventory.available(i) > 0: return i
	return -1

func count(inv: Node, id: String) -> int:
	var n := 0; var slots: Array = inv.inventory.slots
	for i in slots.size():
		if not (slots[i] as Dictionary).is_empty() and str(slots[i].id) in TABLE.baits()[id].items: n += int(inv.inventory.available(i))
	return n

func next_bait(inv: Node) -> void:
	var order: Array = [""] + TABLE.baits().keys(); var at := order.find(bait)
	for i in range(1, order.size() + 1):
		var id := str(order[(at + i) % order.size()])
		if id == "" or count(inv, id) > 0: bait = id; break
	_hud_in = 0.0
	if bait != "": preload("res://mods/fishing/sounds.gd").play_ui(host, "click", -8.0)

## The fish took it: one piece less (main.gd, when the player's fish bites).
func used(inv: Node) -> void:
	if bait == "": return
	var i := _slot(inv, bait)
	if i < 0: return
	var token: String = inv.inventory.take(i)
	if token != "": inv.inventory.consume(token)

## VR (untested): bait held in the free hand and touched to the rod, trigger pressed, goes on the hook.
func vr_bait(inv: Node, rod: Node3D, item: Node3D) -> bool:
	for id: String in TABLE.baits():
		if str(item.get_meta("item_id", "")) in TABLE.baits()[id].items and item.global_position.distance_to(rod.global_position) < .3:
			bait = id; inv._haptic("left"); return true
	return false
