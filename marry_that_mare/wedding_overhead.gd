extends "res://world/ai/overhead_dialogue.gd"
## Marry that Mare: the game's own overhead words (world/ai/overhead_dialogue.gd, same look and
## size, the same Subtitles settings), for the wedding's lines only, with two changes:
## - always over her head, also when Anon looks away: never moved to the bottom caption;
## - `lift` raises it, so several lines from one pony stack (wedding_lines.gd sets it).
## Everything else is the game's. _update_pose() is the game's own (0.3.3) with those two changes.
var lift := 0.0   ## m above the game's usual spot (before distance growth)

func _ensure_fallback(_viewer_node: Node3D) -> void: pass   # no bottom caption
func _update_fallback(_show_words: bool) -> void: pass

## Its height in metres (before distance growth), for stacking.
func line_height() -> float:
	return (ink.mesh as QuadMesh).size.y if is_instance_valid(ink) and ink.mesh is QuadMesh else 0.15

func _update_pose() -> void:
	if not is_inside_tree(): return
	var actor: Node3D = _actor.get_ref() if _actor != null else null
	if not is_instance_valid(actor) or not actor.is_inside_tree() or actor.is_queued_for_deletion():
		clear()
		return
	var anchor: Vector3 = actor.speech_indicator_point() if actor.has_method("speech_indicator_point") else (actor.listen_point() if actor.has_method("listen_point") else actor.global_position) + Vector3.UP * 0.4
	var viewer: Node3D = _viewer.get_ref() if _viewer != null else null
	if not is_instance_valid(viewer): viewer = preload("res://world/player_view.gd").camera(self)
	var growth := 1.0
	if is_instance_valid(viewer) and viewer.is_inside_tree():
		growth = clampf(viewer.global_position.distance_to(anchor) / NEAR_DISTANCE, 1.0, MAX_GROWTH)
	anchor += Vector3.UP * (BUBBLE_LIFT + lift * growth)
	if not anchor.is_finite():
		visible = false; looking_at_speaker = false
		return
	var facing := viewer.global_basis.orthonormalized() if is_instance_valid(viewer) and viewer.is_inside_tree() else Basis.IDENTITY
	if not facing.is_finite():
		visible = false; looking_at_speaker = false
		return
	global_transform = Transform3D(facing.scaled(Vector3.ONE * growth), anchor)
	looking_at_speaker = actor.is_visible_in_tree()
	visible = subtitle_enabled and not text.is_empty() and _layout_ready and looking_at_speaker
