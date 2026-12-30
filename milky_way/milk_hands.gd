extends Node
## Milky Way: milking by hand into an empty milk bottle (milking.gd says when she's agreed).
##
## Desktop: hold the empty bottle, look at one of her teats and hold left-click. The bottle moves
## under the nipple and a hand milks in a rhythm: squeeze (the teat squashes, a squirt goes in),
## relax (it fills again), repeat. SQUEEZES fill a bottle. Letting go pauses; the fill is kept while
## the bottle stays out.
## VR: hold the bottle under a nipple, put the other hand on the teat and squeeze grip: one pull each.
## Human Anon only.

const ID := "milky_way"
const EMPTY := "food-empty:milky-way-milk"
const FULL := "food:milky-way-milk"
const SQUEEZES := 8
const CYCLE := 0.8                  # seconds per squeeze on desktop
const AIM_REACH := 1.4              # camera to nipple
const AIM_OFF := 0.22               # how far off the view line a nipple may be
const VR_BOTTLE_REACH := 0.12       # bottle mouth to nipple
const VR_HAND_REACH := 0.16         # other hand to nipple
const BOTTLE_TOP := 0.1             # bottle mouth above its centre (model is centred)
const STORE := preload("res://world/inventory/inventory_store.gd")
const FOOD := preload("res://world/food/food_interaction.gd")

var host: Node                      # main.gd
var milking: Node                   # milking.gd
var _phase := 0.0
var _active := false
var _blend := 0.0                   # bottle/hand moving in (0) to in place (1)
var _lobe := -1
var _stream: MeshInstance3D
var _squeeze := 0.0
var _presentation: Node             # desktop_anon.gd while we hold its hands
var _audio: AudioStreamPlayer3D
var _squirts: Array[AudioStream] = []
const MIRROR := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)
var _vr_pull := {}                  # side -> seconds left in a VR squeeze
var _vr_grip := {}                  # side -> grip was down last frame


func _ready() -> void:
	add_to_group("interaction_hint_sources")
	process_physics_priority = 1000  # after the inventory has placed held things
	process_priority = -20           # between desktop_anon.gd (-30) and the Anon body (0)
	for n in ["a", "b", "c"]:
		var path := "res://mods/milky_way/sounds/squirt_%s.ogg" % n
		var stream: AudioStream = AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else null
		if stream != null: _squirts.append(stream)
	# The click that starts a squeeze is claimed through the game's input hooks (API 1), so no other
	# mod or game action also acts on it. The hooks report presses only: holding the button to
	# keep squeezing is still read here (_clicking). Without the hooks nothing changes.
	if Mods.has_method("claim_input"): Mods.claim_input(ID, "mouse:left", _on_press, 0, "milking Milky Way")


## A left-click press (Mods.claim_input): ours when it starts milking, i.e. on desktop with her
## empty bottle in hand, aimed at a teat, and she has agreed.
func _on_press(_event: InputEvent) -> bool:
	var inv := _inventory()
	var teats: Node = _teats()
	if inv == null or teats == null or not milking.enabled() or not bool(inv.get("_desktop")): return false
	if _pony_form(inv) or not _clicking_allowed(inv) or not milking.consented(): return false
	var held: Variant = inv.get("held")
	var item: Variant = (held as Dictionary).get("desktop") if held is Dictionary else null
	var camera: Variant = inv.get("camera")
	if not item is Node or not _is_empty(item) or not camera is Camera3D: return false
	return _aimed(teats, camera) >= 0


func _inventory() -> Node:
	var game: Node = Mods.game
	return game.get("inventory") if is_instance_valid(game) else null


# --- the frame ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var inv := _inventory()
	var teats: Node = _teats()
	if inv == null or teats == null or not milking.enabled():
		_stop(teats); return
	if bool(inv.get("_desktop")): _desktop(inv, teats, delta)
	else: _vr(inv, teats, delta)


