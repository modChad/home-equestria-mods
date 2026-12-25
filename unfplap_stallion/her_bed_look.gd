extends SkeletonModifier3D
## Her gaze on the bed (bed_mount_refined.gd, switch G): a modifier placed just before unfplap's missionary pose on her
## skeleton that hands that pose its look point at each update (his eyes; with F held, a point part of the way from his
## eyes to his mouth), so unfplap's own missionary gaze (its neck shares and its level) turns her head to him as it does
## for its human Anon. unfplap gives no point when her partner is a pony (its act body is skipped for him), so without
## this her head lies as its pose leaves it. unfplap's own render writes its point earlier in the frame; this runs inside
## the skeleton's update, after it.
## The kiss's eyes (bed_mount_refined.gd): the same modifier placed just before a head rig's eye motion hands that eye
## motion its target (`eye_point`, world) eased in by `eye_weight` with the fixation's weight to full, and a floor for
## its lid closure (`lids`). The game writes its own target, weight and closure each physics tick just before the head
## rig's update (and unfplap's act stare holds her lids, overriding the expressions' touches), so they are handed on
## here.

var pose_node: Node
var point := Vector3.INF
var eyes: Object
var eye_point := Vector3.INF
var eye_weight := 0.0
var lids := 0.0


func _process_modification_with_delta(_delta: float) -> void:
	if point.is_finite() and is_instance_valid(pose_node):
		pose_node.set("look_point", point)
	if eyes == null or not is_instance_valid(eyes):
		return
	if eye_weight > 0.001 and eye_point.is_finite():
		var now: Variant = eyes.get("target_world")
		var weight := float(eyes.get("target_weight"))
		var from: Vector3 = now if now is Vector3 and (now as Vector3).is_finite() and weight > 0.001 else eye_point
		eyes.set("target_world", from.lerp(eye_point, eye_weight))
		eyes.set("target_weight", lerpf(weight, 1.0, eye_weight))
	if lids > 0.001:
		eyes.set("expression_closure", maxf(float(eyes.get("expression_closure")), lids))
