extends Node
## Inspect Fix (modChad), entry script.
## The game's inspect panel (world/ui/profile/pony_profile_view.gd) writes one line under each
## level bar with no word wrap. At Crush that line is long ("14 / 60 min together to New Couple ·
## You can ask now, in your own words" plus the dots) and pushes the whole panel off the screen.
## This turns wrap on for that line and puts the dots on a line of their own. No game file changed.

const VIEW := "res://world/ui/profile/pony_profile_view.gd"
const WATCH := preload("res://mods/inspect_fix/watch.gd")
const WATCH_NAME := "InspectFixWatch"


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_scan(get_tree().root)   # a panel made before this mod started


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _scan(node: Node) -> void:
	_on_node_added(node)
	for child: Node in node.get_children(): _scan(child)


func _on_node_added(node: Node) -> void:
	var script := node.get_script() as Script
	if script == null or script.resource_path != VIEW: return
	if node.is_node_ready(): _fix(node)
	else: node.ready.connect(_fix.bind(node), CONNECT_ONE_SHOT)   # it builds its labels in _ready


func _fix(view: Node) -> void:
	if not is_instance_valid(view) or view.has_node(WATCH_NAME): return
	var watch: Node = WATCH.new()
	watch.name = WATCH_NAME
	view.add_child(watch)
	print("[inspect_fix] inspect panel fixed")