func _desktop(inv: Node, teats: Node, delta: float) -> void:
	var item: RigidBody3D = inv.held.get("desktop") as RigidBody3D
	var camera: Camera3D = inv.get("camera")
	if camera == null or _pony_form(inv):
		_stop(teats); return
	var lobe := _aimed(teats, camera) if _is_empty(item) else -1
	var want: bool = lobe >= 0 and _clicking(inv) and milking.consented()
	if not want and _blend <= 0.0:
		_stop(teats); return
	if want and not _active:
		_active = true
		milking.started()
	if want: _lobe = lobe
	_blend = move_toward(_blend, 1.0 if want else 0.0, delta * 4.0)
	var i := _lobe
	var nipple: Vector3 = teats.nipple_global(i)
	var hang: Vector3 = teats.hang_global(i)
	var toward := _flat(nipple - camera.global_position, hang)
	# The rhythm: squeeze 0-0.4 (squirt from 0.12), relax 0.4-1.
	if want and _blend >= 1.0:
		var before := _phase
		_phase += delta / CYCLE
		if before < 0.12 and _phase >= 0.12: _squirt(item)
		if _phase >= 1.0:
			_phase -= 1.0
			if _add_squeeze(inv, item, i):
				_blend = 0.0; _active = false
	var p := _phase
	_squeeze = smoothstep(0.0, 0.28, p) * (1.0 - smoothstep(0.4, 0.62, p)) * _blend
	teats.milk[i] = _squeeze; teats.milk[1 - i] = 0.0
	if not is_instance_valid(item): return
	# Right hand: the bottle under the nipple, its mouth just below the tip.
	var bottle := Transform3D(_basis_up(-hang, toward), nipple + hang * (0.05 + BOTTLE_TOP))
	item.global_transform = item.global_transform.interpolate_with(bottle, _blend)
	var presentation: Node = inv.get("desktop_presentation")
	if is_instance_valid(presentation) and presentation.has_method("set_hold_target"):
		var grip_local: Transform3D = inv.hold_local(EMPTY).affine_inverse()
		presentation.set_hold_target("right", item.global_transform * grip_local, "hold")
		# Left hand: the same grip, mirrored, around the teat just above the nipple, from your side.
		# It strips down a little as it squeezes and slides back up as it relaxes.
		var teat := Transform3D(_basis_up(-hang, toward), nipple - hang * (0.03 - 0.014 * _squeeze))
		var left_world := teat * (MIRROR * grip_local * MIRROR)
		var rest: Transform3D = presentation.hand_frame("left") if presentation.has_method("hand_frame") else left_world
		presentation.set_hold_target("left", rest.interpolate_with(left_world, _blend), "hold")
		_presentation = presentation
	_show_stream(nipple, hang, item, p >= 0.12 and p < 0.42 and _blend >= 1.0)


## Your left hand's grip, written after desktop_anon.gd (priority -30) and before the body reads
## it: open-ish on the relax, closing on the squeeze.
func _process(_delta: float) -> void:
	if not is_instance_valid(_presentation) or _blend <= 0.0: return
	var avatar: Node = _presentation.get("avatar")
	if avatar != null and avatar.has_method("set_grip"):
		avatar.set_grip("left", lerpf(0.25, 1.0, _squeeze))


func _vr(inv: Node, teats: Node, delta: float) -> void:
	if _pony_form(inv): return
	var any := false
	for side: String in ["left", "right"]:
		var item: RigidBody3D = inv.held.get(side) as RigidBody3D
		var other := "right" if side == "left" else "left"
		var grip := bool((inv.get("_pressed") as Dictionary).get(other, false))
		var was := bool(_vr_grip.get(other, false))
		_vr_grip[other] = grip
		if not _is_empty(item): continue
		var mouth := item.global_transform * Vector3(0, BOTTLE_TOP, 0)
		var i := _nearest(teats, mouth, VR_BOTTLE_REACH)
		if i < 0: continue
		var hand: Node3D = (inv.get("controllers") as Dictionary).get(other) as Node3D
		if hand == null or hand.global_position.distance_to(teats.nipple_global(i)) > VR_HAND_REACH: continue
		any = true
		var left := float(_vr_pull.get(side, 0.0))
		if grip and not was and left <= 0.0 and milking.consented():
			_vr_pull[side] = 0.3
			_squirt(item)
			inv._haptic(other)
			if _add_squeeze(inv, item, i): _vr_pull[side] = 0.0
		left = maxf(float(_vr_pull.get(side, 0.0)) - delta, 0.0)
		_vr_pull[side] = left
		teats.milk[i] = sin(left / 0.3 * PI) if left > 0.0 else 0.0
		_show_stream(teats.nipple_global(i), teats.hang_global(i), item, left > 0.12)
	if not any:
		for i in 2: teats.milk[i] = 0.0
		_show_stream(Vector3.ZERO, Vector3.DOWN, null, false)


