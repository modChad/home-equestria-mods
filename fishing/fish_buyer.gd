extends "res://world/painting/art_buyer.gd"
## Fishing: selling fish at the market, the way the boutique buys paintings (art_buyer.gd): stand by
## Golden Harvest at the market with a fish in hand and she names a price; hand it over to sell
## it. She pays the fish's list value, out of her own purse.
const KEEPER := "golden_harvest"
func _init() -> void:
	name = "FishBuyers"
	buyers = {KEEPER: {"landmark": "landmark:horseville_market", "radius": 35.0, "price": [1, 1]}}
func price_for(_pony: String, item_id: String) -> int: return maxi(1, preload("res://world/inventory/item_catalog.gd").value(item_id))
func held_paintings() -> Array[String]:
	var ids: Array[String] = []
	var inv := _inventory(); var held: Variant = inv.get("held") if inv != null else null
	if held is Dictionary:
		for item: Variant in (held as Dictionary).values():
			if is_instance_valid(item) and str((item as Node).get_meta("item_id", "")).begins_with("food:fish-"): ids.append(str((item as Node).get_meta("item_id")))
	return ids
func offer(market: Node, pony: String, item_id: String) -> bool:
	if not (market.call("buy_offer_for", pony, item_id) as Dictionary).is_empty(): return true
	var price := price_for(pony, item_id); var who := pony.replace("_", " ").capitalize()
	var fish := str(preload("res://world/inventory/item_catalog.gd").definition(item_id).get("name", "fish")).to_lower()
	if str((market.call("buy_offer", pony, item_id, price) as Dictionary).get("status", "")) == "completed":
		_say("%s will pay %d bits for the %s. Hand it to her to sell it." % [who, price, fish]); return true
	var key := "%s:%s" % [pony, item_id]
	if not _said.has(key) or Time.get_ticks_msec() - int(_said[key]) >= int(REPEAT_SECONDS * 1000.0):
		_said[key] = Time.get_ticks_msec(); _say("%s would like the %s, but she can't pay for it right now." % [who, fish])
	return false
