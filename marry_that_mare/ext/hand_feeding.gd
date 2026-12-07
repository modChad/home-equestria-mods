extends "res://world/relationships/hand_feeding.gd"
## Marry that Mare: Rarity's shovel and gem map are only lent, so they can only be handed to Rarity.
## Held out to anypony else, she doesn't take it and a message says why (hand_feeding.gd _offer is
## where every held-out item is given; the game's own path runs for everything else).
const MTM_LENT := ["food:mtm-shovel", "food:mtm-gem-map"]

func _offer(side: String, item: RigidBody3D, pony: Node3D, id: String) -> void:
	if id in MTM_LENT:
		var who := str(pony.get_meta("relationship_id", ""))
		if who.is_empty() and pony.get("identity") != null: who = str(pony.get("identity").get("id"))
		if who.to_lower() != "rarity":
			var dig: Node = get_tree().get_first_node_in_group("mtm_dig")
			if dig != null: dig.say("That's Rarity's %s: you can only give it back to her." % ("shovel" if id == MTM_LENT[0] else "gem map"))
			return
	super._offer(side, item, pony, id)
