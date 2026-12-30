extends "res://world/minigames/hayburger/hayburger_workbench.gd"
## Hayburger Fixes (modChad):
## - The scraps bin's walls and floor move under its own body (same places), so the whole bin can
##   glow as the hint target while food is held over it (hayburger_hands.gd extension: "[LMB] to
##   dispose" on desktop).

func setup(host: Node) -> void:
	super(host)
	if not is_instance_valid(_bin): return
	# The bin's five boxes were added straight to the bench at BIN-relative spots; the bin body
	# sits at the bench origin, so their positions stay the same under it.
	for child: Node in get_children():
		if not child is MeshInstance3D: continue
		var at: Vector3 = (child as MeshInstance3D).position - BIN
		if absf(at.x) <= .26 and absf(at.z) <= .26 and at.y <= .01 and at.y >= -.62:
			child.reparent(_bin, false)

## The bin itself to glow (VR uses this hint too).
func scraps_bin() -> Node3D:
	return _bin

func release_hint(side: String, world_point: Vector3 = Vector3.INF) -> Dictionary:
	var hint := super(side, world_point)
	if hint.get("target") == stations.get("bin") and is_instance_valid(_bin):
		hint.outline = _bin
	return hint
