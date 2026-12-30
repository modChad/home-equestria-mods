extends Node
## Fishing: holes in the ice. In winter the game lays a solid slab over still water
## (world/seasons/ice_slabs.gd), and a cast only bounced off it. Now you look down at the ice near
## the pier, or on any frozen lake with your own rod in hand (0.8.0), and hold E (VR, untested: hold the grip with a free hand on the ice) to cut a hole; a
## cast toward a hole drops into it (line.gd asks aim()). Ponies on the pier cut their own. Up to
## three of yours stay open; all freeze over at 06:00, and go when the ice does.
## The ice under a hole stays solid, so nopony falls in.
const SLAB_GROUP := "ice_slab"
const REACH := 12.0            # metres from the middle of the pier; beyond, only with your own rod
const RADIUS := .34
const SPACING := 1.2
const MINE := 3
const CUT_TIME := 2.5
const AIM := .28               # radians either side of the aim in which a hole draws the cast
const REFREEZE_HOUR := 6.0
const SOUNDS := preload("res://mods/fishing/sounds.gd")
var host: Node                 # main.gd
var dock: Node3D
var holes: Array = []          # [{at, node, pony, slab}]
var _frozen := false
var _tick := 0.0
var _day := -1
var _spot := Vector3.INF       # where the player could cut now
var _why := ""
var _cutting := Vector3.INF
var _progress := 0.0
var _chip := 0.0
var _side := ""                # the VR hand that is cutting
var _rim: Node3D
static var _water_mat: StandardMaterial3D
static var _slush_mat: StandardMaterial3D

func frozen() -> bool: return _frozen

func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = .5; _look_at_lake()
	if not _frozen:
		return
	var inv: Node = host._any_inventory()
	if not is_instance_valid(inv): _stop(); return
	if bool(inv.get("_desktop")): _desktop(inv, delta)
	else: _vr(inv, delta)

# ---------------------------------------------------------------- the lake

func _look_at_lake() -> void:
	if not is_instance_valid(dock): dock = host.pier()
	var names := {}
	for slab: Node in get_tree().get_nodes_in_group(SLAB_GROUP): names[String(slab.name)] = true
	var now := not names.is_empty()
	if now != _frozen:
		_frozen = now
		print("[fishing] ice: the water is ", "frozen: cut a hole to fish" if now else "open again")
		if now: _restore()
		else: _clear(true)
	if not _frozen: return
	# One lake can thaw before another.
	for h: Dictionary in holes.duplicate():
		if h.slab != "" and not names.has(h.slab):
			if is_instance_valid(h.node): h.node.queue_free()
			holes.erase(h); _save()
	if _day >= 0 and _trading_day() != _day:
		_clear(true); print("[fishing] ice: the holes froze over in the night")
	_day = _trading_day()

func _trading_day() -> int:
	var clock: Node = get_node_or_null("/root/TimeOfDay")
	return 0 if clock == null else int(clock.get("day")) - (0 if float(clock.get("hours")) >= REFREEZE_HOUR else 1)

func _clear(forget: bool) -> void:
	_stop()
	for h: Dictionary in holes: if is_instance_valid(h.node): h.node.queue_free()
	holes.clear()
	if forget: _save()

func _save() -> void:
	var rows := []
	for h: Dictionary in holes: rows.append({"x": snappedf(h.at.x, .01), "y": snappedf(h.at.y, .001), "z": snappedf(h.at.z, .01), "pony": h.pony, "slab": h.slab})
	var st: Dictionary = host.state()
	if rows.is_empty() and not st.has("ice_holes"): return
	st["ice_holes"] = {"day": _trading_day(), "holes": rows}
	if Mods.has_method("save_changed"): Mods.save_changed()

## Today's holes, after a load.
func _restore() -> void:
	_day = _trading_day()
	var kept: Variant = host.state().get("ice_holes")
	if not kept is Dictionary or int(kept.get("day", -1)) != _day or not kept.get("holes") is Array: return
	for row: Variant in kept.holes:
		if row is Dictionary: _add(Vector3(float(row.get("x", 0)), float(row.get("y", 0)), float(row.get("z", 0))), bool(row.get("pony", false)), str(row.get("slab", "")))

# ---------------------------------------------------------------- holes

func _add(at: Vector3, pony: bool, slab := "") -> Dictionary:
	var node := Node3D.new(); node.name = "IceHole"; node.top_level = true; add_child(node); node.global_position = at
	node.add_child(_disc()); node.add_child(_slush(1.0, int(absf(at.x * 31.0 + at.z * 17.0))))
	var h := {"at": at, "node": node, "pony": pony, "slab": slab}
	holes.append(h)
	return h

