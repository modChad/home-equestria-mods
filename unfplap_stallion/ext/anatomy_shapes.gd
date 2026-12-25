extends "res://mods/unfplap/anatomy/shapes.gd"
## Stallion Parts for unfplap: unfplap's anatomy shapes, with her lips making way for his member without folding, and
## clinging to it.
## - The fold: unfplap widens her opening in its shader (anatomy.gdshader, hole_target) by scaling the band of lip between
##   her lip radius and three times it, the scale fading across the band. Asked for more than about 1.77 times her lip
##   radius, the inner part of that band is carried past the outer part and her lips fold over themselves (they look
##   turned inside out); unfplap's own cap (act.gd WINKING_STRETCH_MAX) allows about 3.9 times, which a thick member
##   reaches.
## - While she is the partner of an act with his member (Stallion Parts' provider: act_on, act_partner), her material is
##   put on a copy of unfplap's shader (made from its own text; one stretch, one block and four uniforms more): her
##   lips make way for his full girth by moving the band out instead of scaling it (make_way: inside the rim scaled to
##   the target, the band past it shifted out by the rim's move, fading to nothing far enough out that no point can pass
##   the next; under his shaft her slit is not widened, so it stays closed and only moves down; centred on his shaft
##   where it crosses her opening, and sized to his exact girth there rather than unfplap's eased one, so the rim sits
##   round him evenly and keeps up with his shape), and they cling to him (see _cling_step). Outside such an act the copy draws exactly as unfplap's shader.
## - If unfplap's shader text is not as this patch knows it, no copy is made and the grip is held to FOLD_SAFE times her
##   lip radius instead, the shader's own rule that her lips may not go inside the shaft laying them onto it past that.
## - Her body's coat round her opening (coat.gd) spreads by the same scale-with-falloff, which folds past about 2.45 times;
##   while his act with her runs, hole_target() tells it no more than COAT_SAFE times her lip radius.
## (Extended here and not in controller.gd: that script hands itself to functions typed with its own path, which an
## extension of it cannot satisfy.)

## The widest opening asked for his member when no copy can be made, in her lip radii (the fold starts at 1.77); the most
## the coat round her opening is told while his act with her runs.
const FOLD_SAFE := 1.7
const COAT_SAFE := 2.3
const PROVIDER_GROUP := "stallion_parts_provider"
## For tests and debugging: the last grip asked for and the one given (world m), and whether the copy is on her.
var grip_asked := 0.0
var grip_given := 0.0
var copy_on := false

## "Her lips round a thick member" (Stallion Parts 0.3.23 or later, its provider's grip_ring): the copy also draws her lip
## vertices just outside his shaft toward its surface, most at it and none past CLING_BAND of his radius, and slides
## them, and those laid on him, with his stroke: out along him as he draws back (the provider's pull, DRAG_OUT of his
## radius at a full pull) and in as he pushes (squish, DRAG_IN), the slide following the stroke a little behind
## (DRAG_LAG s). Its strength follows how far her opening is stretched (her opening against her lip radius, from
## CLING_FROM to full at CLING_FULL), eased over CLING_EASE s.
const CLING_FROM := 1.4
const CLING_FULL := 2.2
const CLING_BAND := 0.6
const CLING_AMOUNT := 0.7
const CLING_EASE := 0.25
const DRAG_OUT := 0.3
const DRAG_IN := 0.07
const DRAG_LAG := 0.1
const COPY_UNIFORMS := """uniform float shaft_radii[8];
// Stallion Parts for unfplap (ext/anatomy_shapes.gd): her lips make way without folding, and cling to his shaft.
uniform float make_way = 0.0;
uniform float cling_band = 0.0;
uniform float cling_amount = 0.0;
uniform float cling_drag = 0.0;"""
const STRETCH_FROM_TEXT := """	if (hole_target > lip_radius) {"""
const STRETCH_TO_TEXT := """	if (hole_target > lip_radius && make_way > 0.5) {
		// Centred on his shaft where it crosses her opening's plane, so the rim sits round him evenly.
		vec3 middle = vulva_centre;
		if (shaft_length > 0.0001) {
			vec3 at = (MODEL_MATRIX * vec4(vulva_centre, 1.0)).xyz;
			vec3 on_axis = shaft_pivot + shaft_axis * dot(at - shaft_pivot, shaft_axis);
			middle = (inverse(MODEL_MATRIX) * vec4(on_axis, 1.0)).xyz;
			middle.z = vulva_centre.z;
		}
		vec3 spread = VERTEX - middle;
		float radius = length(spread.xy);
		float move = hole_target - lip_radius;
		float reach = max(lip_outer, lip_radius + 1.6 * move);
		if (radius > 0.0001 && radius < reach) {
			float grown = radius < lip_radius ? radius * hole_target / lip_radius
				: radius + move * (1.0 - smoothstep(lip_radius, reach, radius));
			float scale = grown / radius - 1.0;
			// Under his shaft her slit stays closed: its sideways widening fades out below his underside, and the
			// tissue there (her clitoris with it) moves down as one piece to make room instead of opening.
			float below = smoothstep(0.6 * hole_target, 1.1 * hole_target, -spread.y);
			spread.x *= 1.0 + scale * (1.0 - below);
			spread.y *= 1.0 + scale * mix(lip_vertical, 1.0, below);
			VERTEX = middle + spread;
		}
	} else if (hole_target > lip_radius) {"""
