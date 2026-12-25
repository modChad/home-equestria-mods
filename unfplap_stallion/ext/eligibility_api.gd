extends "res://mods/unfplap/eligibility/api.gd"
## Stallion Parts for unfplap: unfplap's eligibility service, with young onlookers left out of its witness pass for every
## unfplap act while the player has Stallion Parts' parts on, entirely (memory/perception.gd witnesses(): no
## witnessed_scene record, thought or impression for them). While the player has Stallion Parts' parts on (their
## provider, group "stallion_parts_provider": ready_for_act; the parts are on only an adult stallion pony), a pony unfplap
## reads as young answers Age.NONE, the answer unfplap itself gives a pony with no identity, which its witness pass
## skips. Adult onlookers keep unfplap's own answer, and every other player (a human Anon, a mare, a pony without the
## parts) gets unfplap's service unchanged.

const PROVIDER_GROUP := "stallion_parts_provider"


func witness_age(pony: Node) -> Age:
	var age := super(pony)
	if age == Age.YOUNG and _stallion_act():
		return Age.NONE
	return age


static func _stallion_act() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var provider: Node = tree.get_first_node_in_group(PROVIDER_GROUP) if tree != null else null
	return is_instance_valid(provider) and provider.has_method("ready_for_act") and bool(provider.call("ready_for_act"))