func _stop(teats: Node) -> void:
	_blend = 0.0; _phase = 0.0; _squeeze = 0.0
	if _active: milking.stopped()
	_active = false
	if teats != null: teats.milk = [0.0, 0.0]
	if is_instance_valid(_presentation):
		_presentation.clear_hold_target("left")
		var avatar: Node = _presentation.get("avatar")
		if avatar != null and avatar.has_method("set_grip"): avatar.set_grip("left", null)
	_presentation = null
	_show_stream(Vector3.ZERO, Vector3.DOWN, null, false)


## Left mouse held in play (the game ignores clicks with an unusable item like an empty bottle,
## so it never sets its own eating flag for this).
func _clicking(inv: Node) -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _clicking_allowed(inv)


## In play: the mouse is captured and the briefcase isn't open.
func _clicking_allowed(inv: Node) -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return false
	var case: Variant = inv.get("case")
	return not (case is Node3D and (case as Node3D).visible)


# --- filling -----------------------------------------------------------------------------

## One squeeze into the held bottle. True when that filled it.
func _add_squeeze(inv: Node, item: RigidBody3D, lobe := -1) -> bool:
	if not is_instance_valid(item): return false
	var fill := int(item.get_meta("mw_fill", 0)) + 1
	item.set_meta("mw_fill", fill)
	_show_fill(item, float(fill) / SQUEEZES)
	milking.squeezed(fill)
	if fill < SQUEEZES: return false
	if not _commit_full(inv, item):
		item.set_meta("mw_fill", SQUEEZES - 1); return false
	milking.took_bottle(lobe)
	return true


## The saved part: the empty bottle becomes a full one (like world/items/cider_pour.gd).
func _commit_full(inv: Node, item: RigidBody3D) -> bool:
	var store: RefCounted = inv.inventory
	var token := str(item.get_meta("token", ""))
	if not store.loans.has(token) or str(store.loans[token].id) != EMPTY: return false
	var next: Array = store.slots.duplicate(true)
	var checked: Dictionary = store.loans.duplicate(true)
	if checked[token].get("equipped", false):
		STORE._remove_unit(next, int(checked[token].slot))
		checked[token].erase("equipped")
	checked[token].id = FULL
	checked[token].erase("bites")
	# Put away later, it joins your full bottles rather than going back to the empties' slot.
	for idx in next.size():
		var slot: Dictionary = next[idx]
		if not slot.is_empty() and str(slot.get("id", "")) == FULL and not slot.has("bites"):
			checked[token].slot = idx; break
	if not store._commit(next, checked): return false
	item.set_meta("item_id", FULL)
	item.remove_meta("mw_fill")
	var visual: Node3D = item.get_meta("food_visual", null)
	if visual != null:
		_show_fill(item, 1.0)
		visual.food_id = FULL
		visual.show_full()
		FOOD.configure(item, visual, item.get_child(0) as CollisionShape3D)
	inv._refresh_holding()
	print("[milky_way] filled a bottle")
	return true


## The milk inside rises from the bottom: the edible part scaled up from its base.
func _show_fill(item: RigidBody3D, amount: float) -> void:
	var visual: Node3D = item.get_meta("food_visual", null)
	if visual == null: return
	# The game merges the food's parts: the milk is its (only) edible mesh.
	var edible: Variant = visual.get("_edible")
	var milk: MeshInstance3D = (edible as Array)[0] if edible is Array and not (edible as Array).is_empty() else null
	if milk == null or milk.mesh == null: return
	if not milk.has_meta("mw_authored"): milk.set_meta("mw_authored", milk.transform)
	var authored: Transform3D = milk.get_meta("mw_authored")
	var base := milk.mesh.get_aabb().position.y
	var f := clampf(amount, 0.02, 1.0)
	milk.transform = authored * Transform3D(Basis.from_scale(Vector3(1, f, 1)), Vector3(0, base * (1.0 - f), 0))
	milk.visible = amount > 0.0


