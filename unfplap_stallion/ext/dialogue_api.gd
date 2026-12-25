extends "res://mods/unfplap/dialogue/api.gd"
## Stallion Parts for unfplap: "Partners react during intercourse". Her act note (unfplap's act.note, built here in
## act_prompt) gets one line more during his act: what she feels of him (the size word, the build and flaring, his
## climax), from Stallion Parts' provider (act_note; "" with the setting off or outside an act). Never a line of its
## own, never for bystanders (unfplap's act.bystander is not touched). Without the provider the note is unfplap's.

## For tests and debugging: shows that this extension is applied.
const STALLION_NOTE := 1


func act_prompt(values: ActValues) -> String:
	var note := super(values)
	var tree := Engine.get_main_loop() as SceneTree
	var provider: Node = tree.get_first_node_in_group("stallion_parts_provider") if tree != null else null
	if not is_instance_valid(provider) or not provider.has_method("act_note"):
		return note
	# Stallion Parts 0.2.5 and later take her id (the foal line reads her heat); earlier ones do not.
	var ours := str(provider.call("act_note_for", values.pony_id)) if provider.has_method("act_note_for") else str(provider.call("act_note"))
	if ours.is_empty():
		return note
	return ours if note.is_empty() else note + " " + ours
