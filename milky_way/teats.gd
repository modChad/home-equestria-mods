extends Node
## Milky Way's teats (v2, 2026-12-09): models/teats.scn on her body, with their own small skeleton.
##
## The model (source/teats_v2.blend, baked by tools/_mw_lab/bake_teats.gd): two separate pear-shaped
## teats tucked against the front of her hind legs, a flat areola and a small nub at the low point,
## 1,240 triangles. Shaped pressed against her thighs, never through them, in her rest pose.
## The rig: a copy of pony_hips and, per teat, a chain of three bones (MW_TeatL1..3, MW_TeatR1..3)
## hanging from it. Nothing is weighted to her legs, so no pose of hers can stretch them, and her
## body skeleton is never touched (the game's gaits are keyed to its 191 bones).
##
## Where they hang from: not her hips bone alone. The skin of her belly there also follows her
## thighs and spine, and with her legs far from rest (lying stretched out) it moves several
## centimetres away from where her hips alone would put it; hung from the hips, the teats came off
## her. So three small patches of her belly skin around the teats' necks are skinned here each
## update, and the frame they make (ANCHOR) carries the teats' root bone: the necks stay sunk in
## her skin whatever her legs do. Everything below says "anchor" for that frame.
##
## Motion: each chain is three points on fixed-length links, simulated in world space.
## - Each point is pulled to where it sits at rest under her hips (STIFFNESS), with gravity on top
##   (HANG_FOLLOW): standing they hang and sway, on her side or back they flop over.
## - They are kept out of her legs, her trunk and the floor, and off each other, as soft balls:
##   a thigh swinging forward nudges them aside; sitting or lying they come to rest on her.
##   Contacts never push harder than the model's own rest pose needs (the teats are built touching
##   her thighs), so standing still nothing fights.
## - A small stretch along the hang follows her vertical bob (BOUNCE).
## The bones are then turned to follow the points (no stretching of the mesh but that bounce).
## Paused when nopony can see her (far or off-screen); they still ride her hips.
##
## Size (set_size, 0.5-1.5; 1 is the model as built): each chain grows SIZE along its length and only
## 1 + WIDTH_SHARE x (SIZE - 1) across it above 1 (SIZE below), and above 1 its lower part turns forward
## about its root so the tip comes FORWARD_EASE x (SIZE - 1) forward: bigger ones hang lower and fuller
## but keep off her thighs. The chain's rest points, links, contact balls and reach follow the size,
## and the rest gaps are measured again from the sized shape, so contacts never fight it.

const SCENE := "res://mods/milky_way/models/teats.scn"
const OUTLINE_EXCLUSION := preload("res://world/post_outline_exclusion.gd")
const NIPPLE_COLOR := Color("c29a4c")
const SIDES := ["L", "R"]
const LINKS := 3
const GRAVITY := 9.8
## main.gd sets these from the settings (swing, stiffness, damping, bounce; the values here are its 1.0).
var HANG_FOLLOW := 0.8
var STIFFNESS := 78.0
var DAMPING := 4.0
var BOUNCE := 0.35
var KICK_SWING := 2.6
var KICK_BOUNCE := 1.4
## Per point down the chain (1/s² at STIFFNESS 78): the base is firm, the tip loose.
const PULL := [300.0, 170.0, 115.0]
## How far each point may sit from its rest place (m at her rest scale).
const REACH := [0.035, 0.09, 0.15]
## Most each link may turn (degrees): the first from how it hangs at rest, the others from the link
## above. Keeps the teat one smooth curve (sharp bends folded the surface into creases).
const BEND := [48.0, 36.0, 36.0]
## Ball radius per point for contacts (m, rest scale): legs and trunk, and the floor.
const BALL := [0.045, 0.058, 0.048]
const FLOOR_BALL := [0.04, 0.055, 0.03]
const SUBSTEPS := 2
const ITERATIONS := 4
const BOUNCE_STIFFNESS := 140.0
const BOUNCE_DAMPING := 5.0
## Her body, as capsules between bones: [bone a, bone b, radius (m, rest scale)], both sides for %s.
const SHAPES := [["pony_femur_%s", "pony_tibia_%s", 0.072], ["pony_tibia_%s", "pony_legLower_%s", 0.064],
	["pony_legLower_%s", "pony_hoof_%s", 0.06], ["pony_upperArm_%s", "pony_lowerArm_%s", 0.055],
	["pony_lowerArm_%s", "pony_wrist_%s", 0.05]]
