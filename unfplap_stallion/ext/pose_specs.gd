extends "res://mods/unfplap/shared/pose_specs.gd"
## Stallion Parts for unfplap: unfplap's pose table, with its missionary open to the pony form for an adult stallion
## with Stallion Parts on him, only while "Missionary" is on (Stallion Parts' settings) and unfplap's Anatomy is anything
## but Never (at Never unfplap gives the act no part, so no mount of his would run). The provider answers for the parts
## and the setting (missionary_ready: the parts are on him only while their adults-only gate holds). Every other pose,
## form and player reads unfplap's table unchanged; a mare, a filly or colt, or a stallion without the parts never gets
## the missionary as a pony. The bed act itself is the patch's (ext/anatomy_player.gd picks it); unfplap keeps its human
## act body, its camera and its hands out for any pony player on its own.

const PROVIDER_GROUP := "stallion_parts_provider"
## Loaded when asked, not preloaded: unfplap's settings preload its pose catalogue, which reads this table.
const UNFPLAP_SETTINGS := "res://mods/unfplap/settings/api.gd"


## The missionary row, with the pony form added while the stallion may have it; every other row as unfplap has it.
static func spec(id: String) -> Dictionary:
	var row: Variant = SPECS.get(id)
	if not row is Dictionary:
		return {}
	if id == MISSIONARY and _stallion_bed():
		var opened := (row as Dictionary).duplicate()
		opened["forms"] = ["human", "pony"]
		return opened
	return row


## As unfplap's, with the pony form on the desktop admitted to the missionary while the stallion may have it.
static func supports(id: String, form: String, view: String) -> bool:
	var row: Variant = spec(id)
	if not row is Dictionary or (row as Dictionary).is_empty():
		return false
	var forms_value: Variant = (row as Dictionary).get("forms")
	var views_value: Variant = (row as Dictionary).get("views")
	return forms_value is Array and form in (forms_value as Array) \
		and views_value is Array and view in (views_value as Array)


static func _stallion_bed() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	var provider := tree.get_first_node_in_group(PROVIDER_GROUP)
	if not is_instance_valid(provider) or not provider.has_method("missionary_ready") or not bool(provider.call("missionary_ready")):
		return false
	var settings := load(UNFPLAP_SETTINGS) as Script
	return settings != null and bool(settings.call("anatomy_on"))
