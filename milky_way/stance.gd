extends SkeletonModifier3D
## Milky Way's milking stance: legs set wide, front legs a little forward and hind legs a little
## back, body lowered so her hooves stay on the floor, hooves kept flat. Eased in while she has
## agreed to milking and Anon is close; eased out after. Runs after the game's own modifiers, so
## her teats (synced on skeleton_updated) follow it.

const SPREAD := 17.0         # degrees each leg swings out from under her
const SPLAY := 8.0           # front legs forward, hind legs back (degrees)
const EASE := 1.6            # influence per second
const LEGS := [              # leg root, hoof-end bones to keep flat, side (-1 = left)
	["pony_femur_L", ["pony_hoof_L"], -1, "hind"],
	["pony_femur_R", ["pony_hoof_R"], 1, "hind"],
	["pony_upperArm_L", ["pony_hand_L"], -1, "front"],
	["pony_upperArm_R", ["pony_hand_R"], 1, "front"],
]

var target := 0.0            # 0 or 1, set by the controller (main.gd)
var _rows: Array = []        # [root bone, [flat bones], side, front?]
var _hips := -1
var _ends: Array = []        # lowest bone of each leg, for the lift measurement


func _ready() -> void:
	influence = 0.0
	active = true


func setup(sk: Skeleton3D) -> bool:
	_rows.clear(); _ends.clear()
	_hips = sk.find_bone("pony_hips")
	for leg: Array in LEGS:
		var root := sk.find_bone(leg[0])
		var flats: Array[int] = []
		for n: String in leg[1]:
			var b := sk.find_bone(n)
			if b >= 0: flats.append(b)
		if root < 0 or flats.is_empty(): return false
		_rows.append([root, flats, int(leg[2]), leg[3] == "front"])
		_ends.append(flats[-1])
	return _hips >= 0


func _process(delta: float) -> void:
	influence = move_toward(influence, target, delta * EASE)
	active = influence > 0.001


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _rows.is_empty(): return
	# Her skeleton space: +Y up, she faces -Z, her left is -X.
	var fwd := Vector3.FORWARD
	var before := 0.0
	for e: int in _ends: before += sk.get_bone_global_pose(e).origin.y
	for row: Array in _rows:
		var root: int = row[0]
		var side: float = float(row[2])
		var g := sk.get_bone_global_pose(root)
		# Out to her side: about the forward axis, hoof away from the midline. Then fore/aft.
		var out := Basis(fwd, deg_to_rad(SPREAD) * -side)
		var aft := Basis(Vector3.RIGHT, deg_to_rad(SPLAY) * (1.0 if row[3] else -1.0))
		var turn := aft * out
		sk.set_bone_global_pose(root, Transform3D(turn * g.basis, g.origin))
		# Hooves back to how they were angled.
		for b: int in row[1]:
			var h := sk.get_bone_global_pose(b)
			sk.set_bone_global_pose(b, Transform3D(turn.inverse() * h.basis, h.origin))
	# Lower her by how far the hooves lifted, so they stay on the floor.
	var after := 0.0
	for e: int in _ends: after += sk.get_bone_global_pose(e).origin.y
	var lift := (after - before) / maxf(_ends.size(), 1)
	if lift > 0.0:
		var hips := sk.get_bone_global_pose(_hips)
		sk.set_bone_global_pose(_hips, Transform3D(hips.basis, hips.origin - Vector3.UP * lift))