const TRUNK := [["pony_hips", "pony_spine2", 0.18], ["pony_spine2", "pony_spine3", 0.18]]
## The belly-skin patches (her skeleton's rest space): left and right of the necks, and ahead on her midline.
const ANCHOR := [Vector3(-0.07, 0.385, 0.19), Vector3(0.07, 0.385, 0.19), Vector3(0.0, 0.378, 0.10)]
const ANCHOR_POINTS := 5        # body points per patch
const REST_SLACK := 0.004       # contacts stop this short of the rest pose's own gap
const ACTIVE_DISTANCE := 14.0   # metres at canon size
const JUMP := 2.0               # m in one step: a teleport, start again
const SIZE_MIN := 0.5
const SIZE_MAX := 1.5
const WIDTH_SHARE := 0.4        # above size 1: how much of the growth goes across (the rest along)
const FORWARD_EASE := 0.05      # above size 1: the tip's turn forward, m per unit of size over 1

var pony: Node3D
var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var variant := "a"
var jiggle_enabled := true
var milk := [0.0, 0.0]          # milking squeeze per teat, 0..1 (milk_hands.gd)
var size_scale := 1.0           # set_size()
## How taut they are, 0 (soft, just emptied) to 1 (full to bursting): the owner sets it (Milky Way:
## from how full she is). Tauter = a stronger pull home, more drag, less travel and less bounce.
var firm := 0.0
var _firm := 0.0                # firm, eased (a few seconds), so milking doesn't snap them
var _tight := 0.0               # 0..1 from her speed: nothing at a walk, all of it at a gallop
const TIGHT_FROM := 1.5         # m/s at canon size where the tightening starts...
const TIGHT_FULL := 6.0         # ...and where it is complete

var _ts: Skeleton3D             # the teats' own skeleton, a child of hers
var _hips := -1                 # pony_hips in her skeleton
var _ts_hips := -1
var _bones: Array = []          # per teat: [bone1, bone2, bone3] in _ts
var _rest_local: Array = []     # per teat: the three bones' rests (Transform3D)
var _q: Array = []              # per teat: 4 joint points in her hips' rest frame (0 = where the chain hangs from)
var _len: Array = []            # per teat: the 3 link lengths (rest scale)
var _q_built: Array = []        # _q and _len as the model was built (size 1)
var _len_built: Array = []
var _sl := 1.0                  # the size along each chain and across it
var _sw := 1.0
var _p: Array = []              # per teat: 3 points, world space
var _v: Array = []
var _stretch: Array[float] = [0.0, 0.0]
var _stretch_v: Array[float] = [0.0, 0.0]
var _nipple_local: Array[Vector3] = []   # nipple tip per teat, in its last bone's frame
var _caps: Array = []           # [bone a, bone b, radius] in her skeleton
var _rest_gap: Array = []       # per teat, per point, per capsule: its distance at rest
var _pair_gap: Array[float] = []   # per point: left to right distance at rest
var _hips_pose := Transform3D.IDENTITY   # the anchor: her hips' rest carried by her belly skin, as drawn (her skeleton's space)
var _skin: Array = []           # per patch: Array of [rest point, PackedInt32Array her bones, PackedFloat32Array weights, Array binds]
var _anchor_rest_inv := Transform3D.IDENTITY
var _hips_rest := Transform3D.IDENTITY
var _cap_pose: Array = []       # per capsule: [a, b] in her skeleton's space, as drawn
var _last_hips := Vector3.INF
var _last_vel := Vector3.ZERO
var _primed := 0
var _active := true
var _view_tick := 0
var _flank: Node
var _flank_age := 0.0
var _flank_index := -1
var _flank_max := 0.0