const CLING_FROM_TEXT := """		if (dist < radius) {
			vec3 dir = dist > 0.00001 ? offset / dist : vec3(0.0, 1.0, 0.0);
			world = centre + dir * (radius + 0.0005);
			VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
		}"""
const CLING_TO_TEXT := """		if (dist < radius) {
			vec3 dir = dist > 0.00001 ? offset / dist : vec3(0.0, 1.0, 0.0);
			world = centre + dir * (radius + 0.0005) - shaft_axis * cling_drag;
			VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
		} else if (cling_band > 0.0 && dist < radius + cling_band) {
			float w = 1.0 - smoothstep(0.0, cling_band, dist - radius);
			world = centre + (offset / dist) * mix(dist, radius + 0.0005, w * cling_amount) - shaft_axis * cling_drag * w;
			VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
		}"""
## The copy, made once per game from the shader it was made from (unfplap's, as loaded).
static var _copy_shader: Shader
static var _copy_source: Shader
var _cling_k := 0.0
var _drag_now := 0.0
## For tests and debugging: the cling as last set (band and drag in world m, strength 0 to 1).
var cling_band := 0.0
var cling_drag := 0.0
var cling_strength := 0.0

## After his member lets go in unfplap's afterglow (Stallion Parts' provider member_loose, 0.3.26 or later). unfplap's
## afterglow updates nothing of her (act.gd _afterglow_tick: its own member rests at her entrance then), so her lips
## stayed stretched and wrapped round the place the member had left. Its place is cleared from her (clear_shaft), and over
## CLOSE_S her opening eases from where the act left it to closed (grip and fill none, closed CLOSED), as unfplap closes
## her when its act ends (act.gd end: animate to closed over 1.5 s). If the act takes him back in, unfplap drives her again.
const CLOSE_S := 1.5
const CLOSED := 1.0
var _closing := false
var _close_t := 0.0
var _close_from := {}
var _last_missionary := false
var _tick_tree: SceneTree = null


func set_grip(shaft_radius: float, missionary: bool) -> void:
	grip_asked = shaft_radius
	var provider := _provider_with_her()
	if provider != null:
		_watch_close()
		if not _closing:
			_last_missionary = missionary
	var material: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial if is_instance_valid(mesh) else null
	copy_on = provider != null and material != null and _copy_onto(material)
	if shaft_radius > 0.0 and provider != null and not copy_on:
		shaft_radius = minf(shaft_radius, _fold_free_radius(missionary))
	elif shaft_radius > 0.0 and copy_on and not _closing:
		# His exact girth where he crosses her opening, not unfplap's eased one: her rim follows his shape (head, neck)
		# without lagging behind it.
		var exact := _girth_at_opening(provider)
		if exact > 0.0:
			shaft_radius = exact
	grip_given = shaft_radius
	if material != null and material.shader == _copy_shader and _copy_shader != null:
		material.set_shader_parameter("make_way", 1.0 if copy_on else 0.0)
	super(shaft_radius, missionary)
	_cling_step(provider, material)


## His girth (world m) where his shaft crosses her opening; 0 when he does not.
func _girth_at_opening(provider: Node) -> float:
	var root: Vector3 = provider.call("root_world")
	var tip: Vector3 = provider.call("tip_world")
	if not root.is_finite() or not tip.is_finite() or root.distance_to(tip) < 0.01:
		return 0.0
	var length := root.distance_to(tip)
	var axis := (tip - root) / length
	var along := (hole_point(0.0) - root).dot(axis)
	if along <= 0.0 or along >= length:
		return 0.0
	return maxf(float(provider.call("girth_at", root + axis * along)), 0.0)


## The coat round her opening is told no more than COAT_SAFE times her lip radius while his act with her runs.
func hole_target() -> float:
	var target := super()
	if _provider_with_her() != null:
		return minf(target, COAT_SAFE * _lip_radius)
	return target


## The close (see CLOSE_S) runs each frame while she is the partner of his act: connected at the act's first grip,
## disconnected once the act is over.
func _watch_close() -> void:
	if _tick_tree != null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	_tick_tree = host.get_tree()
	_tick_tree.process_frame.connect(_close_tick)


