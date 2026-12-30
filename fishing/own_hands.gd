extends "res://world/minigames/fishing/fishing_hands.gd"
## Fishing: the game's rod hands, holding your own rod. The rod is an item in the inventory's hand,
## so the hand counts as busy and the briefcase keeps its keys (Q, 1-5, I); this only poses the
## rod, and in VR (untested) casts, lifts and cranks it exactly as the pier's rods.
func can_act() -> bool: return super._available()
## A menu or a chat box doesn't take the line out of the water: the item is still in your hand.
func _available() -> bool: return is_instance_valid(inventory) and is_instance_valid(inventory.get("camera"))
func hold(own: Node3D, hand_side: String) -> void:
	if not own.take("player"): return
	rod = own; side = hand_side; _last_point = own.global_position; _trigger = true
	var skip: Array[RID] = []
	if inventory.get("player_body") is CollisionObject3D: skip.append((inventory.player_body as CollisionObject3D).get_rid())
	for item: Variant in inventory.held.values():
		if is_instance_valid(item) and item is CollisionObject3D: skip.append((item as CollisionObject3D).get_rid())
	own.player_excludes = skip
func take(_candidate: Node3D, _side: String) -> bool: return false
func release() -> void:
	_release_reel(); _unglow()
	if is_instance_valid(rod): rod.put_back()
	rod = null; side = ""; _crank_angle = INF
func _input(_event: InputEvent) -> void: pass   # rod_play.gd
func _notification(_what: int) -> void: pass
func grab_offer(_side: String, _sample: Dictionary) -> Dictionary: return {}
func interaction_hint() -> Dictionary:
	if not is_instance_valid(rod) or not can_act(): return {}
	var desktop: bool = inventory._desktop; var text := ""
	match str(rod.line.state):
		"ready": text = "[LMB] Cast · hold to throw farther" if desktop else "Hold trigger, swing rod, release trigger · Cast"
		"bite": text = "[LMB] Hook fish" if desktop else "Lift rod or press trigger · Hook fish"
		"waiting", "hooked": text = "Mouse wheel · Reel in" if desktop else "Other hand: grip + turn crank · Reel in"
	return {"target": rod.grip, "text": text, "point": rod.global_position, "collider": rod.grip} if text != "" else {}