func attach(pony_node: Node3D, which := "a") -> String:
	pony = pony_node
	variant = which
	var sk: Variant = pony.get("skeleton")
	if not sk is Skeleton3D: return "no skeleton"
	skeleton = sk
	var model: Variant = pony.get("_model")
	var body := (model as Node).find_child("MareBody", true, false) as MeshInstance3D if model is Node else null
	if body == null: return "no MareBody"
	_hips = skeleton.find_bone("pony_hips")
	if _hips < 0: return "no pony_hips"
	var packed := load(SCENE) as PackedScene
	if packed == null: return "cannot load " + SCENE
	var scene := packed.instantiate()
	var found := scene.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		scene.free(); return "no skeleton in " + SCENE
	_ts = found[0] as Skeleton3D
	mesh_instance = _ts.find_child("MilkyWayTeats", true, false) as MeshInstance3D
	if mesh_instance == null:
		scene.free(); return "no mesh in " + SCENE
	_ts.get_parent().remove_child(_ts)
	_ts.owner = null
	for n in _ts.find_children("*", "", true, false): n.owner = null
	scene.free()
	_ts.name = "MilkyWayTeatsSkeleton"
	_ts.transform = Transform3D.IDENTITY
	skeleton.add_child(_ts)
	_ts_hips = _ts.find_bone("pony_hips")
	if _ts_hips < 0: return "teats rig has no pony_hips"
	# Chains.
	_bones.clear(); _rest_local.clear(); _q.clear(); _len.clear(); _p.clear(); _v.clear()
	var hips_rest := _ts.get_bone_global_rest(_ts_hips)
	for side: String in SIDES:
		var chain: Array = []; var rests: Array = []; var points: Array = []; var lengths: Array = []
		for j in LINKS:
			var b := _ts.find_bone("MW_Teat%s%d" % [side, j + 1])
			if b < 0: return "teats rig has no MW_Teat%s%d" % [side, j + 1]
			chain.append(b); rests.append(_ts.get_bone_rest(b))
			points.append(hips_rest.affine_inverse() * _ts.get_bone_global_rest(b).origin)
		# The tip: the last bone's own direction, as long as the link above it.
		var last := _ts.get_bone_global_rest(chain[LINKS - 1])
		var above := _ts.get_bone_global_rest(chain[LINKS - 2])
		points.append(hips_rest.affine_inverse() * (last.origin + last.basis.y.normalized() * last.origin.distance_to(above.origin)))
		for j in LINKS: lengths.append((points[j + 1] as Vector3).distance_to(points[j]))
		_bones.append(chain); _rest_local.append(rests); _q.append(points); _len.append(lengths)
		_p.append([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]); _v.append([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_q_built = _q.duplicate(true); _len_built = _len.duplicate(true)
	# Her body's capsules, and how near the teats sit to each in her rest pose.
	_caps.clear()
	for side: String in SIDES:
		for row: Array in SHAPES:
			var a := skeleton.find_bone(str(row[0]) % side); var b := skeleton.find_bone(str(row[1]) % side)
			if a >= 0 and b >= 0: _caps.append([a, b, float(row[2])])
	for row: Array in TRUNK:
		var a := skeleton.find_bone(str(row[0])); var b := skeleton.find_bone(str(row[1]))
		if a >= 0 and b >= 0: _caps.append([a, b, float(row[2])])
	_size_rest()
	# Look: her coat's own cel material, and the nipple colour.
	var coat_src := body.get_active_material(0)
	for s in mesh_instance.mesh.get_surface_count():
		var named := mesh_instance.mesh.surface_get_material(s)
		var kind := "nipple" if named != null and named.resource_name.contains("nipple") else "coat"
		mesh_instance.set_surface_override_material(s, _material(coat_src, kind))
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.extra_cull_margin = 0.3
	OUTLINE_EXCLUSION.apply_to(mesh_instance)
	_find_nipples()
	_cap_pose.resize(_caps.size())
	var why := _pick_skin(body)
	if why != "": return why
	skeleton.skeleton_updated.connect(_sync)
	_read_body()
	_reset()
	_write()
	set_physics_process(true)
	print("[milky_way] teats v2: %d bones, %d body shapes" % [_ts.get_bone_count(), _caps.size()])
	return ""


## Sizes them (0.5-1.5) and settles them at their new rest.
func set_size(size: float) -> void:
	var s := clampf(size, SIZE_MIN, SIZE_MAX)
	if is_equal_approx(s, size_scale) and not _q_built.is_empty(): return
	size_scale = s
	if _q_built.is_empty() or not is_instance_valid(_ts) or not is_instance_valid(skeleton): return
	_size_rest()
	_reset()
	_write()


## The chains' rest at size_scale (the built rest scaled along and across, the lower part turned
## forward), then how near each point sits to her legs and trunk, and to the other teat, at that rest.
func _size_rest() -> void:
	_sl = size_scale
	_sw = 1.0 + WIDTH_SHARE * (size_scale - 1.0) if size_scale > 1.0 else size_scale
	var rig_hips := _ts.get_bone_global_rest(_ts_hips)
	_q = []; _len = []
	for i in SIDES.size():
		var built: Array = _q_built[i]
		var root: Vector3 = rig_hips * (built[0] as Vector3)
		var tip: Vector3 = rig_hips * (built[LINKS] as Vector3) - root
		# Her forward is -Z here: a turn about +X brings a hanging chain's tip forward.
		var turn := Basis(Vector3.RIGHT, atan2(FORWARD_EASE * maxf(size_scale - 1.0, 0.0), maxf(tip.length() * _sl, 1e-6)))
		var points: Array = [built[0]]
		for j in range(1, LINKS + 1):
			var d: Vector3 = rig_hips * (built[j] as Vector3) - root
			points.append(rig_hips.affine_inverse() * (root + turn * (d * _sl)))
		var lengths: Array = []
		for j in LINKS: lengths.append((points[j + 1] as Vector3).distance_to(points[j]))
		_q.append(points); _len.append(lengths)
	_rest_gap.clear(); _pair_gap.clear()
	var body_hips_rest := skeleton.get_bone_global_rest(_hips)
	for i in SIDES.size():
		var per_point: Array = []
		for j in LINKS:
			var at: Vector3 = body_hips_rest * (_q[i][j + 1] as Vector3)
			var gaps := PackedFloat32Array()
			for cap: Array in _caps:
				var a := skeleton.get_bone_global_rest(cap[0]).origin; var b := skeleton.get_bone_global_rest(cap[1]).origin
				gaps.append(at.distance_to(Geometry3D.get_closest_point_to_segment(at, a, b)))
			per_point.append(gaps)
		_rest_gap.append(per_point)
	for j in LINKS: _pair_gap.append((_q[0][j + 1] as Vector3).distance_to(_q[1][j + 1]))


## The lowest point of each teat's nipple, kept in its last bone's frame.
func _find_nipples() -> void:
	_nipple_local.clear()
	var best: Array = [null, null]
	var mesh := mesh_instance.mesh
	for s in mesh.get_surface_count():
		var named := mesh.surface_get_material(s)
		if named == null or not named.resource_name.contains("nipple"): continue
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for at in verts:
			var i := 0 if at.x < 0.0 else 1
			var local: Vector3 = _ts.get_bone_global_rest(_bones[i][LINKS - 1]).affine_inverse() * at
			if best[i] == null or local.y > (best[i] as Vector3).y: best[i] = local   # the bones point down their +Y
	for i in SIDES.size():
		_nipple_local.append(best[i] if best[i] != null else Vector3(0, _len[i][LINKS - 1], 0))


## Where teat i's nipple tip is now, in world space.
func nipple_global(i: int) -> Vector3:
	if not is_instance_valid(_ts) or i >= _nipple_local.size(): return Vector3.INF
	return _ts.global_transform * (_ts.get_bone_global_pose(_bones[i][LINKS - 1]) * _nipple_local[i])


## Teat i's hang direction now (along its last link, toward the nipple), in world space.
func hang_global(i: int) -> Vector3:
	if not is_instance_valid(_ts) or i >= _bones.size(): return Vector3.DOWN
	var b := _ts.global_transform * _ts.get_bone_global_pose(_bones[i][LINKS - 1])
	return b.basis.y.normalized()


func set_shown(on: bool) -> void:
	if is_instance_valid(mesh_instance): mesh_instance.visible = on
	set_physics_process(on and jiggle_enabled)


func detach() -> void:
	if is_instance_valid(skeleton) and skeleton.skeleton_updated.is_connected(_sync): skeleton.skeleton_updated.disconnect(_sync)
	if is_instance_valid(_ts): _ts.queue_free()
	set_physics_process(false)


func _size() -> float:
	return maxf(skeleton.global_transform.basis.get_scale().y, 0.001)


## Her hips and body shapes as drawn. Skeleton modifiers (a mod's poses, the game's cuddle poses)
## only show in her skeleton during skeleton_updated, so they are copied then.
func _read_body() -> void:
	_hips_pose = _anchor_frame(false) * _anchor_rest_inv * _hips_rest
	for k in _caps.size():
		_cap_pose[k] = [skeleton.get_bone_global_pose(_caps[k][0]).origin, skeleton.get_bone_global_pose(_caps[k][1]).origin]


func _sync() -> void:
	if not is_instance_valid(_ts) or not is_instance_valid(skeleton): return
	_read_body()
	# Paused (far away or out of view): nothing moves the points, so they ride along at rest.
	# Left where they were, the teats would stretch back to the spot she was paused at.
	if not _active:
		var hips := skeleton.global_transform * _hips_pose
		for i in SIDES.size():
			for j in LINKS: _p[i][j] = hips * (_q[i][j + 1] as Vector3)
	_write()


## The body points nearest each ANCHOR patch, with what they need to be skinned here.
func _pick_skin(body: MeshInstance3D) -> String:
	if body.skin == null: return "MareBody has no skin"
	var arrays := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]; var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / maxi(verts.size(), 1)
	var bind_bone := PackedInt32Array(); var bind_pose: Array = []
	for b in body.skin.get_bind_count():
		var bone := body.skin.get_bind_bone(b)
		if bone < 0: bone = skeleton.find_bone(body.skin.get_bind_name(b))
		bind_bone.append(bone); bind_pose.append(body.skin.get_bind_pose(b))
	# Rest positions in her skeleton's space.
	var rest := PackedVector3Array(); rest.resize(verts.size())
	for i in verts.size():
		var at := Vector3.ZERO
		for k in per:
			var w: float = weights[i * per + k]
			if w > 0.0 and bind_bone[bones[i * per + k]] >= 0: at += (skeleton.get_bone_global_rest(bind_bone[bones[i * per + k]]) * (bind_pose[bones[i * per + k]] as Transform3D) * verts[i]) * w
		rest[i] = at
	_skin.clear()
	for patch: Vector3 in ANCHOR:
		var order: Array = []
		for i in rest.size():
			var d := rest[i].distance_squared_to(patch)
			if d < 0.0064: order.append([d, i])
		order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		if order.size() < 3: return "no belly skin near the teats"
		var points: Array = []
		for row: Array in order.slice(0, ANCHOR_POINTS):
			var i: int = row[1]
			var own_bones := PackedInt32Array(); var own_weights := PackedFloat32Array(); var own_binds: Array = []
			for k in per:
				var w: float = weights[i * per + k]
				if w <= 0.0 or bind_bone[bones[i * per + k]] < 0: continue
				own_bones.append(bind_bone[bones[i * per + k]]); own_weights.append(w); own_binds.append((bind_pose[bones[i * per + k]] as Transform3D) * verts[i])
			points.append([own_bones, own_weights, own_binds])
		_skin.append(points)
	_hips_rest = skeleton.get_bone_global_rest(_hips)
	_anchor_rest_inv = _anchor_frame(true).affine_inverse()
	return ""


## The frame her three belly-skin patches make (her skeleton's space), at rest or as drawn now.
func _anchor_frame(at_rest: bool) -> Transform3D:
	var centre: Array[Vector3] = []
	for points: Array in _skin:
		var sum := Vector3.ZERO
		for row: Array in points:
			var own_bones: PackedInt32Array = row[0]; var own_weights: PackedFloat32Array = row[1]; var own_binds: Array = row[2]
			var at := Vector3.ZERO; var total := 0.0
			for k in own_bones.size():
				var pose := skeleton.get_bone_global_rest(own_bones[k]) if at_rest else skeleton.get_bone_global_pose(own_bones[k])
				at += (pose * (own_binds[k] as Vector3)) * own_weights[k]; total += own_weights[k]
			sum += at / maxf(total, 0.0001)
		centre.append(sum / points.size())
	var x := (centre[1] - centre[0]).normalized()
	var back := ((centre[0] + centre[1]) * 0.5 - centre[2])
	var y := back.cross(x).normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x, y, z), (centre[0] + centre[1] + centre[2]) / 3.0)


