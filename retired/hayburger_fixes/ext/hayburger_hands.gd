extends "res://world/minigames/hayburger/hayburger_hands.gd"
## Hayburger Fixes (modChad): on desktop, holding any kitchen food (an unfinished burger, a
## topping, a burnt patty) with the crosshair on the scraps bin, the whole bin glows and the hint
## reads "[LMB] to dispose". The click itself is the game's own (the bin takes it).

func interaction_hint() -> Dictionary:
	if available() and inventory._desktop and bench.held.has("desktop"):
		var destination: Dictionary = _desktop_destination()
		if not destination.is_empty() and bench.is_bin(destination.get("collider")) and _desktop_place_clear(destination):
			var bin: Node3D = bench.call("scraps_bin") if bench.has_method("scraps_bin") else null
			var hint := {"target": bench.held.desktop, "text": "[LMB] to dispose   [Q] Drop", "point": destination.point}
			if is_instance_valid(bin): hint.target = bin; hint.outline = bin
			return hint
	return super()
