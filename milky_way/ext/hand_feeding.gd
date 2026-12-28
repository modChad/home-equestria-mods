extends "res://world/relationships/hand_feeding.gd"
## Milky Way: a full bottle of her own milk handed to her goes back into her stock (her bottle belt)
## instead of being drunk, while she has room (6); with full bags she politely declines. Any other pony, or any other item: the game's own
## feeding and gifting, unchanged.

const MW_ID := "milky_way"
const MW_MILK := "food:milky-way-milk"


func _offer(side: String, item: RigidBody3D, pony: Node3D, id: String) -> void:
	if id == MW_MILK and str(pony.get_meta("relationship_id", "")) == MW_ID and _mw_restock(side, item):
		return
	super(side, item, pony, id)


func _mw_restock(side: String, item: RigidBody3D) -> bool:
	var host: Node = get_tree().get_first_node_in_group("milky_way")
	var milking: Variant = host.get("milking") if host != null else null
	if milking == null or not milking.has_method("restock"): return false
	if int(milking.call("stock")) >= int(milking.get("STOCK")):
		# Full belt: she keeps her hooves off it and says so; Anon keeps the bottle.
		if milking.has_method("_react"):
			milking.call("_react", "full_bags", "Anon is offering you another bottle of your milk, but your bottle belt is already full (six bottles). Tell him kindly to keep it, or drink it himself.")
		return true
	var inventory: Node = game.inventory
	var token := str(item.get_meta("token", ""))
	var store: RefCounted = inventory.inventory
	if not store.loans.has(token) or not store.consume(token): return false
	inventory.held.erase(side); inventory.loose.erase(token); inventory._track.erase(side); inventory._claim(side, false)
	item.queue_free(); inventory._refresh_holding()
	inventory._haptic(side)
	milking.call("restock")
	return true