## Every point back at its rest place, still.
func _reset() -> void:
	var hips := skeleton.global_transform * _hips_pose
	for i in SIDES.size():
		for j in LINKS:
			_p[i][j] = hips * (_q[i][j + 1] as Vector3)
			_v[i][j] = Vector3.ZERO
		_stretch[i] = 0.0; _stretch_v[i] = 0.0
	_last_hips = hips.origin; _last_vel = Vector3.ZERO; _primed = 0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(skeleton) or _bones.is_empty() or delta <= 0.0: return
	var active := _in_view()
	if active != _active:
		_active = active
		_reset()
	if not active: return
	_watch_flank()
	step(delta)


## Throws both teats forward (and a little aside) and bounces them; the springs settle it.
func kick(strength: float) -> void:
	if strength <= 0.01 or not is_instance_valid(skeleton): return
	var size := _size()
	var forward := -(skeleton.global_transform.basis.z).normalized()
	var aside := skeleton.global_transform.basis.x.normalized()
	for i in SIDES.size():
		var throw := (forward + aside * randf_range(-0.35, 0.35)) * KICK_SWING * 0.16 * strength * size
		for j in LINKS: _v[i][j] += throw * (float(j + 1) / LINKS)
		_stretch_v[i] += KICK_BOUNCE * strength * randf_range(0.8, 1.2)


