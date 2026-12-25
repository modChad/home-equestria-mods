extends "res://mods/unfplap/offer/fan_sensor.gd"
## Stallion Parts for unfplap: unfplap's idle offer sensor, with a mare lying beside a pony player on the same bed found
## whichever way he faces. unfplap finds a pony player's missionary partner only in front of his view (LYING_DOT, about
## 39 degrees to her middle), so lying side by side on a bed, where she is beside or a little behind his head and the
## game holds a lying view to 70 degrees, the act key's hint never shows. A human Anon gets the pony in his couch's
## other seat at any facing (_seat_partner); this gives the pony player the same. Only when unfplap's own scan found
## nopony, and only while the missionary is open to him (the provider's missionary_ready: an adult stallion pony with
## the parts on and Stallion Parts' "Missionary" on); every other player gets unfplap's sensor unchanged. Everything
## after the find is unfplap's own: the offer's checks (awake, bed, settled, relationship, eligibility) and the start.
## Modifications by modChad (0.4.9).

const PROVIDER_GROUP := "stallion_parts_provider"
## How far from him she may lie (m, across the bed) and how far above or below (m).
const PARTNER_REACH_M := 1.6
const PARTNER_RISE_M := 0.6


func _discover(eye: Vector3, forward: Vector3, pony_form: bool) -> void:
	super(eye, forward, pony_form)
	if pony_form and not is_instance_valid(_lying) and _stallion_bed():
		_lying = _bed_partner()


## The nearest mare lying down on the bed he lies or sits on, or null.
static func _bed_partner() -> Node3D:
	var rig: Node3D = WORLD.player_rig()
	if not is_instance_valid(rig):
		return null
	var seat: Variant = WORLD.anon().seat()
	var at: Vector3 = (seat as Node3D).global_position if seat is Node3D and is_instance_valid(seat) else rig.global_position
	var own: RID = rig.get_rid() if rig is CollisionObject3D else RID()
	var bed: Node3D = WORLD.bed_under(at, own)
	if bed == null:
		return null
	var best: Node3D = null
	var best_sq := PARTNER_REACH_M * PARTNER_REACH_M
	for mare: Node3D in WORLD.mares():
		if mare == rig or rig.is_ancestor_of(mare) or not mare.has_method("posture_status"):
			continue
		var status: Dictionary = mare.posture_status()
		if str(status.get("requested", "")) != "lie_down":
			continue
		if absf(mare.global_position.y - at.y) > PARTNER_RISE_M:
			continue
		var flat := Vector2(mare.global_position.x - at.x, mare.global_position.z - at.z).length_squared()
		if flat > best_sq:
			continue
		var hers: RID = (mare as CollisionObject3D).get_rid() if mare is CollisionObject3D else RID()
		if WORLD.bed_under(mare.global_position, hers) != bed:
			continue
		best = mare
		best_sq = flat
	return best


## As ext/pose_specs.gd: the missionary is open to him only while the provider says so.
static func _stallion_bed() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var provider: Node = tree.get_first_node_in_group(PROVIDER_GROUP) if tree != null else null
	return is_instance_valid(provider) and provider.has_method("missionary_ready") and bool(provider.call("missionary_ready"))