## Opens a hole here. The player's fourth closes his oldest that has no line in it.
func open_hole(at: Vector3, pony := false) -> Dictionary:
	if not pony:
		var mine := holes.filter(func(h: Dictionary) -> bool: return not h.pony)
		if mine.size() >= MINE:
			for h: Dictionary in mine:
				if _in_use(h.at): continue
				h.node.queue_free(); holes.erase(h); break
	var slab := ""
	var under := _ray(at + Vector3.UP * .5, at + Vector3.DOWN * .3, [])
	if not under.is_empty() and (under.collider as Node).is_in_group(SLAB_GROUP): slab = String((under.collider as Node).name)
	var made := _add(at, pony, slab)
	SOUNDS.play_at(self, "ice_break", at, -4.0 if not pony else -10.0)
	SOUNDS.play_at(self, "plop", at, -8.0, .8)
	_chips(at, 22)
	_save()
	return made

func _in_use(at: Vector3) -> bool:
	for rod: Node in host.get("_rods"):
		if is_instance_valid(rod) and rod.line.state != "ready" and rod.line.hole.is_finite() and rod.line.hole.distance_to(at) < .1: return true
	return false

## Is this point over an open hole? (water_release.gd: a fish dropped there swims off.)
func over_hole(at: Vector3) -> bool:
	for h: Dictionary in holes:
		if Vector2(at.x - h.at.x, at.z - h.at.z).length() < RADIUS and absf(at.y - h.at.y) < .4: return true
	return false

## The hole a cast from `tip` along `direction` drops into, or a non-finite point. A pony always
## fishes one in front of her place on the pier, and cuts it if it isn't there yet.
func aim(tip: Vector3, direction: Vector3, pony: bool) -> Vector3:
	if pony: return _pony_hole(tip)
	var best := Vector3.INF; var closest := INF
	var flat := Vector2(direction.x, direction.z)
	if flat.length() < .01: return best
	for h: Dictionary in holes:
		var to: Vector3 = h.at - tip
		var off := absf(flat.angle_to(Vector2(to.x, to.z)))
		var distance := Vector2(to.x, to.z).length()
		# Standing over a hole the rod tip is above it or past it: it always counts.
		if distance < 1.5: off = 0.0
		# Close in, a small step sideways is a big angle: half a metre either side always counts.
		if off > maxf(AIM, atan2(.5, maxf(distance, .3))) or distance > 13.0: continue
		var pitch := absf(asin(clampf(direction.normalized().y, -1, 1)) - asin(clampf(to.normalized().y, -1, 1)))
		var score := off + pitch * .35
		if score < closest and _clear_line(tip, h.at): closest = score; best = h.at
	return best

func _pony_hole(tip: Vector3) -> Vector3:
	if not is_instance_valid(dock): return Vector3.INF
	var side := 1.0 if dock.to_local(tip).x >= 0.0 else -1.0
	for out: float in [6.3, 7.3, 5.6]:
		var want: Vector3 = dock.to_global(Vector3(side * 1.15, 0, -out))
		for h: Dictionary in holes:
			if Vector2(h.at.x - want.x, h.at.z - want.z).length() < SPACING: return h.at
		var found := _check(want + Vector3.UP * 1.0, want + Vector3.DOWN * 2.0, [])
		if found.at.is_finite(): return open_hole(found.at, true).at
	return Vector3.INF

func _by_pier(at: Vector3, more: float) -> bool:
	return is_instance_valid(dock) and Vector2(at.x - dock.global_position.x, at.z - dock.global_position.z).length() <= REACH + more

func _clear_line(from: Vector3, to: Vector3) -> bool:
	var hit := _ray(from, to + Vector3.UP * .1, [])
	return hit.is_empty() or (hit.collider as Node).is_in_group(SLAB_GROUP)

func _ray(from: Vector3, to: Vector3, skip: Array[RID], mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, skip)
	return get_viewport().find_world_3d().direct_space_state.intersect_ray(q)