## One squirt into the bottle: thinner and higher while it's empty, fuller as it fills.
func _squirt(item: Node3D) -> void:
	if not is_instance_valid(item) or _squirts.is_empty(): return
	if not is_instance_valid(_audio):
		_audio = AudioStreamPlayer3D.new(); _audio.name = "MilkyWayMilkSound"
		_audio.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		_audio.unit_size = 2.0; _audio.max_distance = 12.0
		add_child(_audio)
	var fill := float(item.get_meta("mw_fill", 0)) / SQUEEZES
	_audio.stream = _squirts[randi() % _squirts.size()]
	_audio.pitch_scale = lerpf(1.25, 0.9, fill) * randf_range(0.95, 1.05)
	_audio.volume_db = lerpf(-14.0, -8.0, fill)
	_audio.global_position = item.global_position
	_audio.play()


# --- the milk stream -----------------------------------------------------------------------

func _show_stream(nipple: Vector3, hang: Vector3, item: Node3D, on: bool) -> void:
	if not on or not is_instance_valid(item):
		if is_instance_valid(_stream): _stream.visible = false
		return
	if not is_instance_valid(_stream):
		_stream = MeshInstance3D.new(); _stream.name = "MilkyWayMilkStream"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.0025; cyl.bottom_radius = 0.0018; cyl.height = 1.0
		cyl.radial_segments = 6; cyl.rings = 1
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.98, 0.98, 0.95)
		cyl.material = mat
		_stream.mesh = cyl
		_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_stream)
	var fill := float(item.get_meta("mw_fill", 0)) / SQUEEZES
	var surface := item.global_transform * Vector3(0, lerpf(-0.09, 0.06, fill), 0)
	var top := nipple + hang * 0.004
	var length := maxf(top.distance_to(surface), 0.01)
	var dir := (surface - top) / length
	_stream.global_transform = Transform3D(_basis_up(-dir, Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).scaled_local(Vector3(1, length, 1)), (top + surface) * 0.5)
	_stream.visible = true


# --- hints ---------------------------------------------------------------------------------

func interaction_hint() -> Dictionary:
	var inv := _inventory()
	var teats: Node = _teats()
	if inv == null or teats == null or not milking.enabled() or not bool(inv.get("_desktop")): return {}
	var item: RigidBody3D = inv.held.get("desktop") as RigidBody3D
	var camera: Camera3D = inv.get("camera")
	if not _is_empty(item) or camera == null or _pony_form(inv): return {}
	var i := _aimed(teats, camera)
	if i < 0: return {}
	var text := "Hold click · Milk"
	if milking.left() <= 0: text = "She's empty for today"
	elif not milking.consented(): text = "Ask Milky Way first"
	return {"target": host.her(), "text": text, "point": teats.nipple_global(i), "outline": null}


# --- helpers -------------------------------------------------------------------------------

func _teats() -> Node:
	if host == null: return null
	var her: Node3D = host.her()
	return host.teats_for(her) if her != null else null


## Milking is for human Anon only (AnonPony has no hands).
func _pony_form(inv: Node) -> bool:
	return inv.has_method("_pony_form") and inv.call("_pony_form") != null


func _is_empty(item: Node) -> bool:
	return is_instance_valid(item) and str(item.get_meta("item_id", "")) == EMPTY


## The nipple you're looking at, or -1.
func _aimed(teats: Node, camera: Camera3D) -> int:
	var best := -1; var best_off := AIM_OFF
	var fwd := -camera.global_basis.z
	for i in 2:
		var n: Vector3 = teats.nipple_global(i)
		if n == Vector3.INF: continue
		var to := n - camera.global_position
		var along := to.dot(fwd)
		if along <= 0.05 or to.length() > AIM_REACH: continue
		var off := (to - fwd * along).length()
		if off < best_off: best_off = off; best = i
	return best


func _nearest(teats: Node, p: Vector3, reach: float) -> int:
	var best := -1; var best_d := reach
	for i in 2:
		var d := p.distance_to(teats.nipple_global(i))
		if d < best_d: best_d = d; best = i
	return best


static func _flat(v: Vector3, axis: Vector3) -> Vector3:
	var f := v - axis * v.dot(axis)
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD


## A basis with +Y along `up` and -Z as near `forward` as allowed.
static func _basis_up(up: Vector3, forward: Vector3) -> Basis:
	var y := up.normalized()
	var z := -(forward - y * forward.dot(y)).normalized()
	if z.length() < 0.5: z = y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z).orthonormalized()
