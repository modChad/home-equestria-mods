extends RefCounted
## Fishing: makes the game's furniture code use ext/furnishing_rules.gd. Another mod can load the
## scripts below while the game boots, before our extension stands at the rules' path; they then keep
## the rules as they were (their preload constant), and a tank could be bought but never placed.
## Compiling such a script again reads the path anew (the way Watch Party's hooks.gd does it).
## Nothing has been made from them yet when main.gd calls this.
const RULES := "res://world/housing/furnishing_rules.gd"
const HOLDERS := ["res://world/housing/home_furnishing.gd", "res://world/inventory/inventory_store.gd",
	"res://world/inventory/item_tags.gd", "res://world/mechanics/gifts/belongings.gd"]
const TANK := "food:aquarium"

static func repair() -> void:
	if not bool(load(RULES).call("has", TANK)):
		push_warning("[fishing] tank: the furniture rules were not extended; tanks can't be placed"); return
	var again: PackedStringArray = []; var failed: PackedStringArray = []
	for path: String in HOLDERS:
		if not ResourceLoader.has_cached(path): continue   # loaded later, it finds the new rules itself
		# The script and what it extends (other mods' layers), lowest first.
		var chain: Array[Script] = []
		var script := load(path) as Script
		while script != null: chain.push_front(script); script = script.get_base_script()
		var stale := false
		for layer: Script in chain:
			stale = stale or _holds_old(layer)
			if stale and layer.reload() != OK: failed.append(path.get_file()); break
		if stale: again.append(path.get_file())
		if stale and not failed.has(path.get_file()) and chain.any(_holds_old): failed.append(path.get_file())
	if not failed.is_empty(): push_warning("[fishing] tank: could not refresh %s; tanks may not be placeable" % ", ".join(failed))
	else: print("[fishing] tank: furniture rules ready", " (refreshed %s)" % ", ".join(again) if not again.is_empty() else "")

static func _holds_old(script: Script) -> bool:
	for value: Variant in script.get_script_constant_map().values():
		if value is Script and (value as Script).get_script_constant_map().has("SURFACES") and not bool((value as Script).call("has", TANK)): return true
	return false