## Can a hole go where this ray meets the ice? {"at": the water level there or INF, "why", "ice"}.
func _check(from: Vector3, to: Vector3, skip: Array[RID]) -> Dictionary:
	var no := {"at": Vector3.INF, "why": "", "ice": false}
	var hit := _ray(from, to, skip)
	if hit.is_empty() or not (hit.collider as Node).is_in_group(SLAB_GROUP): return no
	no.ice = true
	var top: Vector3 = hit.position
	if not _by_pier(top, 0.0) and not host.own_in_hand(): no.why = "Too far from the pier"; return no
	for h: Dictionary in holes:
		if Vector2(top.x - h.at.x, top.z - h.at.z).length() < SPACING: no.why = "Too close to another hole"; return no
	var slab: Array[RID] = [(hit.collider as CollisionObject3D).get_rid()]
	for angle: float in [0.0, PI * .5, PI, PI * 1.5]:
		var edge := top + Vector3(cos(angle), 0, sin(angle)) * (RADIUS + .2)
		var ice := _ray(edge + Vector3.UP * .3, edge + Vector3.DOWN * .2, skip)
		if ice.is_empty() or not (ice.collider as Node).is_in_group(SLAB_GROUP): no.why = "Too close to the edge"; return no
	var bed := _ray(top + Vector3.DOWN * .02, top + Vector3.DOWN * .6, slab)
	if not bed.is_empty(): no.why = "Too shallow here"; return no
	# Not under the pier or against its posts.
	var q := PhysicsShapeQueryParameters3D.new(); var box := BoxShape3D.new(); box.size = Vector3(.9, 1.1, .9); q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, top + Vector3.UP * .6); q.collision_mask = 1; q.exclude = slab + skip
	if not get_viewport().find_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): no.why = "Something is in the way"; return no
	var water := _ray(top + Vector3.UP * .1, top + Vector3.DOWN * .3, [], 1 << 15)
	return {"at": water.position if not water.is_empty() else top + Vector3.DOWN * .03, "why": "", "ice": true}

# ---------------------------------------------------------------- cutting

func _desktop(inv: Node, delta: float) -> void:
	_spot = Vector3.INF; _why = ""
	var hands: Node = host.play_hands()
	var rod: Variant = hands.get("rod") if hands != null else null
	var with_rod := is_instance_valid(rod)
	var free: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused and (hands == null or bool(hands.call("_available"))) \
		and (rod.line.state == "ready" if with_rod else not inv.hand_busy("desktop"))
	var cam: Camera3D = inv.get("camera")
	if not free or not is_instance_valid(cam) or not (_by_pier(cam.global_position, 4.0) or host.own_in_hand()): _stop(); host.hud.clear_ice(); return
	var skip: Array[RID] = []
	if inv.get("player_body") is CollisionObject3D: skip.append((inv.player_body as CollisionObject3D).get_rid())
	var found := _check(cam.global_position, cam.global_position - cam.global_basis.z * 2.8, skip)
	if not found.ice: _stop(); host.hud.clear_ice(); return
	_spot = found.at; _why = found.why
	if _cutting.is_finite():
		if not _spot.is_finite() or _spot.distance_to(_cutting) > .6 or not _key_held(): _stop()
		else: _advance(delta)
	if _cutting.is_finite(): host.hud.ice("Cutting…", _progress)
	elif _spot.is_finite(): host.hud.ice("Hold [E] · Cut a fishing hole" + ("   [Q] Return rod" if with_rod and not host.own_in_hand() else ""))
	elif not _why.is_empty(): host.hud.ice(_why)
	else: host.hud.clear_ice()

## The held key, apart so a lab can stand in for it.
func _key_held() -> bool: return Input.is_physical_key_pressed(KEY_E)

## E pressed (main.gd routes it here before the game, which would put the rod back).
func desktop_use() -> bool:
	if not _frozen or not _spot.is_finite(): return false
	_begin(_spot); return true

func _vr(inv: Node, delta: float) -> void:
	_spot = Vector3.INF
	for side: String in (["left", "right"] if _side == "" else [_side]):
		var sample: Dictionary = inv.hand_sample(side)
		if not sample.get("active", false) or (inv.hand_busy(side)): if _side == side: _stop(); continue
		var hand: Vector3 = sample.get("grip_position", (sample.get("pose", Transform3D.IDENTITY) as Transform3D).origin)
		if not (_by_pier(hand, 2.0) or host.own_in_hand()): continue
		var found := _check(hand + Vector3.UP * .15, hand + Vector3.DOWN * .35, [])
		if not found.at.is_finite(): if _side == side: _stop(); continue
		_spot = found.at
		var gripping := float(sample.get("grip", 0.0)) > .6
		if _cutting.is_finite():
			if not gripping or _spot.distance_to(_cutting) > .6: _stop()
			else:
				_advance(delta)
		elif gripping: _side = side; _begin(_spot)
		return