func _close_tick() -> void:
	var provider := _provider_with_her()
	if provider == null:
		_stop_close()
		return
	var loose := float(provider.call("member_loose")) if provider.has_method("member_loose") else 0.0
	if loose <= 0.0:
		_closing = false
		return
	if not _closing:
		_closing = true
		_close_t = 0.0
		_close_from = {"wide": _wide, "fill": _fill, "closed": _closed}
		clear_shaft()
	if _close_t >= CLOSE_S:
		return
	_close_t = minf(_close_t + host.get_process_delta_time(), CLOSE_S)
	var k := smoothstep(0.0, 1.0, _close_t / CLOSE_S)
	set_grip(float(_close_from.wide) * (1.0 - k), _last_missionary)
	set_fill(float(_close_from.fill) * (1.0 - k))
	drive(lerpf(float(_close_from.closed), CLOSED, k))


func _stop_close() -> void:
	_closing = false
	_close_from = {}
	if _tick_tree != null and _tick_tree.process_frame.is_connected(_close_tick):
		_tick_tree.process_frame.disconnect(_close_tick)
	_tick_tree = null


## Stallion Parts' provider while she is the partner of an act with his member; null otherwise.
func _provider_with_her() -> Node:
	if not is_instance_valid(host) or not host.is_inside_tree() or not is_instance_valid(pony):
		return null
	var provider := host.get_tree().get_first_node_in_group(PROVIDER_GROUP)
	if provider == null or not bool(provider.get("act_on")) or provider.get("act_partner") != pony:
		return null
	return provider


## The cling this frame: its strength eased toward how far she is stretched, its band and drag from his girth (the grip,
## now his full girth) and his stroke. Off with the setting off, outside his act, or without the copy.
func _cling_step(provider: Node, material: ShaderMaterial) -> void:
	var on := copy_on and not _closing and grip_given > 0.0 and provider.has_method("grip_ring") and bool(provider.call("grip_ring"))
	var want := smoothstep(CLING_FROM, CLING_FULL, _hole_target / maxf(_lip_radius, 0.0001)) if on else 0.0
	var step := host.get_process_delta_time() / CLING_EASE if is_instance_valid(host) and host.is_inside_tree() else 1.0
	_cling_k = move_toward(_cling_k, want, step)
	var keys: Vector3 = provider.call("contact_keys") if on and provider.has_method("contact_keys") else Vector3.ZERO
	var r := grip_given if on else 0.0
	var dt := host.get_process_delta_time() if is_instance_valid(host) and host.is_inside_tree() else 1.0
	_drag_now = lerpf(_drag_now, r * (DRAG_OUT * keys.z - DRAG_IN * keys.y) * _cling_k, 1.0 - exp(-dt / DRAG_LAG))
	cling_strength = _cling_k
	cling_band = CLING_BAND * r
	cling_drag = _drag_now if on else 0.0
	if material != null and material.shader == _copy_shader and _copy_shader != null:
		material.set_shader_parameter("cling_band", cling_band if _cling_k > 0.0 else 0.0)
		material.set_shader_parameter("cling_amount", CLING_AMOUNT * _cling_k)
		material.set_shader_parameter("cling_drag", cling_drag)


## Her material on the copy of unfplap's shader (made once from the shader her material has; her uniforms carried
## over). False when unfplap's text is not as this patch knows it.
func _copy_onto(material: ShaderMaterial) -> bool:
	if material.shader == _copy_shader and _copy_shader != null:
		return true
	var source := material.shader
	if source == null:
		return false
	if _copy_shader == null or _copy_source != source:
		var code := source.code
		for part: String in ["uniform float shaft_radii[8];", STRETCH_FROM_TEXT, CLING_FROM_TEXT]:
			if code.count(part) != 1:
				return false
		var copy := Shader.new()
		copy.code = code.replace("uniform float shaft_radii[8];", COPY_UNIFORMS).replace(STRETCH_FROM_TEXT, STRETCH_TO_TEXT) \
			.replace(CLING_FROM_TEXT, CLING_TO_TEXT)
		_copy_shader = copy
		_copy_source = source
	var kept := {}
	for row: Dictionary in source.get_shader_uniform_list():
		kept[str(row.name)] = material.get_shader_parameter(str(row.name))
	material.shader = _copy_shader
	for key: String in kept:
		if kept[key] != null:
			material.set_shader_parameter(key, kept[key])
	return true


## The widest shaft radius (world m) whose opening stays short of the fold: set_grip adds her hug padding and divides
## by her mesh's scale, so both are undone here.
func _fold_free_radius(missionary: bool) -> float:
	if not is_instance_valid(mesh):
		return INF
	var scale := maxf(mesh.global_transform.basis.get_scale().x, 0.0001)
	var hug := (_vulva_hug_mm_missionary if missionary else _vulva_hug_mm) / 1000.0
	return maxf(FOLD_SAFE * _lip_radius * scale - hug, 0.0)