func step(delta: float) -> void:
	var to_world := skeleton.global_transform
	var size := _size()
	var hips := to_world * _hips_pose
	if _last_hips.is_finite() and hips.origin.distance_to(_last_hips) > JUMP * size: _reset()
	# Her hips' own motion, in her (canon-size) units, for the bounce.
	var vel := (hips.origin - _last_hips) / delta / size if _last_hips.is_finite() else Vector3.ZERO
	var acc := ((vel - _last_vel) / delta).limit_length(25.0)
	_last_hips = hips.origin; _last_vel = vel
	# The faster she goes the less they may travel (a gallop flung them to their limits), and the
	# fuller they are the tauter they hang.
	_tight = move_toward(_tight, clampf((vel.length() - TIGHT_FROM) / (TIGHT_FULL - TIGHT_FROM), 0.0, 1.0), delta * 2.0)
	_firm = move_toward(_firm, clampf(firm, 0.0, 1.0), delta * 0.25)
	var hold := maxf(0.5 * _firm, 0.6 * _tight)
	if _primed < 3:
		_primed += 1
		for i in SIDES.size():
			for j in LINKS: _p[i][j] = hips * (_q[i][j + 1] as Vector3)
		_write()
		return
	var caps: Array = []
	for k in _caps.size(): caps.append([to_world * (_cap_pose[k][0] as Vector3), to_world * (_cap_pose[k][1] as Vector3), float(_caps[k][2]) * size])
	var floor_y := pony.global_position.y
	var gravity := Vector3.DOWN * GRAVITY * size * (HANG_FOLLOW / 0.8)
	var pull_scale := STIFFNESS / 78.0 * (1.0 + 1.2 * _firm + 1.5 * _tight)
	var drag := DAMPING * 1.6 * (1.0 + 0.6 * _firm + 0.8 * _tight)
	var h := delta / SUBSTEPS
	for sub in SUBSTEPS:
		for i in SIDES.size():
			var root: Vector3 = hips * (_q[i][0] as Vector3)
			var before: Array = [_p[i][0], _p[i][1], _p[i][2]]
			for j in LINKS:
				var home: Vector3 = hips * (_q[i][j + 1] as Vector3)
				var a: Vector3 = (home - _p[i][j]) * float(PULL[j]) * pull_scale + gravity
				_v[i][j] = (_v[i][j] + a * h) * maxf(1.0 - drag * h, 0.0)
				_p[i][j] += _v[i][j] * h
			for it in ITERATIONS:
				# Links keep their length, from the hips down.
				var from := root
				for j in LINKS:
					var link: Vector3 = _p[i][j] - from
					var want: float = float(_len[i][j]) * size
					_p[i][j] = from + (link.normalized() * want if link.length() > 1e-6 else Vector3.DOWN * want)
					from = _p[i][j]
				for j in LINKS:
					var at: Vector3 = _p[i][j]
					# Her legs and trunk, never tighter than the rest pose's own gap.
					for k in caps.size():
						var cap: Array = caps[k]
						var keep: float = minf(float(cap[2]) + float(BALL[j]) * _sw * size, (float(_rest_gap[i][j][k]) - REST_SLACK) * size)
						if keep <= 0.0: continue
						var near := Geometry3D.get_closest_point_to_segment(at, cap[0], cap[1])
						var gap := at.distance_to(near)
						if gap < keep and gap > 1e-6: at = near + (at - near) / gap * keep
					# The floor.
					var low: float = floor_y + float(FLOOR_BALL[j]) * _sw * size
					if at.y < low: at.y = low
					# Not too far from home.
					var home: Vector3 = hips * (_q[i][j + 1] as Vector3)
					var most: float = float(REACH[j]) * _sl * size * (1.0 - hold)
					if at.distance_to(home) > most: at = home + (at - home).normalized() * most
					_p[i][j] = at
				# One smooth curve: no link turns too far from the one above (the first, from its rest hang).
				var above := (hips.basis * ((_q[i][1] as Vector3) - (_q[i][0] as Vector3))).normalized()
				from = root
				for j in LINKS:
					var want: float = float(_len[i][j]) * size
					var along := ((_p[i][j] as Vector3) - from).normalized()
					var limit := deg_to_rad(float(BEND[j]))
					if above.angle_to(along) > limit:
						var axis := above.cross(along)
						along = above.rotated(axis.normalized(), limit) if axis.length() > 1e-6 else above
					_p[i][j] = from + along * want
					above = along; from = _p[i][j]
			for j in LINKS: _v[i][j] = ((_p[i][j] as Vector3) - (before[j] as Vector3)) / h
		# The two teats keep off each other.
		for j in LINKS:
			var between: Vector3 = _p[1][j] - _p[0][j]
			var keep: float = _pair_gap[j] * 0.92 * size
			var gap := between.length()
			if gap < keep and gap > 1e-6:
				var push := between / gap * (keep - gap) * 0.5
				_p[0][j] -= push; _p[1][j] += push
	# Bounce: inertia along the hang stretches (her hips rising) or shortens (falling) it.
	for i in SIDES.size():
		var along := (((_p[i][LINKS - 1] as Vector3) - hips * (_q[i][0] as Vector3)).normalized()).dot(Vector3.DOWN * GRAVITY - acc) / GRAVITY - 1.0
		var target := clampf(along * BOUNCE * (1.0 - 0.5 * _firm), -0.12, 0.12)
		var sa := (target - _stretch[i]) * BOUNCE_STIFFNESS - _stretch_v[i] * BOUNCE_DAMPING
		_stretch_v[i] += sa * delta
		_stretch[i] = clampf(_stretch[i] + _stretch_v[i] * delta, -0.15, 0.15)
	_write()


