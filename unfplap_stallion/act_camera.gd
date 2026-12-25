extends Camera3D
## The act's camera on desktop (seated VR keeps unfplap's stock view). `\` goes round the mount's framings (its
## camera_modes): mount.gd's "head", beside and a little above his head, looking toward hers (the nuzzle of her neck), and
## "under", low beside them looking back and under at the contact; member_act.gd's "behind", "side" and "face". Eased
## toward the mount's targets; the camera that was in use is given back when the act ends. The game's own camera still
## runs meanwhile (mount.gd keeps it on his muzzle: the kisser and the game read it).

const EASE_S := 0.18

var mount: Node
var mode := "head"
var _before: Camera3D
var _pos := Vector3.INF
var _look := Vector3.INF


func begin() -> void:
	process_priority = 100
	_before = get_viewport().get_camera_3d()
	if is_instance_valid(_before):
		fov = minf(_before.fov, float(mount.call("camera_fov")))
		far = _before.far
		environment = _before.environment
		attributes = _before.attributes
	near = 0.03
	mode = str((mount.call("camera_modes") as Array)[0])
	_pos = Vector3.INF
	current = true


func finish() -> void:
	current = false
	if is_instance_valid(_before):
		_before.current = true


func toggle() -> void:
	var modes: Array = mount.call("camera_modes")
	mode = str(modes[(modes.find(mode) + 1) % modes.size()])


func _process(delta: float) -> void:
	if mount == null or not bool(mount.get("active")):
		return
	var timed := bool(mount.get("timing"))
	var t0 := Time.get_ticks_usec() if timed else 0
	_follow(delta)
	if timed:
		mount.set("spent_us", int(mount.get("spent_us")) + Time.get_ticks_usec() - t0)


func _follow(delta: float) -> void:
	var targets: Array = mount.call("camera_targets", mode)
	var where: Vector3 = targets[0]
	var look: Vector3 = targets[1]
	if not where.is_finite() or not look.is_finite():
		return
	if not _pos.is_finite():
		_pos = where
		_look = look
	else:
		var k := 1.0 - exp(-delta / EASE_S)
		_pos = _pos.lerp(where, k)
		_look = _look.lerp(look, k)
	if _pos.distance_squared_to(_look) > 1e-6:
		look_at_from_position(_pos, _look, Vector3.UP)
