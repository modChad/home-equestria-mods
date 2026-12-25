extends "res://mods/unfplap/anatomy/player.gd"
## Stallion Parts for unfplap: unfplap's player part, answering for its human part when the player is an adult
## stallion pony with Stallion Parts' parts on him (their provider node, group "stallion_parts_provider", found at
## runtime). Every public member of the part is then answered from his own member through the provider; anyone else (a
## human Anon, a mare, any pony without the parts) gets unfplap's own part unchanged (super).
## - The adults-only gate is the parts mod's (an exact adult stallion at the adult pony scale): asked at the act's start;
##   track() and showing() then ask only whether the parts are still on (Stallion Parts rechecks its gate itself and
##   takes them off when it fails). The parts gone mid-act: unfplap's act is stopped through its own stop, the mount
##   ends and the part reads as absent.
## - No mount could start for his act (the member alone refused, no marked mare, a bone missing, his missionary off):
##   the whole body is tried after the member alone; with none, unfplap's act is stopped once its start is through.
## - The mount (mount.gd) runs from encounter(true) to encounter(false). unfplap makes no part calls in POSING_IN, so
##   the mount runs from its own frame then, aimed at her body until the first track() gives her opening.
## - The part is reported ready (showing) only once he is erect, so no contact starts dropped or sheathed.
## - Depth: unfplap turns the mouse into centimetres and scores a stroke by its share of the shaft, so if told his real
##   length, a long member on a big body would need a huge sweep and strokes would read shallow or not at all. It is told
##   its own nominal length whatever his size (TOLD_LENGTH_M), so a stroke of the hand scores the same at every size, and
##   the depth it gives back is taken as that share of his whole reach (track).
## - The act's kind: member_act.gd, with nothing of him drawn but his member, unless Stallion Parts' "Your body in acts"
##   says the whole body (mount.gd and the bed mounts).
## Nothing of unfplap is preloaded here beyond the base's own preloads.

const MOUNT := preload("res://mods/unfplap_stallion/mount.gd")
const BED_MOUNT := preload("res://mods/unfplap_stallion/bed_mount.gd")
## The Refined missionary (Stallion Parts' "Missionary style", 0.3.7 and later).
const BED_MOUNT_REFINED := preload("res://mods/unfplap_stallion/bed_mount_refined.gd")
const MEMBER_ACT := preload("res://mods/unfplap_stallion/member_act.gd")
const PROVIDER_GROUP := "stallion_parts_provider"
## unfplap's own nominal shaft (its readiness/thrust_state.gd NOMINAL_SHAFT_M, what it uses with no part shown).
const TOLD_LENGTH_M := 0.2
## For tests and debugging: shows that this extension is applied (stallion_facade() returns it on the live part).
const STALLION_FACADE := 1

var _mount: MOUNT


func stallion_facade() -> int:
	return STALLION_FACADE


func stallion_mount() -> Node:
	return _mount if is_instance_valid(_mount) else null


func _provider() -> Node:
	if not is_inside_tree():
		return null
	var node := get_tree().get_first_node_in_group(PROVIDER_GROUP)
	if not is_instance_valid(node) or not node.has_method("ready_for_act"):
		return null
	return node


## A pony player form: this extension's branch; any other form is unfplap's own part.
func _pony() -> bool:
	return WORLD.anon().form_is_pony()


## The parts are on him and his gate holds (the parts come off the moment it fails).
func _ours() -> bool:
	var provider := _provider()
	return provider != null and bool(provider.call("ready_for_act"))


func _mounted() -> bool:
	return is_instance_valid(_mount) and _mount.active


func _ready_part() -> bool:
	return _mounted() and _mount.part_ready()


func _ensure() -> bool:
	if _pony():
		return _ours()
	return super()


func prepare() -> bool:
	return _ensure()


func showing() -> bool:
	if not _pony():
		return super()
	if not _ours():
		_parts_gone()
		return false
	return _ready_part()


func apply_live() -> void:
	if not _pony():
		super()


func track(target: Vector3, rear: Vector3, up: Vector3, bed: bool, penetration_m: float,
		delta: float, mare_anchor: Node3D, attached := true) -> void:
	if not _pony():
		super(target, rear, up, bed, penetration_m, delta, mare_anchor, attached)
		return
	if not _ours():
		_parts_gone()
		return
	if _mounted():
		# unfplap's metres are a share of the length it was told less its pelvis gap (its reach()): that share of his reach.
		var gap: float = SETTINGS.pelvis_gap_m.get_num()
		var share := clampf(penetration_m / maxf(TOLD_LENGTH_M - gap, 0.02), 0.0, 1.0)
		_mount.on_track(target, rear, share * _mount.reach_m(gap), mare_anchor)