## Poses the teats' skeleton: her hips copied, each chain's bones turned to follow its points, sized
## (along and across) and stretched; each bone posed exactly where it's drawn, its parent's shape undone.
func _write() -> void:
	if not is_instance_valid(_ts): return
	_ts.set_bone_pose(_ts_hips, _hips_pose)
	var to_skeleton := skeleton.global_transform.affine_inverse()
	var sized := Vector3(_sw, _sl, _sw)
	for i in SIDES.size():
		var parent := _hips_pose
		var turn_parent := _hips_pose.basis.orthonormalized()
		var from: Vector3 = _hips_pose * (_q[i][0] as Vector3)
		var st := _stretch[i]
		var m: float = milk[i]
		for j in LINKS:
			var straight: Basis = turn_parent * (_rest_local[i][j] as Transform3D).basis.orthonormalized()
			var to: Vector3 = to_skeleton * (_p[i][j] as Vector3)
			var want := (to - from).normalized() if to.distance_to(from) > 1e-6 else straight.y.normalized()
			var turned := Basis(Quaternion(straight.y.normalized(), want)) * straight
			# The size on every bone; stretch and the milking squeeze on the two lower bones only (the base stays put).
			var s := sized
			if j > 0:
				s *= Vector3(1.0 - st * 0.5, 1.0 + st, 1.0 - st * 0.5)
				if m > 0.0: s *= Vector3(1.0 - 0.07 * m, 1.0 + 0.04 * m, 1.0 - 0.07 * m)
			var pose := Transform3D(turned * Basis.from_scale(s), from)
			_ts.set_bone_pose(_bones[i][j], parent.affine_inverse() * pose)
			parent = pose
			turn_parent = turned
			from = to


