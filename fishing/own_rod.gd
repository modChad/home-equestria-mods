extends Node3D
## Fishing: your own rod. It is an ordinary briefcase item ("food:fishing-rod", sold beside the
## furniture tent by stand.gd). While it is in your hand its model gives way to a working rod: the
## game's own fishing_rod.gd on a mount of ours, with this mod's line, so everything the pier's
## rods do works on any water. The item never leaves the inventory, so it can't be lost or doubled.
const ID := "food:fishing-rod"
const ROD := preload("res://world/minigames/fishing/fishing_rod.gd")
const MOUNT := preload("res://mods/fishing/own_mount.gd")
const HANDS := preload("res://mods/fishing/own_hands.gd")
var mod: Node              # main.gd
var host: Node             # the game (the shape of fishing_runtime.gd, which main.gd reads)
var companions: Node       # never any
var hands: Node
var dock: Node3D
var rod: Node3D
var _item: Node3D
var _out := false          # the rod is out. Kept apart from _item: the game frees the item the moment you put it away,
                          # and a freed object compares equal to null, so "no item now" looked like "nothing changed"

func in_hand() -> bool: return is_instance_valid(_item) and is_instance_valid(hands) and is_instance_valid(hands.rod)

func _ready() -> void: process_physics_priority = -70   # before the hands (-65) pose it

func _physics_process(_delta: float) -> void:
	var inv: Node = mod.tanks.inventory()
	if inv == null:
		if in_hand(): _put_away()
		return
	var found: Node3D; var side := ""
	for s: String in inv.held:
		var it: Variant = inv.held[s]
		if is_instance_valid(it) and str((it as Node).get_meta("item_id", "")) == ID: found = it; side = s; break
	if (_out and (found == null or not is_instance_valid(_item) or found != _item or side != str(hands.side))) or (not _out and found != null):
		_put_away()
		if found != null: _take_out(inv, found, side)
	if in_hand() and side == "desktop": _item.set_meta("held_tool_grip", hands.rod.global_transform)

func _take_out(inv: Node, item: Node3D, side: String) -> void:
	if not is_instance_valid(rod): _make(inv)
	host = mod.tanks._game; hands.inventory = inv; dock.inventory = inv
	_item = item; _out = true; _show_item(false)
	rod.global_transform = item.global_transform; rod.visible = true
	hands.hold(rod, side); rod.grip.collision_layer = 0

func _put_away() -> void:
	_out = false
	if is_instance_valid(hands) and is_instance_valid(hands.rod): hands.release()
	if is_instance_valid(rod): rod.visible = false; rod.grip.collision_layer = 0
	if is_instance_valid(_item):
		_show_item(true)
		if _item.has_meta("held_tool_grip"): _item.remove_meta("held_tool_grip")
	_item = null

func _show_item(on: bool) -> void:
	for c in _item.get_children(): if c is Node3D and not c is CollisionShape3D: (c as Node3D).visible = on

func _make(inv: Node) -> void:
	dock = MOUNT.new(); dock.name = "OwnRodMount"; dock.set_meta("own_rod_mount", true); dock.inventory = inv; add_child(dock)
	hands = HANDS.new(); hands.name = "OwnRodHands"; add_child(hands); hands.setup(dock, inv)
	rod = ROD.new(); rod.name = "OwnRod"; dock.add_child(rod); dock.rods.append(rod)

func _exit_tree() -> void: _put_away()
