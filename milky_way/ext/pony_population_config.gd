extends "res://world/population/pony_population_config.gd"
## Milky Way doesn't live in town: visit.gd puts her on the roster while she is visiting and takes
## her off after. This keeps her out of the player's population file, so the file stays valid if
## this mod is removed (apply_data refuses unknown ponies).

const MW_ID := "milky_way"


func apply_data(data: Variant, available: Dictionary = {}) -> bool:
	# Drop her from incoming data first: an older file (or the population tool) may carry her.
	if data is Dictionary and data.get("assignments") is Dictionary and data.assignments.has(MW_ID):
		data = data.duplicate(true); data.assignments.erase(MW_ID)
	return super(data, available)


func as_dict() -> Dictionary:
	var d: Dictionary = super()
	if d.get("assignments") is Dictionary: d.assignments.erase(MW_ID)
	return d