func set_aim(normal: Vector3, opening: Vector3, pitch := 0.0) -> void:
	super(normal, opening, pitch)
	if _pony() and _mounted():
		_mount.on_aim(normal, opening)


func hip_offset_wanted() -> Vector3:
	return Vector3.ZERO if _pony() else super()


func reset_pelvis() -> void:
	if not _pony():
		super()


func girth_at(opening: Vector3) -> float:
	if not _pony():
		return super(opening)
	var provider := _provider()
	if provider == null or not _ready_part():
		return -1.0
	return float(provider.call("girth_at", opening))


func tip_world() -> Vector3:
	if not _pony():
		return super()
	var provider := _provider()
	return provider.call("tip_world") if provider != null and _mounted() else Vector3.INF


func tip_center() -> Vector3:
	if not _pony():
		return super()
	return tip_world()


func shaft_radii(count := 8) -> PackedFloat32Array:
	if not _pony():
		return super(count)
	var provider := _provider()
	if provider == null:
		var none := PackedFloat32Array()
		none.resize(maxi(count, 1))
		return none
	return provider.call("shaft_radii", count)


func root_now() -> Vector3:
	if not _pony():
		return super()
	var provider := _provider()
	return provider.call("root_world") if provider != null and _mounted() else Vector3.INF


func root_natural() -> Vector3:
	if not _pony():
		return super()
	return root_now()


func shaft_length_m() -> float:
	if not _pony():
		return super()
	return TOLD_LENGTH_M if _ready_part() else 0.0


func debug_scale() -> Vector3:
	if not _pony():
		return super()
	return Vector3.ONE if _mounted() else Vector3.ZERO


func reset_state() -> void:
	if not _pony():
		super()


func encounter(on: bool) -> void:
	if not _pony():
		super(on)
		return
	_in_encounter = on
	if on:
		_begin_mount()
	else:
		_end_mount()


func _begin_mount() -> void:
	var provider := _provider()
	if provider == null or not bool(provider.call("gate_now")):
		return
	# unfplap's missionary (a bed act): the bed mount, only with "Missionary" on (the pose table lets the act start for
	# him only then; a bed act begun any other way gets no mount, and is stopped).
	var whole: Script = MOUNT
	if MOUNT.act_family() == "bed":
		if not provider.has_method("missionary_ready") or not bool(provider.call("missionary_ready")):
			_stop_act.call_deferred("his missionary is off")
			return
		whole = BED_MOUNT
		if provider.has_method("missionary_style") and str(provider.call("missionary_style")) == "refined":
			whole = BED_MOUNT_REFINED
	var kind := whole
	if provider.has_method("act_body") and str(provider.call("act_body")) == "member":
		kind = MEMBER_ACT
	_start_mount(kind, provider)
	if not _mounted() and kind != whole:
		_start_mount(whole, provider)
	if not _mounted():
		_stop_act.call_deferred("no mount could start")


## A mount of `kind` begun (the kept one when it is of that kind, else a new one).
func _start_mount(kind: Script, provider: Node) -> void:
	if is_instance_valid(_mount) and _mount.get_script() != kind and not _mount.active:
		remove_child(_mount)
		_mount.queue_free()
		_mount = null
	if not is_instance_valid(_mount):
		_mount = kind.new()
		_mount.name = "StallionMount"
		add_child(_mount)
	_mount.begin(provider, WORLD.player_rig())


## The parts came off mid-act (their gate failed, or the avatar went): unfplap's act is stopped through its own stop
## (Stallion Parts' hider goes on while unfplap's act does), then the mount ends.
func _parts_gone() -> void:
	if _mounted():
		_mount._stop_her_act("the parts came off")
	_end_mount()


## No mount for his act: unfplap's act stopped through its own stop (the mount's, with her found as the mount finds
## her: the pony unfplap marks for this act, never one a kept mount had before). Called once unfplap's start is
## through: during it her act is not yet in a state its stop applies to.
func _stop_act(why: String) -> void:
	if _mounted() or not _pony():
		return
	if not is_instance_valid(_mount):
		_mount = MOUNT.new()
		_mount.name = "StallionMount"
		add_child(_mount)
	_mount.mare = _mount._find_mare()
	_mount._session = null
	_mount._stop_her_act(why)


func _end_mount() -> void:
	if is_instance_valid(_mount) and _mount.active:
		_mount.end()


func _exit_tree() -> void:
	_end_mount()