func _in_view() -> bool:
	_view_tick += 1
	if _view_tick % 10 != 0: return _active
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null: return true
	var at := skeleton.global_transform * _hips_pose.origin
	var size: Variant = pony.get("body_scale")
	var reach := ACTIVE_DISTANCE * (float(size) if size != null else 1.0)
	if at.distance_to(camera.global_position) > reach: return false
	if camera.is_position_in_frustum(at): return true
	for o in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if camera.is_position_in_frustum(at + o * 0.8): return true
	return at.distance_to(camera.global_position) < 1.5


## A new flank wobble (a slap, or a thrust from a mod that starts the same wobble) kicks the teats.
func _watch_flank() -> void:
	if not is_instance_valid(_flank):
		_flank = pony.get_node_or_null("FlankTouch")
		if _flank == null: return
		var script: Script = _flank.get_script()
		_flank_max = float(script.get_script_constant_map().get("JIGGLE_MAX", 0.0)) if script != null else 0.0
	var index: Variant = _flank.get("_jiggle_index")
	var age: Variant = _flank.get("_jiggle_age")
	if index == null or age == null: return
	var started := int(index) >= 0 and (_flank_index < 0 or float(age) < _flank_age)
	_flank_index = int(index); _flank_age = float(age)
	if not started: return
	var amount := float(_flank.get("_jiggle_amount"))
	var ratio := clampf(amount / _flank_max, 0.0, 1.5) if _flank_max > 0.0 else 1.0
	kick(0.45 + 0.75 * sqrt(ratio))


func _material(src: Material, kind: String) -> Material:
	var identity: Variant = pony.get("identity")
	var coat: Color = identity.get("coat_fill") if identity != null and identity.get("coat_fill") != null else Color("fde993")
	var col := coat if kind == "coat" else NIPPLE_COLOR
	if src is ShaderMaterial:
		var m := (src as ShaderMaterial).duplicate(true) as ShaderMaterial
		m.set_shader_parameter("color", col)
		if kind != "coat" and m.get_shader_parameter("shadow_color") != null:
			m.set_shader_parameter("shadow_color", col.darkened(0.18))
		m.set_meta("mw_kind", kind)
		return m
	var std := StandardMaterial3D.new()
	std.albedo_color = col
	std.set_meta("mw_kind", kind)
	return std