func interaction_hint() -> Dictionary:
	if not _frozen or not _spot.is_finite(): return {}
	var inv: Node = host._any_inventory()
	if not is_instance_valid(inv) or bool(inv.get("_desktop")): return {}   # desktop has its own line (hud.gd)
	return {"target": host.any_rod(), "text": "Hold grip on the ice · Cut a fishing hole", "point": _spot + Vector3.UP * .2, "outline": null}

func _begin(at: Vector3) -> void:
	_cutting = at; _progress = 0.0; _chip = 0.0
	if is_instance_valid(_rim): _rim.queue_free()
	_rim = Node3D.new(); _rim.top_level = true; add_child(_rim); _rim.global_position = at

func _advance(delta: float) -> void:
	var step := floori(_progress * 5.0)
	_progress += delta / CUT_TIME
	if floori(_progress * 5.0) != step or _rim.get_child_count() == 0:
		for c in _rim.get_children(): c.queue_free()
		_rim.add_child(_slush(clampf(_progress + .1, 0.0, 1.0), int(absf(_cutting.x * 31.0 + _cutting.z * 17.0))))
	_chip -= delta
	if _chip <= 0.0:
		_chip = .32
		SOUNDS.play_at(self, "ice_scrape", _cutting, -8.0, randf_range(.88, 1.12)); _chips(_cutting, 7)
	if _progress >= 1.0:
		var at := _cutting; _stop(); open_hole(at)

func _stop() -> void:
	_cutting = Vector3.INF; _progress = 0.0; _side = ""
	if is_instance_valid(_rim): _rim.queue_free()
	_rim = null

# ---------------------------------------------------------------- looks

## Dark open water, just over the ice's own surface.
static func _disc() -> MeshInstance3D:
	if _water_mat == null:
		_water_mat = StandardMaterial3D.new(); _water_mat.albedo_color = Color("1d4a5e"); _water_mat.roughness = .12; _water_mat.metallic_specular = .6
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for i in 18:
		var a := TAU * i / 18.0; var b := TAU * (i + 1) / 18.0
		var ra := RADIUS * (1.0 + .06 * sin(a * 3.0 + 1.0)); var rb := RADIUS * (1.0 + .06 * sin(b * 3.0 + 1.0))
		st.add_vertex(Vector3.ZERO); st.add_vertex(Vector3(cos(a) * ra, 0, sin(a) * ra)); st.add_vertex(Vector3(cos(b) * rb, 0, sin(b) * rb))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _water_mat; mi.position.y = .02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 60.0
	return mi

## The ring of slushy lumps round the edge; `amount` of the way round.
static func _slush(amount: float, seed_value: int) -> MeshInstance3D:
	if _slush_mat == null:
		_slush_mat = StandardMaterial3D.new(); _slush_mat.albedo_color = Color("e6f3f8"); _slush_mat.roughness = .55
		_slush_mat.rim_enabled = true; _slush_mat.rim = .3
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value + 5
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 22
	var lump := SphereMesh.new(); lump.radius = .5; lump.height = 1.0; lump.radial_segments = 8; lump.rings = 3
	for i in count:
		var a := TAU * i / count + rng.randf_range(-.09, .09); var r := RADIUS + rng.randf_range(-.005, .06)
		var size := Vector3(rng.randf_range(.11, .19), rng.randf_range(.05, .10), rng.randf_range(.08, .14)); var turn := rng.randf_range(-.4, .4); var tilt := rng.randf_range(-.3, .3)
		if float(i) / count > amount: continue
		var basis_ := Basis(Vector3.UP, -a + PI * .5 + turn) * Basis(Vector3.RIGHT, tilt * .5) * Basis.from_scale(size)
		st.append_from(lump, 0, Transform3D(basis_, Vector3(cos(a) * r, .025, sin(a) * r)))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _slush_mat; mi.visibility_range_end = 60.0
	return mi

func _chips(at: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new(); p.one_shot = true; p.explosiveness = .9; p.amount = amount; p.lifetime = .7
	p.direction = Vector3.UP; p.spread = 55; p.initial_velocity_min = .8; p.initial_velocity_max = 2.0
	var bit := BoxMesh.new(); bit.size = Vector3(.025, .015, .02); bit.material = _slush_mat; p.mesh = bit
	add_child(p); p.global_position = at + Vector3.UP * .04; p.emitting = true
	p.finished.connect(p.queue_free)

func _exit_tree() -> void: _clear(false)
