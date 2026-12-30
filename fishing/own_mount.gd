extends Node3D
## Fishing: what the player's own rod hangs from, in place of the pier (own_rod.gd). Answers the
## few questions the game's rod hands and this mod ask of a dock.
var rods: Array[Node3D] = []
var inventory: Node
func rod_near(_point: Vector3) -> Node3D: return null   # it is taken out of the briefcase, never off a rack
func _camera() -> Camera3D: return inventory.get("camera") if is_instance_valid(inventory) else null
func water_direction() -> Vector3:
	var cam := _camera()
	if not is_instance_valid(cam): return Vector3.FORWARD
	var flat := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z)
	return flat.normalized() if flat.length() > .05 else Vector3.FORWARD
## Where a kept fish flies: the briefcase at your side.
func landing_point() -> Vector3:
	var cam := _camera()
	return cam.global_position + Vector3.DOWN * .75 + water_direction() * .25 if is_instance_valid(cam) else global_position
