extends Node
## Lively Manes and Tails: hair chains. The Mane Six's manes have no bones down the hair: each is
## skinned to two points only, her head and her chest (mHead, mChest; 80-90% of every mane on one of
## them), so it moves only as her head and neck move. And a tail's last bone can carry a long stiff
## piece (Fluttershy: ~60% of her tail on mTail6 alone), which can only turn as a block.
##
## Technique inspired by Anon's Queen Chrysalis mod (chrysalis_hair.gd), written afresh here: at
## runtime, the piece of hair locked to one bone is copied out into a mesh of its own, a small
## chain skeleton is laid down the middle of it (the centres of slices along it) on a
## BoneAttachment3D riding that bone, the piece is re-skinned to the chain by how far along it
## lies, and Godot's SpringBoneSimulator3D swings the chain: it trails, bobs with her stride and
## settles back to the shape she was modelled in. The first stretch stays put, so roots never lift.
## Nothing on disk changes: the game's meshes (or Lighter Hair's) are read, not edited.
##
## Up close the game draws all her hair as one merged mesh (hybrid_near_mesh.gd, "Hair" on her hair
## skeleton). While a pony's chains are active her merged hair (or, without it, her rig mane and
## tail) is hidden and her hair is drawn from: the mane's remainder, the mane pieces on chains, the
## tail's remainder and its tip on a chain. Far away (her hair LOD, or the far tier) it all goes
## back to the game's own.
##
## The tail tip's chain also straightens toward a level line while she gallops (set_tip_straight),
## so the piece's own modelled curve evens out; the tail layer's motions bend the tail above it.

const OWN := &"lmt_chain"
const MANE_RIG := preload("res://mods/lively_manes_and_tails/mane_rig.gd")
## Who gets chains (0.2.2: all the Mane Six). Per pony: which parts.
##   bone: the hair-skeleton bone the piece is locked to; chain: joints; axis: how "along" runs
##   ("down" by height, for hanging hair; "out" by distance from the bone, for a tail's end piece).
##   stiffness (return to her modelled shape), drag, gravity (at body size 1). Tuned headless on her
##   real hair (2026-11-29): a 4 cm trot bob swings the mane ~12°, easing into a 1.8 m/s pace ~30°
##   at most, standing still ~1° of sag (Chrysalis's 1.6/0.45/0.3 gave 24° / 74° / 10° here).
##   `mane tune` changes them live for testing.
## 0.2.2: Anon's way first (user, 2026-11-29): Anon's spring values (mane 1.6/0.45/0.3, tail
##   1.2/0.4/0), no collision shapes, and the manes ride her real head skeleton's bones ("ride":
##   "head": the OpenPony head's mHead/mChest, which the game copies onto the hair skeleton) instead
##   of the hair skeleton's copies. The tail tip stays on the hair skeleton (its tail physics lives there).
##   And her whole mane goes on chains, as Chrysalis's does (Anon puts all of hers on her head bone):
##   "bones" takes every vertex her head, neck and chest bones carry, placed as she stands, so each
##   lock (Fluttershy: one each side) is one long chain from her crown to the ends on her chest,
##   bending along its whole length, where the head and chest pieces of 0.2.1 moved as separate
##   blocks with the blended band between them left behind. Springs matched to how Chrysalis's mane
##   moves under the same test (headless, --fixed-fps 60, Anon's own script on her own model: still
##   6°, trot 24°, gallop 49°, sharp turns 50°, sudden stop 49° per joint at most): 2.0 / 0.45 / 0.15
##   gives Fluttershy ~3 / 24 / 52 / 54 / 47°. SwingLimit softens anything past 40° toward 60°, so a
##   lock can never fold over.
const PONIES := {
	# 0.2.3 (2026-12-03, user: "the tail bounce is perfect, I want the same thing for the manes"):
	# every mane on strips rooted along her neck (mane_rig.gd), springs like the tail's. Here
	# "stiffness", "drag" and "gravity" (= air) are scales of mane_rig.gd's own values (1 = as built):
	# Rarity's curls and Rainbow Dash's spikes stiffer, Pinkie's poof bouncier. Applejack's mane tie
	# is skinned with the lock it's tied round ("carry").
	# (Its name in two parts: the game renames ponies in a mod's text, but the model kept the old name.)
	"twilight_sparkle": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"rarity": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.5, "drag": 1.0, "gravity": 0.8}],
	"rainbow_dash": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.8, "drag": 1.0, "gravity": 0.6}],
	"pinkie_pie": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.2, "drag": 0.8, "gravity": 0.6}],
	"applejack": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0, "carry": ["Apple" + "jackTie", "ApplesackTie"]}],
	# Background ponies (2026-12-17, user's list: short manes first, plus Flitter and Cloudchaser).
	# Manes only (their tails stay the game's); Mane Six strip setup, springs as built.
	"archer": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"dr_caballeron": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"nurse_redheart": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"caramel": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"drwhooves": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"mayor_mare": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"comet_tail": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"pokey_pierce": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"big_mcintosh": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"flitter": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	"cloudchaser": [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}],
	# Hanging locks flow (mane_rig.gd _flow; user, 2026-12-29: "still sticking at the shoulder though,
	# should flow", then "Apply same logic to other mares and manes"): every pony, unless "flow": false.
	# Fluttershy's two long locks are one strand each ("strands"); the others' are split round her head.
	"fluttershy": [
		{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "strands": 1, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0},
		{"part": "tail_tip", "mesh": "Tail", "bone": "mTail6", "chain": 4, "axis": "out", "stiffness": 1.2, "drag": 0.4, "gravity": 0.0, "tip": true},
	],
}
## A vertex belongs to a piece when that bone carries at least this much of it; a triangle when all
## three of its vertices do. Blended hair (between two bones) stays on the game's skinning.
const LOCKED := 0.9
## Locks: vertices this close (1 / WELD m) count as one when finding a piece's islands; islands whose
## centres lie within LOCK_GAP (m, mesh space) are one lock with one chain.
const WELD := 2000.0
const LOCK_GAP := 0.07
## A lock shorter than this (m, mesh space: a fringe, a spike, the hair under Applejack's hat or by a
## horn) springs SHORT_STIFF times stiffer: it keeps its shape and moves less near her head.
const SHORT_LOCK := 0.25
const SHORT_STIFF := 2.5
## Joint radius for the springs' collisions (m at size 1).
const JOINT_RADIUS := 0.02
## Collision shapes (m at size 1): her skull (the game's boop skull: centre and radius), her neck
## (a capsule from mNeck to mHead), all kept a little inside her so they never push the hair's rest
## shape. The floor under the tail is a plane.
const SKULL_SHRINK := 0.85
## Anon's Chrysalis has none; off while copying his way (0.2.2). The code is kept for later.
const USE_COLLISIONS := false
## SwingLimit (after each spring): a joint's swing up to SWING_SOFT passes as it is; past it, eased
## toward SWING_MAX and never beyond (Godot's springs have no limit of their own).
const SWING_SOFT := 40.0
const SWING_MAX := 60.0
const NECK_RADIUS := 0.05
## A jump this far in a frame is a teleport (placed, carried off, set down): springs start again.
const TELEPORT := 1.5
const RESIZED := 0.01
## How fast the tail tip straightens and lets go (share per second).
const TIP_RATE := 2.0
const CHECK := 0.25

var mod: Node
var enabled := true
## At most this many ponies' manes move at once (Settings: "Moving manes", default 8): the nearest
## to the camera. One already moving keeps her place unless another is a metre closer (no flicker).
var cap := 8
const CAP_HOLD := 1.0
var _allowed: Dictionary = {}
var _rank_timer := 0.0
var show_debug := false
## pony -> row: {pony, built, parts: [{part, spec, attach, chain, spring, mesh, shape, shapes, tris}],
## remainders: {rig: mi}, rigs: [rig mesh instances], floor_xf, active, last, size, check, tip}
var _rows: Dictionary = {}
var _built_this_frame := false


## Every other pony's mane (user, 2026-12-17: "push it out to all the ponies"): the same strip
## setup as the background ponies above, springs as built. Not the princesses (Flowing Manes').
const DEFAULT_MANE := [{"part": "mane", "mesh": "Mane", "bone": "mHead", "bones": ["mHead", "mNeck", "mChest"], "strips": true, "chain": 5, "stiffness": 1.0, "drag": 1.0, "gravity": 1.0}]
const NOT_OURS := ["celeste", "celestia", "princess_celestia", "luna", "princess_luna"]


static func wants(pony: Node) -> bool:
	var id := _id(pony)
	if id.is_empty() or id in NOT_OURS: return false
	var script: Variant = pony.get_script()
	if script is Script and str((script as Script).resource_path).contains("/princesses/"): return false
	return true


## Fine-tuning by mane design (2026-12-17, user: "finetuning their manes to their design"). Read
## from each pony's hair (survey: lock sizes, places and material names) and how she's drawn.
## Scales of mane_rig.gd's values as in PONIES: stiffness, drag (damping), gravity (air); "limit"
## (how far the hair may bend), "push" (how hard her moves swing it), "short" (strips shorter than
## this, m, are 2.5x stiffer: spikes and fringes keep their shape); "pieces": rules per lock (_lock_rule).
const STYLES := {
	# Spikes (as Rainbow Dash): stiff, less air, short spikes stiffer still.
	"spiky": {"stiffness": 1.8, "gravity": 0.6, "short": 0.3},
	# Swept-back flame cuts (Wonderbolts) and tall crests: firm, a little less air.
	"swept": {"stiffness": 1.5, "gravity": 0.7, "short": 0.25},
	# A crest that stands up (mohawk): hardly bends, small bounce.
	"mohawk": {"flow": false, "stiffness": 2.5, "gravity": 0.5, "limit": 0.6, "push": 0.6},
	# Combed, styled or set hair (stallions' cuts, updos): firm, shorter swing.
	"set": {"flow": false, "stiffness": 1.8, "gravity": 0.7, "limit": 0.8, "push": 0.7},
	# Short neat cuts: a bit firmer than as built.
	"neat": {"stiffness": 1.4, "gravity": 0.8},
	# Curls and ringlets (as Rarity): springy coils that keep their shape.
	"curly": {"stiffness": 1.5, "gravity": 0.8, "short": 0.2, "short_stiff": 2.0},
	# Very long hair: trails in the air, smaller swing at the tips (no whipping into her neck).
	"long": {"stiffness": 1.0, "gravity": 1.2, "limit": 0.8},
	"longish": {"stiffness": 1.0, "gravity": 1.1, "limit": 0.85},
	# One long flat ponytail from the top of her head: wide, but it bends freely.
	"ponytail": {"stiffness": 1.0, "gravity": 1.1, "limit": 0.85, "bulky": false},
	# Piled-up puffs: flowing strands crumple them, so they keep their springs.
	"puff": {"flow": false, "stiffness": 1.0, "gravity": 1.1, "limit": 0.85},
	# Heavy hair (dreadlocks): swings like weighted rope, less air.
	"heavy": {"stiffness": 0.9, "drag": 1.1, "gravity": 0.7},
}
## Accessories modelled into the mane (by material): a bow flaps at about half the hair's strength;
## hats, tiaras, headbands and buns stay put.
const BOW := {"pick": {"material": "bow"}, "stiffness": 2.0, "push": 0.5, "limit": 0.6}
const STYLE_OF := {
	"vinyl_scratch": "spiky", "lightning_dust": "spiky", "shimmy_shake": "spiky", "thunderlane": "spiky",
	"spitfire": "swept", "fleetfoot": "swept", "night_glider": "swept", "surprise": "swept", "soarin": "swept",
	"flash_sentry": "swept", "noteworthy": "swept", "misty_fly": "swept",
	"tempest_shadow": "mohawk",
	"prince_blueblood": "set", "night_light": "set", "ms_harshwhinny": "set", "cloudy_quartz": "set", "blue_bobbin": "set",
	"shining_armor": "neat", "igneous_rock": "neat", "double_diamond": "neat", "sunburst": "neat", "silver_spoon": "neat",
	"coco_pommel": "curly", "stellar_flare": "curly", "diamond_tiara": "curly", "suri_polomare": "curly", "sweetie_drops": "curly",
	"clear_sky": "long", "lighthoof": "long", "lily_lace": "long", "vapor_trail": "long",
	"banana_fluff": "ponytail", "coloratura": "ponytail", "marble_pie": "longish", "wild_fire": "longish",
	"saffron_masala": "puff", "sugar_belle": "longish", "king_sombra": "longish", "daring_do": "longish",
	"tree_hugger": "heavy",
}
const PIECES_OF := {
	"apple_bloom": [BOW], "flitter": [BOW],
	"daring_do": [{"pick": {"material": "daringhat"}, "keep": true}],
	"diamond_tiara": [{"pick": {"material": "dmn"}, "keep": true}],
	"tree_hugger": [{"pick": {"material": "band"}, "keep": true}],
	"coco_pommel": [{"pick": {"material": "clip"}, "keep": true}],
	"stellar_flare": [{"pick": {"material": "clip"}, "keep": true}],
	# Buns: the compact lock on top (hair_h), and the little bits round it.
	"moon_dancer": [{"pick": {"material_is": "hair_h"}, "keep": true}, {"pick": {"size_max": 0.08}, "keep": true}],
	"raven_inkwell": [{"pick": {"material_is": "hair_h"}, "keep": true}, {"pick": {"size_max": 0.08}, "keep": true}],
	# Suri's curled updo (the small locks high at the back): firm.
	"suri_polomare": [{"pick": {"up_min": 0.2, "front_max": -0.1, "size_max": 0.3}, "stiffness": 2.0, "push": 0.6}],
}


static func _specs(pony: Node) -> Array:
	return specs_for_id(_id(pony))


static func specs_for_id(id: String) -> Array:
	if PONIES.has(id):
		if not PIECES_OF.has(id): return PONIES[id]
		var own: Array = (PONIES[id] as Array).duplicate(true)
		(own[0] as Dictionary).pieces = PIECES_OF[id]
		return own
	if not STYLE_OF.has(id) and not PIECES_OF.has(id): return DEFAULT_MANE
	var spec: Dictionary = (DEFAULT_MANE[0] as Dictionary).duplicate()
	spec.merge(STYLES.get(STYLE_OF.get(id, ""), {}), true)
	if PIECES_OF.has(id): spec.pieces = PIECES_OF[id]
	spec.style = STYLE_OF.get(id, "default")
	return [spec]


static func _id(pony: Node) -> String:
	var identity: Variant = pony.get("identity")
	if identity == null: return ""
	return str(identity.character()) if identity.has_method("character") else str(identity.get("id"))


func track(pony: Node3D) -> void:
	if _rows.has(pony) or not wants(pony): return
	var row := {"pony": pony, "built": false, "parts": [], "remainders": {}, "rigs": [], "active": false,
		"last": Vector3.INF, "size": 1.0, "check": randf() * CHECK, "tip": 0.0}
	_rows[pony] = row
	# Worn hats arrive and leave as children of her pivot (pony_fitted_accessories.gd): look again
	# only then (2026-12-17, user: a check on put on / take off, not on a timer).
	var pivot: Variant = pony.get("pivot")
	if pivot is Node:
		var on_wear := _on_wear.bind(pony)
		row.wear_signal = on_wear
		row.wear_pivot = pivot
		(pivot as Node).child_entered_tree.connect(on_wear)
		(pivot as Node).child_exiting_tree.connect(on_wear)


func forget(pony: Variant) -> void:
	if _rows.has(pony):
		var row: Dictionary = _rows[pony]
		_drop(row)
		var on_wear: Variant = row.get("wear_signal")
		var pivot: Variant = row.get("wear_pivot")
		if on_wear is Callable and is_instance_valid(pivot) and pivot is Node:
			if (pivot as Node).child_entered_tree.is_connected(on_wear): (pivot as Node).child_entered_tree.disconnect(on_wear)
			if (pivot as Node).child_exiting_tree.is_connected(on_wear): (pivot as Node).child_exiting_tree.disconnect(on_wear)
	_rows.erase(pony)


# ---------------------------------------------------------------- hats

## Headwear the wardrobe puts on (pony_wardrobe.gd HEADWEAR), as "Wear_<kind>" under her pivot.
const HEADWEAR := ["beanie", "sunhat", "cowpony-hat", "detective-hat", "nurse-cap", "wizard_hat", "goggles", "headphones"]
## Room round a hat (m) in which hair counts as under it.
const HAT_MARGIN := 0.015


## Something joined or left her pivot: look at her hats again once the game has named it (next frame).
func _on_wear(_node: Node, pony: Node3D) -> void:
	# Leaving the tree as she despawns: nothing to look at (2026-12-17: the deferred call then met a
	# freed pony, 66 errors in one session).
	if not is_instance_valid(pony) or pony.is_queued_for_deletion() or not pony.is_inside_tree(): return
	if not _rows.has(pony) or bool(_rows[pony].get("hat_pending", false)): return
	_rows[pony].hat_pending = true
	_refresh_hats_later.call_deferred(pony.get_instance_id())


## The deferred half of _on_wear, by instance id: she may be gone by the next frame.
func _refresh_hats_later(id: int) -> void:
	var pony: Variant = instance_from_id(id)
	if pony == null or not is_instance_valid(pony): return
	_refresh_hats(pony as Node3D)


## The hair under her hats holds still: each strip's joints inside a hat (and those above them on the
## strip) stay as modelled, so hair under a hat doesn't move and a strand hanging out from under the
## brim moves only from there down. The hat itself is the game's and never moves.
func _refresh_hats(pony: Node3D) -> void:
	if not _rows.has(pony) or not is_instance_valid(pony): return
	var row: Dictionary = _rows[pony]
	row.hat_pending = false
	if not bool(row.built): return
	var boxes := _hat_boxes(pony)
	for p: Dictionary in row.parts:
		if not p.has("strips"): continue
		for s: Dictionary in (p.rig as Object).get("strips"):
			var jh: Array = s.get("jh", [])
			var hold := 0
			for k in range(1, jh.size()):
				for box: AABB in boxes:
					if box.has_point(jh[k]): hold = k; break
			s.hold = hold


## Her hats as boxes in her head bone's space: Applejack's and Braeburn's own (identity accessories
## ending in "Hat", unless a worn hat covers it) and any headwear she wears.
func _hat_boxes(pony: Node3D) -> Array:
	var sk: Variant = pony.get("hair_skeleton")
	if not sk is Skeleton3D: return []
	var hb := (sk as Skeleton3D).find_bone("mHead")
	if hb < 0: return []
	var to_head := ((sk as Skeleton3D).global_transform * (sk as Skeleton3D).get_bone_global_pose(hb)).affine_inverse()
	var meshes: Array = []
	var identity: Variant = pony.get("identity")
	var hair: Variant = pony.get("hair")
	if identity != null and hair is Node and not bool(pony.get_meta("wardrobe_covers_hat", false)):
		for name: Variant in identity.get("accessories"):
			if not str(name).ends_with("Hat"): continue
			var mi := (hair as Node).find_child(str(name), true, false) as MeshInstance3D
			if mi == null and sk is Node: mi = (sk as Node).find_child(str(name), true, false) as MeshInstance3D
			if mi != null: meshes.append(mi)
	var pivot: Variant = pony.get("pivot")
	if pivot is Node:
		for child: Node in (pivot as Node).get_children():
			if not child is MeshInstance3D or child.is_queued_for_deletion(): continue
			var nm := String(child.name)
			for kind: String in HEADWEAR:
				if nm.begins_with("Wear_" + kind): meshes.append(child); break
	var boxes: Array = []
	for mi: MeshInstance3D in meshes:
		var box := _mesh_box(mi, to_head)
		if box.size != Vector3.ZERO: boxes.append(box.grow(HAT_MARGIN))
	return boxes


## A mesh's vertices where they are now (skinned: by each vertex's heaviest bone), in `to` space.
static func _mesh_box(mi: MeshInstance3D, to: Transform3D) -> AABB:
	if mi.mesh == null: return AABB()
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
	var mats: Array[Transform3D] = []
	if skel != null:
		for i in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(i)
			if bone < 0: bone = skel.find_bone(str(mi.skin.get_bind_name(i)))
			mats.append(to * skel.global_transform * (skel.get_bone_global_pose(bone) if bone >= 0 else Transform3D()) * mi.skin.get_bind_pose(i))
	var flat := to * mi.global_transform
	var lo := Vector3(INF, INF, INF); var hi := -lo
	for si in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: Variant = a[Mesh.ARRAY_BONES]; var w: Variant = a[Mesh.ARRAY_WEIGHTS]
		var per := (b as PackedInt32Array).size() / maxi(v.size(), 1) if b is PackedInt32Array and not mats.is_empty() else 0
		for i in v.size():
			var q: Vector3
			if per > 0:
				var best := 0; var bw := -1.0
				for k in per:
					if (w as PackedFloat32Array)[i * per + k] > bw: bw = (w as PackedFloat32Array)[i * per + k]; best = (b as PackedInt32Array)[i * per + k]
				q = mats[clampi(best, 0, mats.size() - 1)] * v[i]
			else:
				q = flat * v[i]
			lo = lo.min(q); hi = hi.max(q)
	if not lo.is_finite(): return AABB()
	return AABB(lo, hi - lo)


func drop_all() -> void:
	for pony: Variant in _rows.keys(): _drop(_rows[pony])
	_rows.clear()


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		for pony: Variant in _rows.keys(): _deactivate(_rows[pony])


## 0..1: how far the tail tip's own curve evens out (the gallop's share).
func set_tip_straight(pony: Node, amount: float) -> void:
	if _rows.has(pony): _rows[pony].tip = clampf(amount, 0.0, 1.0)


func reset(pony: Node) -> void:
	if not _rows.has(pony): return
	for p: Dictionary in _rows[pony].parts:
		if is_instance_valid(p.spring): p.spring.call("reset")


## `mane tune`: every pony's mane (or tail tip) springs to these values, live, not saved.
func tune(which: String, stiffness: float, drag: float, gravity: float) -> int:
	var n := 0
	for pony: Variant in _rows.keys():
		var row: Dictionary = _rows[pony]
		for p: Dictionary in row.parts:
			if not str(p.part).begins_with(which): continue
			p.spec = (p.spec as Dictionary).duplicate()
			p.spec.stiffness = stiffness; p.spec.drag = drag; p.spec.gravity = gravity
			_spring_to_size(p, float(row.size))
			n += 1
	return n


func info(pony: Node) -> String:
	if not _rows.has(pony): return "no hair chains for her (the princesses' hair is Flowing Manes')"
	var row: Dictionary = _rows[pony]
	if not bool(row.built): return "chains not built yet"
	var bits: Array = []
	for p: Dictionary in row.parts:
		var off: Array = p.get("off", [])
		bits.append("%s (%s%d joints, %d tris%s)" % [p.part, ("%d strips x " % int(p.strips)) if p.has("strips") else "", int(p.spec.chain), int(p.tris), ("; no " + "/".join(off)) if not off.is_empty() else ""])
	return "%s; %s" % ["active" if bool(row.active) else ("inactive (over the moving-manes limit of %d)" % cap if enabled and _near(pony) and not _allowed.has(pony) else "inactive (far, hair LOD, or switched off)"), ", ".join(bits)]


func _process(delta: float) -> void:
	_built_this_frame = false
	_rank_timer -= delta
	if _rank_timer <= 0.0:
		_rank_timer = CHECK
		_rank()
	for pony: Variant in _rows.keys():
		if not is_instance_valid(pony):
			forget(pony)
			continue
		var row: Dictionary = _rows[pony]
		row.check = float(row.check) - delta
		if float(row.check) <= 0.0:
			row.check = CHECK
			_update(row)
		if bool(row.active):
			_follow(row, delta)


## Every CHECK: build once she's ready, then switch on/off with her distance and the setting, and
## keep the game's merged hair hidden while on (its LOD pass can show it again).
func _update(row: Dictionary) -> void:
	var pony: Node3D = row.pony
	if bool(row.get("none", false)): return
	if bool(row.built): _mirror_modes(row)
	var want := enabled and _near(pony) and _allowed.has(pony)
	if want and not bool(row.built):
		if _built_this_frame:
			row.check = 0.0
			return
		if not _build(row): return
		_built_this_frame = true
		if bool(row.get("none", false)): return
	if want and not bool(row.active): _activate(row)
	elif not want and bool(row.active): _deactivate(row)
	if bool(row.active):
		_hide_game_hair(row)
		if USE_COLLISIONS: _floor(row)


## Her hair skeleton is parked and woken by the game without tracking the strip chains built under
## it: copy its current callback mode onto them (never the tail tip's).
func _mirror_modes(row: Dictionary) -> void:
	var sk: Variant = (row.pony as Node).get("hair_skeleton")
	if not sk is Skeleton3D: return
	var mode := (sk as Skeleton3D).modifier_callback_mode_process
	for p: Dictionary in row.parts:
		if not p.has("strips"): continue
		var chain: Variant = p.chain
		if not chain is Skeleton3D: continue
		var skel := chain as Skeleton3D
		if skel.modifier_callback_mode_process == mode: continue
		var was_manual := skel.modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		skel.modifier_callback_mode_process = mode
		if was_manual and mode != Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL and is_instance_valid(p.spring):
			p.spring.call("reset")


## Which ponies may have moving manes now: those near enough, nearest to the camera first, up to cap.
func _rank() -> void:
	_allowed.clear()
	if not enabled: return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var from := cam.global_position if cam != null else Vector3.ZERO
	var list: Array = []
	for pony: Variant in _rows.keys():
		if not is_instance_valid(pony) or bool(_rows[pony].get("none", false)) or not _near(pony as Node3D): continue
		var d := (pony as Node3D).global_position.distance_to(from) if cam != null else 0.0
		if bool(_rows[pony].active): d -= CAP_HOLD
		list.append([d, pony])
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for i in mini(cap, list.size()): _allowed[list[i][1]] = true


func _near(pony: Node3D) -> bool:
	if not pony.is_inside_tree() or not pony.visible: return false
	var pivot: Variant = pony.get("pivot")
	if pivot is Node3D and not (pivot as Node3D).is_visible_in_tree(): return false
	if bool(pony.get_meta("crowd_hidden", false)): return false
	if pony.get("sim_tier") != null and int(pony.get("sim_tier")) > 1: return false
	if pony.get("_hair_lod") == true: return false
	var sk: Variant = pony.get("hair_skeleton")
	if sk is Skeleton3D and (sk as Skeleton3D).modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL: return false
	var tail: Variant = pony.get("tail_motion")
	return tail is SkeletonModifier3D and (tail as SkeletonModifier3D).active


# ---------------------------------------------------------------- building

func _build(row: Dictionary) -> bool:
	var pony: Node3D = row.pony
	var sk: Variant = pony.get("hair_skeleton")
	var hair: Variant = pony.get("hair")
	var identity: Variant = pony.get("identity")
	if not sk is Skeleton3D or not hair is Node or identity == null: return false
	var prefix := str(identity.get("hair_prefix"))
	var by_mesh := {}
	for spec: Dictionary in _specs(pony):
		var key := str(spec.mesh)
		if not by_mesh.has(key): by_mesh[key] = []
		(by_mesh[key] as Array).append(spec)
	for key: String in by_mesh:
		var rig := (hair as Node).find_child(prefix + "Devkit" + key, true, false) as MeshInstance3D
		if rig == null or rig.mesh == null or rig.skin == null: continue
		_split(row, rig, sk, by_mesh[key])
	row.built = true
	# No mane we can move (no "<prefix>DevkitMane" rig mesh, or none of it on head/neck/chest): leave
	# her hair to the game entirely, never hide it.
	if (row.parts as Array).is_empty():
		row.none = true
		for rig: Variant in row.remainders:
			if is_instance_valid(row.remainders[rig]): (row.remainders[rig] as Node).queue_free()
		row.remainders = {}; row.rigs = []
		return true
	row.size = _size(pony)
	if USE_COLLISIONS: _make_colliders(row)
	for p: Dictionary in row.parts: _spring_to_size(p, float(row.size))
	_refresh_hats(pony)
	_deactivate(row)
	return true


## Per-vertex lock/skin work for `_split`'s four-weight fast path, on the calling thread.
static func _owner4_bones(start: int, end: int, owner: PackedInt32Array, bones: PackedInt32Array, weights: PackedFloat32Array, verts: PackedVector3Array,
		mats: Array, single_set: PackedByteArray, local_o: PackedVector3Array, lnorm_o: PackedVector3Array, ltan_o: PackedFloat32Array,
		norm_arr: PackedVector3Array, has_n: bool, has_t: bool) -> void:
	for v in range(start, end):
		var j := v - start
		var base := v * 4
		var b0 := bones[base]; var b1 := bones[base + 1]; var b2 := bones[base + 2]; var b3 := bones[base + 3]
		var w0 := weights[base]; var w1 := weights[base + 1]; var w2 := weights[base + 2]; var w3 := weights[base + 3]
		var total := w0 + w1 + w2 + w3
		if total <= 0.0: continue
		var nz := 0
		if w0 > 0.0: nz += 1
		if w1 > 0.0: nz += 1
		if w2 > 0.0: nz += 1
		if w3 > 0.0: nz += 1
		if nz == 1:
			var bi := b0 if w0 > 0.0 else (b1 if w1 > 0.0 else (b2 if w2 > 0.0 else b3))
			if bi < 0 or bi >= single_set.size() or single_set[bi] == 0: continue
			var mk: Transform3D = mats[bi]
			owner[j] = 0
			local_o[j] = mk * verts[v]
			if has_n: lnorm_o[j] = (mk.basis * norm_arr[v]).normalized()
			if has_t:
				var tv := (mk.basis * Vector3(ltan_o[j * 4], ltan_o[j * 4 + 1], ltan_o[j * 4 + 2])).normalized()
				ltan_o[j * 4] = tv.x; ltan_o[j * 4 + 1] = tv.y; ltan_o[j * 4 + 2] = tv.z
			continue
		var share := 0.0
		if b0 >= 0 and b0 < single_set.size() and single_set[b0] != 0: share += w0
		if b1 >= 0 and b1 < single_set.size() and single_set[b1] != 0: share += w1
		if b2 >= 0 and b2 < single_set.size() and single_set[b2] != 0: share += w2
		if b3 >= 0 and b3 < single_set.size() and single_set[b3] != 0: share += w3
		if share / total < LOCKED: continue
		var m := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
		if w0 > 0.0:
			var mk: Transform3D = mats[b0]
			m.basis.x += mk.basis.x * w0; m.basis.y += mk.basis.y * w0; m.basis.z += mk.basis.z * w0; m.origin += mk.origin * w0
		if w1 > 0.0:
			var mk: Transform3D = mats[b1]
			m.basis.x += mk.basis.x * w1; m.basis.y += mk.basis.y * w1; m.basis.z += mk.basis.z * w1; m.origin += mk.origin * w1
		if w2 > 0.0:
			var mk: Transform3D = mats[b2]
			m.basis.x += mk.basis.x * w2; m.basis.y += mk.basis.y * w2; m.basis.z += mk.basis.z * w2; m.origin += mk.origin * w2
		if w3 > 0.0:
			var mk: Transform3D = mats[b3]
			m.basis.x += mk.basis.x * w3; m.basis.y += mk.basis.y * w3; m.basis.z += mk.basis.z * w3; m.origin += mk.origin * w3
		m.basis.x /= total; m.basis.y /= total; m.basis.z /= total; m.origin /= total
		owner[j] = 0
		local_o[j] = m * verts[v]
		if has_n: lnorm_o[j] = (m.basis * norm_arr[v]).normalized()
		if has_t:
			var tv := (m.basis * Vector3(ltan_o[j * 4], ltan_o[j * 4 + 1], ltan_o[j * 4 + 2])).normalized()
			ltan_o[j * 4] = tv.x; ltan_o[j * 4 + 1] = tv.y; ltan_o[j * 4 + 2] = tv.z


static func _owner4_bind(start: int, end: int, owner: PackedInt32Array, bones: PackedInt32Array, weights: PackedFloat32Array, verts: PackedVector3Array,
		mats: Array, single_bind: int, local_o: PackedVector3Array, lnorm_o: PackedVector3Array, ltan_o: PackedFloat32Array,
		norm_arr: PackedVector3Array, has_n: bool, has_t: bool) -> void:
	for v in range(start, end):
		var j := v - start
		var base := v * 4
		var b0 := bones[base]; var b1 := bones[base + 1]; var b2 := bones[base + 2]; var b3 := bones[base + 3]
		var w0 := weights[base]; var w1 := weights[base + 1]; var w2 := weights[base + 2]; var w3 := weights[base + 3]
		var total := w0 + w1 + w2 + w3
		if total <= 0.0 or single_bind < 0: continue
		var nz := 0
		if w0 > 0.0: nz += 1
		if w1 > 0.0: nz += 1
		if w2 > 0.0: nz += 1
		if w3 > 0.0: nz += 1
		if nz == 1:
			var bi := b0 if w0 > 0.0 else (b1 if w1 > 0.0 else (b2 if w2 > 0.0 else b3))
			if bi != single_bind: continue
			var mk: Transform3D = mats[bi]
			owner[j] = 0
			local_o[j] = mk * verts[v]
			if has_n: lnorm_o[j] = (mk.basis * norm_arr[v]).normalized()
			if has_t:
				var tv := (mk.basis * Vector3(ltan_o[j * 4], ltan_o[j * 4 + 1], ltan_o[j * 4 + 2])).normalized()
				ltan_o[j * 4] = tv.x; ltan_o[j * 4 + 1] = tv.y; ltan_o[j * 4 + 2] = tv.z
			continue
		var best := b0; var bw := w0
		if w1 > bw: bw = w1; best = b1
		if w2 > bw: bw = w2; best = b2
		if w3 > bw: bw = w3; best = b3
		if best != single_bind or bw / total < LOCKED: continue
		var m := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
		if w0 > 0.0:
			var mk: Transform3D = mats[b0]
			m.basis.x += mk.basis.x * w0; m.basis.y += mk.basis.y * w0; m.basis.z += mk.basis.z * w0; m.origin += mk.origin * w0
		if w1 > 0.0:
			var mk: Transform3D = mats[b1]
			m.basis.x += mk.basis.x * w1; m.basis.y += mk.basis.y * w1; m.basis.z += mk.basis.z * w1; m.origin += mk.origin * w1
		if w2 > 0.0:
			var mk: Transform3D = mats[b2]
			m.basis.x += mk.basis.x * w2; m.basis.y += mk.basis.y * w2; m.basis.z += mk.basis.z * w2; m.origin += mk.origin * w2
		if w3 > 0.0:
			var mk: Transform3D = mats[b3]
			m.basis.x += mk.basis.x * w3; m.basis.y += mk.basis.y * w3; m.basis.z += mk.basis.z * w3; m.origin += mk.origin * w3
		m.basis.x /= total; m.basis.y /= total; m.basis.z /= total; m.origin /= total
		owner[j] = 0
		local_o[j] = m * verts[v]
		if has_n: lnorm_o[j] = (m.basis * norm_arr[v]).normalized()
		if has_t:
			var tv := (m.basis * Vector3(ltan_o[j * 4], ltan_o[j * 4 + 1], ltan_o[j * 4 + 2])).normalized()
			ltan_o[j * 4] = tv.x; ltan_o[j * 4 + 1] = tv.y; ltan_o[j * 4 + 2] = tv.z


static func _crest_range(start: int, end: int, p: PackedVector3Array, info: PackedVector3Array, spine: Array[Vector3], seg_len: Array[float], total: float) -> void:
	var s0 := spine[0]; var s1 := spine[1]; var s2 := spine[2]; var s3 := spine[3]
	var l0 := seg_len[0]; var l1 := seg_len[1]
	for i in range(start, end):
		var q := p[i]
		var best := INF; var t := 0.0
		var a := s0; var b := s1
		for k in 3:
			if k == 1: a = s1; b = s2
			elif k == 2: a = s2; b = s3
			var c := Geometry3D.get_closest_point_to_segment(q, a, b)
			var d := c.distance_to(q)
			if d < best:
				best = d
				var acc := 0.0 if k == 0 else (l0 if k == 1 else l0 + l1)
				t = (acc + c.distance_to(a)) / total
		var c0 := Geometry3D.get_closest_point_to_segment(q, s0, s1)
		var c1 := Geometry3D.get_closest_point_to_segment(q, s1, s2)
		var c2 := Geometry3D.get_closest_point_to_segment(q, s2, s3)
		var d0 := c0.distance_to(q); var d1 := c1.distance_to(q); var d2 := c2.distance_to(q)
		var best := minf(d0, minf(d1, d2))
		var band := best * CREST_BAND + 0.005
		var w0 := maxf(0.0, 1.0 - (d0 - best) / band); var w1 := maxf(0.0, 1.0 - (d1 - best) / band); var w2 := maxf(0.0, 1.0 - (d2 - best) / band)
		w0 *= w0; w1 *= w1; w2 *= w2
		var t := (w0 * c0.distance_to(s0) + w1 * (l0 + c1.distance_to(s1)) + w2 * (l0 + l1 + c2.distance_to(s2))) / (w0 + w1 + w2) / total
		info[i - start] = Vector3(t, best, 0.0)


func _split_owner4(by_bones: bool, n: int, bones: PackedInt32Array, weights: PackedFloat32Array, verts: PackedVector3Array,
		mats: Array, single_set: PackedByteArray, single_bind: int, lnorm_o: PackedVector3Array, ltan_o: PackedFloat32Array,
		norm_arr: PackedVector3Array) -> Dictionary:
	var has_n := not lnorm_o.is_empty()
	var has_t := not ltan_o.is_empty()
	var owner := PackedInt32Array(); owner.resize(n); owner.fill(-1)
	var local_o := PackedVector3Array(); local_o.resize(n)
	if by_bones:
		_owner4_bones(0, n, owner, bones, weights, verts, mats, single_set, local_o, lnorm_o, ltan_o, norm_arr, has_n, has_t)
	else:
		_owner4_bind(0, n, owner, bones, weights, verts, mats, single_bind, local_o, lnorm_o, ltan_o, norm_arr, has_n, has_t)
	return {"owner": owner, "local": local_o, "lnorm": lnorm_o, "ltan": ltan_o}


## Copies the pieces locked to each spec's bone out of `rig` onto chains; the rest becomes the
## remainder mesh (the game's own skinning), drawn in the rig mesh's place while active.
func _split(row: Dictionary, rig: MeshInstance3D, sk: Skeleton3D, specs: Array) -> void:
	var skin := rig.skin
	var binds: Array[int] = []
	for spec: Dictionary in specs:
		var found := -1
		var bone := sk.find_bone(str(spec.bone))
		for i in skin.get_bind_count():
			if str(skin.get_bind_name(i)) == str(spec.bone) or (bone >= 0 and skin.get_bind_bone(i) == bone): found = i; break
		binds.append(found)
	# Spread pieces ("bones": several): a vertex is theirs when those bones together carry LOCKED of it.
	var sets: Array = []
	for spec: Dictionary in specs:
		var set := PackedByteArray(); set.resize(skin.get_bind_count())
		for name: Variant in spec.get("bones", [spec.bone]):
			var bone := sk.find_bone(str(name))
			for i in skin.get_bind_count():
				if str(skin.get_bind_name(i)) == str(name) or (bone >= 0 and skin.get_bind_bone(i) == bone): set[i] = 1
		sets.append(set)
	# Each skin bind as it poses now, in the space of each spec's bone (the space its chain rides in):
	# a vertex's place there is its skinned place now (exact for any blend of bones).
	var into: Array = []
	for spec: Dictionary in specs:
		var ride := Transform3D.IDENTITY
		if not bool(spec.get("strips", false)):
			ride = (sk.get_bone_global_pose(sk.find_bone(str(spec.bone)))).affine_inverse()
		var mats: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var bone := skin.get_bind_bone(i)
			if bone < 0: bone = sk.find_bone(str(skin.get_bind_name(i)))
			mats.append(ride * (sk.get_bone_global_pose(bone) if bone >= 0 else Transform3D()) * skin.get_bind_pose(i))
		into.append(mats)
	var mesh := rig.mesh
	var remainder := ArrayMesh.new()
	var piece_surfaces: Array = []   # per spec: [{arrays, tris, material}]
	for s in specs.size(): piece_surfaces.append([])
	var single := specs.size() == 1
	var single_bones := single and (specs[0] as Dictionary).has("bones")
	var single_set: PackedByteArray = sets[0] if single_bones else PackedByteArray()
	var single_bind: int = binds[0] if single else -1
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if index.is_empty():
			index.resize(verts.size())
			for i in verts.size(): index[i] = i
		var per := bones.size() / maxi(verts.size(), 1)
		var normals_in: Variant = arrays[Mesh.ARRAY_NORMAL]
		var tangents_in: Variant = arrays[Mesh.ARRAY_TANGENT]
		var locals: Array = []
		var lnorms: Array = []
		var ltans: Array = []
		for s in specs.size():
			var local := PackedVector3Array(); local.resize(verts.size())
			locals.append(local)
			var lnorm := PackedVector3Array(); var ltan := PackedFloat32Array()
			if normals_in is PackedVector3Array: lnorm.resize(verts.size()); lnorm.fill(Vector3.UP)
			if tangents_in is PackedFloat32Array: ltan = (tangents_in as PackedFloat32Array).duplicate()
			lnorms.append(lnorm); ltans.append(ltan)
		# Which piece each vertex is locked to (-1 none), and its place in that piece's bone space.
		var owner := PackedInt32Array(); owner.resize(verts.size()); owner.fill(-1)
		if per > 0:
			if per == 4 and single:
				var lnorm_o: PackedVector3Array = lnorms[0]
				var ltan_o: PackedFloat32Array = ltans[0]
				var norm_arr := normals_in as PackedVector3Array if normals_in is PackedVector3Array else PackedVector3Array()
				var res := _split_owner4(single_bones, verts.size(), bones, weights, verts, into[0],
					single_set, single_bind, lnorm_o, ltan_o, norm_arr)
				owner = res.owner
				locals[0] = res.local
				lnorms[0] = res.lnorm
				ltans[0] = res.ltan
			elif single and not single_bones:
				var mats: Array = into[0]
				var local_o: PackedVector3Array = locals[0]
				var lnorm_o: PackedVector3Array = lnorms[0]
				var ltan_o: PackedFloat32Array = ltans[0]
				var norm_arr := normals_in as PackedVector3Array if normals_in is PackedVector3Array else PackedVector3Array()
				var has_n := not lnorm_o.is_empty()
				var has_t := not ltan_o.is_empty()
				for v in verts.size():
					var base := v * per
					var total := 0.0; var best := -1; var bw := 0.0
					var m := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
					for k in per:
						var bi := bones[base + k]
						var ww := weights[base + k]
						total += ww
						if ww > bw: bw = ww; best = bi
						if ww > 0.0:
							var mk: Transform3D = mats[bi]
							m.basis.x += mk.basis.x * ww; m.basis.y += mk.basis.y * ww; m.basis.z += mk.basis.z * ww; m.origin += mk.origin * ww
					if total <= 0.0 or single_bind < 0 or best != single_bind or bw / total < LOCKED: continue
					m.basis.x /= total; m.basis.y /= total; m.basis.z /= total; m.origin /= total
					owner[v] = 0
					local_o[v] = m * verts[v]
					if has_n: lnorm_o[v] = (m.basis * norm_arr[v]).normalized()
					if has_t:
						var tv := (m.basis * Vector3(ltan_o[v * 4], ltan_o[v * 4 + 1], ltan_o[v * 4 + 2])).normalized()
						ltan_o[v * 4] = tv.x; ltan_o[v * 4 + 1] = tv.y; ltan_o[v * 4 + 2] = tv.z
			else:
				for v in verts.size():
					var base := v * per
					var best := -1; var w := 0.0; var total := 0.0
					if single_bones:
						var share := 0.0
						for k in per:
							var bi := bones[base + k]
							var ww := weights[base + k]
							total += ww
							if bi >= 0 and bi < single_set.size() and single_set[bi] != 0: share += ww
						if total <= 0.0 or share / total < LOCKED: continue
						owner[v] = 0
					else:
						for k in per:
							var bi := bones[base + k]
							var ww := weights[base + k]
							total += ww
							if ww > w: w = ww; best = bi
						if total <= 0.0: continue
						for s in specs.size():
							if specs[s].has("bones"):
								var set: PackedByteArray = sets[s]
								var share_s := 0.0
								for k in per:
									var bi := bones[base + k]
									if bi >= 0 and bi < set.size() and set[bi] != 0: share_s += weights[base + k]
								if share_s / total >= LOCKED: owner[v] = s
							elif binds[s] >= 0 and best == binds[s] and w / total >= LOCKED: owner[v] = s
					var o := owner[v]
					if o < 0: continue
					var mats: Array = into[o]
					var m := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
					var tot := 0.0
					for k in per:
						var ww := weights[base + k]
						if ww <= 0.0: continue
						var mk: Transform3D = mats[bones[base + k]]
						m.basis.x += mk.basis.x * ww; m.basis.y += mk.basis.y * ww; m.basis.z += mk.basis.z * ww
						m.origin += mk.origin * ww
						tot += ww
					if tot <= 0.0: continue
					m.basis.x /= tot; m.basis.y /= tot; m.basis.z /= tot; m.origin /= tot
					var local_o: PackedVector3Array = locals[o]
					local_o[v] = m * verts[v]
					var lnorm_o: PackedVector3Array = lnorms[o]
					if not lnorm_o.is_empty(): lnorm_o[v] = (m.basis * (normals_in as PackedVector3Array)[v]).normalized()
					var ltan_o: PackedFloat32Array = ltans[o]
					if not ltan_o.is_empty():
						var tv := (m.basis * Vector3(ltan_o[v * 4], ltan_o[v * 4 + 1], ltan_o[v * 4 + 2])).normalized()
						ltan_o[v * 4] = tv.x; ltan_o[v * 4 + 1] = tv.y; ltan_o[v * 4 + 2] = tv.z
		var all_owned := false
		if single and not index.is_empty():
			all_owned = true
			for o in owner:
				if o == 0: continue
				all_owned = false
				break
		if all_owned:
			(piece_surfaces[0] as Array).append({"arrays": arrays, "tris": index, "material": rig.get_active_material(si),
				"local": locals[0], "lnorm": lnorms[0], "ltan": ltans[0]})
			continue
		var rest_list: Array[int] = []
		var tris: Array = []
		for s in specs.size():
			var bucket: Array[int] = []
			tris.append(bucket)
		for t in range(0, index.size() - 2, 3):
			var a := index[t]; var b := index[t + 1]; var c := index[t + 2]
			var o := owner[a]
			if o >= 0 and owner[b] == o and owner[c] == o:
				var bucket: Array[int] = tris[o]
				bucket.append(a); bucket.append(b); bucket.append(c)
			else:
				rest_list.append(a); rest_list.append(b); rest_list.append(c)
		var rest_tris := PackedInt32Array(rest_list)
		var material := rig.get_active_material(si)
		if not rest_tris.is_empty():
			var copy := arrays.duplicate()
			copy[Mesh.ARRAY_INDEX] = rest_tris
			remainder.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copy, [], {}, _flags(per))
			remainder.surface_set_material(remainder.get_surface_count() - 1, material)
		for s in specs.size():
			var tri_list: Array[int] = tris[s]
			if tri_list.is_empty(): continue
			(piece_surfaces[s] as Array).append({"arrays": arrays, "tris": PackedInt32Array(tri_list), "material": material,
				"local": locals[s], "lnorm": lnorms[s], "ltan": ltans[s]})
	# The remainder in the rig mesh's place (same skin, same skeleton).
	var rest_mi := MeshInstance3D.new()
	rest_mi.name = "LMT_" + String(rig.name)   # not "<prefix>Devkit…": the game's hair LOD and mesh merging look for those
	rest_mi.set_meta(OWN, true)
	_copy_instance(rig, rest_mi)
	rig.get_parent().add_child(rest_mi)
	rest_mi.transform = rig.transform
	rest_mi.mesh = remainder
	rest_mi.skin = rig.skin
	# A hidden rig mesh lets go of its skeleton (hybrid_mare.gd parks it under meta parked_skeleton
	# until it shows again): read it the game's way, else her hair skeleton (2026-12-17, log: Octavia
	# and 12 others built while parked got a remainder with no skeleton).
	var rig_sk := rig.get_node_or_null(rig.get_meta(&"parked_skeleton", rig.skeleton)) as Skeleton3D
	rest_mi.skeleton = rest_mi.get_path_to(rig_sk if rig_sk != null else sk)
	rest_mi.visible = false
	row.remainders[rig] = rest_mi
	(row.rigs as Array).append(rig)
	for s in specs.size():
		if binds[s] < 0 or (piece_surfaces[s] as Array).is_empty(): continue
		# A piece is often several locks (Fluttershy's chest piece: one each side of her neck; her
		# head piece: the back and the fringe): one chain each, down the middle of that lock, so
		# no chain runs through the gap between them (inside her neck or head).
		var locks := _locks(piece_surfaces[s])
		# Accessories a lock carries (Applejack's mane tie): which lock each one sits on. Strip
		# locks are in hair-skeleton space while the accessory box is in its bone's space.
		var is_strip := bool((specs[s] as Dictionary).get("strips", false))
		var into_acc := Transform3D.IDENTITY
		if is_strip:
			into_acc = sk.get_bone_global_pose(sk.find_bone(str(specs[s].bone))).affine_inverse()
		var carried := {}   # lock index -> [accessory dicts]
		for name: Variant in (specs[s] as Dictionary).get("carry", []):
			var acc := _accessory(rig, sk, str(name), str(specs[s].bone))
			if acc.is_empty(): continue
			for li in locks.size():
				if _touches(locks[li], acc.box, into_acc):
					if not carried.has(li): carried[li] = []
					(carried[li] as Array).append(acc)
					break
		if is_strip:
			# Every lock an accessory is tied round moves as one with it (Applejack's ponytail and the
			# tuft below its tie are two locks: flowing apart, the tie came off the tuft, 2026-12-29).
			for li: int in carried.keys():
				for acc: Dictionary in carried[li]:
					for lj in locks.size():
						if lj == li or (locks[lj] as Array).is_empty() or not _touches(locks[lj], acc.box, into_acc): continue
						(locks[li] as Array).append_array(locks[lj]); locks[lj] = []
			if bool((specs[s] as Dictionary).get("flow", true)): _join_ends(locks, specs[s], sk)
			var part := _strip_rig(row, rig, sk, specs[s], locks, carried)
			if not part.is_empty(): (row.parts as Array).append(part)
			continue
		for i in locks.size():
			var spec: Dictionary = (specs[s] as Dictionary).duplicate()
			if locks.size() > 1: spec.part = "%s_%d" % [spec.part, i + 1]
			var part := _chain(row, rig, sk, spec, skin.get_bind_pose(binds[s]), locks[i])
			if part.is_empty(): continue
			(row.parts as Array).append(part)
			for acc: Dictionary in carried.get(i, []): _carry(row, part, acc)

## Little pieces hanging at the end of a long lock (the tuft and bead of Sugar Belle's plait) join it:
## flowing, it would leave them behind. Hair-skeleton space.
const END_SIZE := 0.2
const END_GAP := 0.02
func _join_ends(locks: Array, spec: Dictionary, sk: Skeleton3D) -> void:
	var head_y := sk.get_bone_global_pose(sk.find_bone("mHead")).origin.y
	var boxes: Array[AABB] = []
	for lock: Array in locks:
		var box := AABB(); var first := true
		for surf: Dictionary in lock:
			var local: PackedVector3Array = surf.local
			for i in (surf.tris as PackedInt32Array):
				if first: box = AABB(local[i], Vector3.ZERO); first = false
				else: box = box.expand(local[i])
		boxes.append(box)
	for li in locks.size():
		var box := boxes[li]
		if (locks[li] as Array).is_empty() or box.size.length() > END_SIZE or box.position.y > head_y - 0.03: continue
		var mats := []
		for surf: Dictionary in locks[li]:
			if surf.material != null: mats.append((surf.material as Material).resource_name.to_lower())
		var rule := _lock_rule(spec, {"up": box.get_center().y - head_y, "front": 0.0, "side": 0.0, "size": box.size.length(), "tris": 0, "mats": mats})
		if bool(rule.keep) or not is_equal_approx(float(rule.stiff), 1.0): continue
		for lj in locks.size():
			if lj == li or (locks[lj] as Array).is_empty() or boxes[lj].size.y <= FLOW_LENGTH or boxes[lj].position.y >= head_y + FLOW_BELOW: continue
			if not _touches(locks[lj], box.grow(END_GAP)): continue
			(locks[lj] as Array).append_array(locks[li]); locks[li] = []
			break


## The piece's surfaces split into locks: its connected islands (vertices welded by position),
## islands whose centres lie within LOCK_GAP of each other joined into one lock. Every triangle
## lands in exactly one lock. Biggest lock first.
static func _locks(surfaces: Array) -> Array:
	var keys := {}
	var parent := PackedInt32Array()
	var pos: Array[Vector3] = []
	var vid: Array = []   # per surface: PackedInt32Array vertex -> welded id (-1 unused)
	for surf: Dictionary in surfaces:
		var verts: PackedVector3Array = surf.arrays[Mesh.ARRAY_VERTEX]
		var ids := PackedInt32Array(); ids.resize(verts.size()); ids.fill(-1)
		var tris: PackedInt32Array = surf.tris
		for t in range(0, tris.size(), 3):
			var ia := tris[t]; var ib := tris[t + 1]; var ic := tris[t + 2]
			var a := ids[ia]
			if a < 0:
				var ka := Vector3i((verts[ia] * WELD).round())
				a = keys.get(ka, -1)
				if a < 0:
					a = pos.size(); keys[ka] = a; pos.append(verts[ia]); parent.append(a)
				ids[ia] = a
			var b := ids[ib]
			if b < 0:
				var kb := Vector3i((verts[ib] * WELD).round())
				b = keys.get(kb, -1)
				if b < 0:
					b = pos.size(); keys[kb] = b; pos.append(verts[ib]); parent.append(b)
				ids[ib] = b
			var c := ids[ic]
			if c < 0:
				var kc := Vector3i((verts[ic] * WELD).round())
				c = keys.get(kc, -1)
				if c < 0:
					c = pos.size(); keys[kc] = c; pos.append(verts[ic]); parent.append(c)
				ids[ic] = c
			while parent[a] != a:
				parent[a] = parent[parent[a]]
				a = parent[a]
			while parent[b] != b:
				parent[b] = parent[parent[b]]
				b = parent[b]
			while parent[c] != c:
				parent[c] = parent[parent[c]]
				c = parent[c]
			parent[b] = a
			parent[c] = a
		vid.append(ids)
	# Island centres.
	var sums := PackedVector3Array(); sums.resize(pos.size())
	var counts := PackedInt32Array(); counts.resize(pos.size())
	var islands: Array = []
	for v in pos.size():
		var r := v
		while parent[r] != r:
			parent[r] = parent[parent[r]]
			r = parent[r]
		if counts[r] == 0: islands.append(r)
		sums[r] = sums[r] + pos[v]
		counts[r] = counts[r] + 1
	var centre := {}
	for r: int in islands: centre[r] = sums[r] / float(counts[r])
	# Join islands whose centres are close (single link), with a spatial hash and union-find.
	var cells := {}
	var cell_of: Array[Vector3i] = []
	for i in islands.size():
		var c: Vector3 = centre[islands[i]]
		var cell := Vector3i(floori(c.x / LOCK_GAP), floori(c.y / LOCK_GAP), floori(c.z / LOCK_GAP))
		cell_of.append(cell)
		if not cells.has(cell): cells[cell] = []
		(cells[cell] as Array).append(i)
	var gparent := {}
	for r: int in islands: gparent[r] = r
	var gap2 := LOCK_GAP * LOCK_GAP
	for i in islands.size():
	for i in islands.size():
		var c: Vector3 = centre[islands[i]]
		var cell := Vector3i(floori(c.x / LOCK_GAP), floori(c.y / LOCK_GAP), floori(c.z / LOCK_GAP))
		cell_of.append(cell)
		if not cells.has(cell): cells[cell] = []
		(cells[cell] as Array).append(i)
	var gparent := {}
	for r: int in islands: gparent[r] = r
	var gap2 := LOCK_GAP * LOCK_GAP
	for i in islands.size():
		var ri: int = islands[i]
		var ci: Vector3 = centre[ri]
		var cell: Vector3i = cell_of[i]
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var found: Variant = cells.get(cell + Vector3i(dx, dy, dz))
					if found == null: continue
					for j: int in (found as Array):
						if j <= i: continue
						var rj: int = islands[j]
						if ci.distance_squared_to(centre[rj]) > gap2: continue
						var gi := _group_root(gparent, ri)
						var gj := _group_root(gparent, rj)
						if gi != gj: gparent[gj] = gi
	var group := {}
	for r: int in islands: group[r] = _group_root(gparent, r)
	var names: Array = []
	var size := {}
	for r: int in islands:
		var g: int = group[r]
		if not size.has(g):
			names.append(g)
			size[g] = 0
		size[g] = int(size[g]) + int(counts[r])
	names.sort_custom(func(x: int, y: int) -> bool: return int(size[x]) > int(size[y]))
	if names.size() == 1:
		var only: Array = []
		for si in surfaces.size():
			var tris: PackedInt32Array = surfaces[si].tris
			if tris.is_empty(): continue
			var part: Dictionary = (surfaces[si] as Dictionary).duplicate()
			part.tris = tris
			only.append(part)
		return [only] if not only.is_empty() else []
	# Every triangle lands in its lock's buffer once, in its original order.
	var index_of := {}
	for gi in names.size(): index_of[names[gi]] = gi
	var lock_of := PackedInt32Array(); lock_of.resize(pos.size())
	for v in pos.size(): lock_of[v] = index_of[group[_root(parent, v)]]
	var buffers: Array = []
	for gi in names.size():
		var per_surface: Array = []
		for si in surfaces.size():
			var bucket: Array[int] = []
			per_surface.append(bucket)
		buffers.append(per_surface)
	# Hair meshes usually keep one lock's triangles contiguous: copy runs natively.
	var packed_buffers: Array = []
	for gi in names.size():
		var per_surface: Array = []
		for si in surfaces.size(): per_surface.append(PackedInt32Array())
		packed_buffers.append(per_surface)
	var use_runs := true
	for si in surfaces.size():
		var tris: PackedInt32Array = surfaces[si].tris
		var ids: PackedInt32Array = vid[si]
		var runs: Array[int] = []
		var run_gid := -1; var run_start := 0
		for t in range(0, tris.size(), 3):
			var gid: int = lock_of[ids[tris[t]]]
			if gid == run_gid: continue
			if run_gid >= 0:
				runs.append(run_gid); runs.append(run_start); runs.append(t)
				if runs.size() > 192:
					use_runs = false; break
			run_gid = gid; run_start = t
		if not use_runs: break
		if run_gid >= 0:
			runs.append(run_gid); runs.append(run_start); runs.append(tris.size())
		for ri in range(0, runs.size(), 3):
			var gid: int = runs[ri]
			var dst: PackedInt32Array = (packed_buffers[gid] as Array)[si]
			dst.append_array(tris.slice(runs[ri + 1], runs[ri + 2]))
			(packed_buffers[gid] as Array)[si] = dst
	if not use_runs:
		for si in surfaces.size():
			var tris: PackedInt32Array = surfaces[si].tris
			var ids: PackedInt32Array = vid[si]
			for t in range(0, tris.size(), 3):
				var i0 := tris[t]
				var bucket: Array[int] = buffers[lock_of[ids[i0]]][si]
				bucket.append(i0); bucket.append(tris[t + 1]); bucket.append(tris[t + 2])
	var out: Array = []
	for gi in names.size():
		var lock: Array = []
		for si in surfaces.size():
			var part_tris: PackedInt32Array
			if use_runs:
				part_tris = (packed_buffers[gi] as Array)[si]
			else:
				part_tris = PackedInt32Array(buffers[gi][si])
			if part_tris.is_empty(): continue
			var part: Dictionary = (surfaces[si] as Dictionary).duplicate()
			part.tris = part_tris
			lock.append(part)
		if not lock.is_empty(): out.append(lock)
	return out

## An accessory mesh as she stands now, in the space of `bone` (where a chain riding it lives):
## {mi, surfaces: [{arrays, material}] with positions/normals moved there, box (grown 1.5 cm)}.
func _accessory(rig: MeshInstance3D, sk: Skeleton3D, name: String, bone_name: String) -> Dictionary:
	var mi := rig.get_parent().find_child(name, true, false) as MeshInstance3D
	if mi == null or mi.mesh == null: return {}
	var ride_inv := sk.get_bone_global_pose(sk.find_bone(bone_name)).affine_inverse()
	var mats: Array[Transform3D] = []
	if mi.skin != null:
		for k in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(k)
			if bone < 0: bone = sk.find_bone(str(mi.skin.get_bind_name(k)))
			mats.append(ride_inv * (sk.get_bone_global_pose(bone) if bone >= 0 else Transform3D()) * mi.skin.get_bind_pose(k))
	var plain := ride_inv * (sk.global_transform.affine_inverse() * mi.global_transform)
	var surfaces: Array = []
	var box := AABB(); var first := true
	for si in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var per := b.size() / maxi(v.size(), 1)
		var moved := PackedVector3Array(); moved.resize(v.size())
		var nrm: Variant = a[Mesh.ARRAY_NORMAL]
		var nout := PackedVector3Array()
		if nrm is PackedVector3Array: nout.resize(v.size())
		for i in v.size():
			var m := plain
			if per > 0 and not mats.is_empty():
				m = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
				var tot := 0.0
				for k in per:
					var ww := w[i * per + k]
					if ww <= 0.0: continue
					var mk := mats[b[i * per + k]]
					m.basis.x += mk.basis.x * ww; m.basis.y += mk.basis.y * ww; m.basis.z += mk.basis.z * ww; m.origin += mk.origin * ww
					tot += ww
				if tot <= 0.0: m = plain
				else: m.basis.x /= tot; m.basis.y /= tot; m.basis.z /= tot; m.origin /= tot
			moved[i] = m * v[i]
			if not nout.is_empty(): nout[i] = (m.basis * (nrm as PackedVector3Array)[i]).normalized()
			if first: box = AABB(moved[i], Vector3.ZERO); first = false
			else: box = box.expand(moved[i])
		a[Mesh.ARRAY_VERTEX] = moved
		if not nout.is_empty(): a[Mesh.ARRAY_NORMAL] = nout
		a[Mesh.ARRAY_TANGENT] = null
		a[Mesh.ARRAY_BONES] = null; a[Mesh.ARRAY_WEIGHTS] = null
		surfaces.append({"arrays": a, "material": mi.get_active_material(si)})
	if first: return {}
	return {"mi": mi, "surfaces": surfaces, "box": box.grow(0.015)}


## The accessory onto the part's chain: each vertex skinned to the chain by where it lies along the
## chain's joints (nearest point on them), as the hair around it is. The game's copy is hidden
## while the chains are on (row.carried).
func _carry(row: Dictionary, part: Dictionary, acc: Dictionary) -> void:
	var joints: Array[Vector3] = part.joints
	var n := joints.size()
	var mesh := ArrayMesh.new()
	for surf: Dictionary in acc.surfaces:
		var a: Array = (surf.arrays as Array).duplicate()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b := PackedInt32Array(); b.resize(v.size() * 4); b.fill(0)
		var w := PackedFloat32Array(); w.resize(v.size() * 4); w.fill(0.0)
		for i in v.size():
			var best := INF; var along := 0.0
			for k in n - 1:
				var q := Geometry3D.get_closest_point_to_segment(v[i], joints[k], joints[k + 1])
				var d := q.distance_to(v[i])
				if d < best:
					best = d
					var seg := joints[k + 1].distance_to(joints[k])
					along = (float(k) + (q.distance_to(joints[k]) / seg if seg > 0.0001 else 0.0)) / float(n - 1)
			var x := clampf(along, 0.0, 1.0) * (n - 1) - 0.5
			var s0 := clampi(floori(x), 0, n - 2)
			var f := clampf(x - s0, 0.0, 1.0)
			b[i * 4] = s0; b[i * 4 + 1] = s0 + 1
			w[i * 4] = 1.0 - f; w[i * 4 + 1] = f
		a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = w
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, surf.material)
	var orig: MeshInstance3D = acc.mi
	var mi := MeshInstance3D.new()
	mi.name = "Carried_" + String(orig.name)
	_copy_instance(orig, mi)
	(part.chain as Node).add_child(mi)
	mi.mesh = mesh
	mi.skin = (part.mesh as MeshInstance3D).skin
	mi.skeleton = NodePath("..")
	mi.set_meta(OWN, true)
	if not row.has("carried"): row.carried = []
	(row.carried as Array).append(orig)


static func _touches(lock: Array, box: AABB, into_box := Transform3D.IDENTITY) -> bool:
	for surf: Dictionary in lock:
		var local: PackedVector3Array = surf.local
		for i in (surf.tris as PackedInt32Array):
			if box.has_point(into_box * local[i]): return true
	return false


static func _root(parent: PackedInt32Array, x: int) -> int:
	var r := x
	while parent[r] != r: r = parent[r]
	while parent[x] != r:
		var next := parent[x]
		parent[x] = r
		x = next
	return r


static func _group_root(parent: Dictionary, x: int) -> int:
	var r := x
	while int(parent[r]) != r: r = int(parent[r])
	while int(parent[x]) != r:
		var next := int(parent[x])
		parent[x] = r
		x = next
	return r


func _flags(per: int) -> int:
	return Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0


func _copy_instance(from: MeshInstance3D, to: MeshInstance3D) -> void:
	for property in ["layers", "cast_shadow", "gi_mode", "extra_cull_margin", "lod_bias", "transparency", "ignore_occlusion_culling"]:
		to.set(property, from.get(property))



static func _skin_range(start: int, end: int, b: PackedInt32Array, w: PackedFloat32Array, info: PackedVector3Array, pos: PackedVector3Array,
		s0s: PackedInt32Array, pfs: PackedFloat32Array, tmin: float, span: float, k_strips: int,
		st_root: Array[Vector3], st_far: Array[float], st_bones: Array[PackedInt32Array], n: int, first_bone: int) -> void:
		st_root: Array[Vector3], st_far: Array[float], st_bones: Array[PackedInt32Array], n: int, first_bone: int,
		st_firm := PackedFloat32Array(), head_y := 0.0) -> void:
	# st_firm (flowing strands): the share of each strand that rides her head. Hair over her crown never
	# hangs on a joint below that, however far it lies from the strand's root (it creased there).
	var firm := not st_firm.is_empty()
	var cached := not s0s.is_empty()
	for i in range(start, end):
		var j := i - start
		var s0 := 0; var f := 0.0
		if cached:
			s0 = s0s[i]; f = pfs[i]
		elif k_strips > 1:
			var t := (info[i].x - tmin) / span
			if t < 0.0: t = 0.0
			elif t > 1.0: t = 1.0
			var x := t * k_strips - 0.5
			s0 = floori(x)
			if s0 < 0: s0 = 0
			elif s0 > k_strips - 2: s0 = k_strips - 2
			f = x - s0
			if f < 0.0: f = 0.0
			elif f > 1.0: f = 1.0
		var s1 := mini(s0 + 1, k_strips - 1)
		if cached and f > 0.0 and f < 1.0 and not st_bones[s0].is_empty() and not st_bones[s1].is_empty():
			var p := pos[i]
			var al0 := clampf(p.distance_to(st_root[s0]) / st_far[s0], 0.0, 1.0)
			var high := smoothstep(0.12, 0.26, p.y - head_y) if firm else 0.0
			var al0 := clampf(p.distance_to(st_root[s0]) / st_far[s0], 0.0, 1.0)
			if high > 0.0: al0 = minf(al0, lerpf(1.0, st_firm[s0], high))
			var x0 := al0 * (n - 1) - 0.5
			var j00 := clampi(floori(x0), 0, n - 2)
			var fj0 := clampf(x0 - j00, 0.0, 1.0)
			var al1 := clampf(p.distance_to(st_root[s1]) / st_far[s1], 0.0, 1.0)
			if high > 0.0: al1 = minf(al1, lerpf(1.0, st_firm[s1], high))
			var x1 := al1 * (n - 1) - 0.5
			var j01 := clampi(floori(x1), 0, n - 2)
			var fj1 := clampf(x1 - j01, 0.0, 1.0)
			var sb0: PackedInt32Array = st_bones[s0]
			var sb1: PackedInt32Array = st_bones[s1]
			var wgt0 := 1.0 - f
			b[j * 4] = sb0[j00]; w[j * 4] = wgt0 * (1.0 - fj0)
			b[j * 4 + 1] = sb0[j00 + 1]; w[j * 4 + 1] = wgt0 * fj0
			b[j * 4 + 2] = sb1[j01]; w[j * 4 + 2] = f * (1.0 - fj1)
			b[j * 4 + 3] = sb1[j01 + 1]; w[j * 4 + 3] = f * fj1
			continue
		var slot := 0
		var tw := 0.0
		var wgt := 1.0 - f
		if wgt > 0.0 and not st_bones[s0].is_empty():
			var al := clampf(pos[i].distance_to(st_root[s0]) / st_far[s0], 0.0, 1.0)
			if firm: al = minf(al, lerpf(1.0, st_firm[s0], smoothstep(0.12, 0.26, pos[i].y - head_y)))
			var x := al * (n - 1) - 0.5
			var j0 := clampi(floori(x), 0, n - 2)
			var fj := clampf(x - j0, 0.0, 1.0)
			var sb: PackedInt32Array = st_bones[s0]
			b[j * 4] = sb[j0]; w[j * 4] = wgt * (1.0 - fj)
			b[j * 4 + 1] = sb[j0 + 1]; w[j * 4 + 1] = wgt * fj
			tw += wgt
			slot = 2
		if f > 0.0 and not st_bones[s1].is_empty():
			var al := clampf(pos[i].distance_to(st_root[s1]) / st_far[s1], 0.0, 1.0)
			if firm: al = minf(al, lerpf(1.0, st_firm[s1], smoothstep(0.12, 0.26, pos[i].y - head_y)))
			var x := al * (n - 1) - 0.5
			var j0 := clampi(floori(x), 0, n - 2)
			var fj := clampf(x - j0, 0.0, 1.0)
			var sb: PackedInt32Array = st_bones[s1]
			b[j * 4 + slot] = sb[j0]; w[j * 4 + slot] = f * (1.0 - fj)
			b[j * 4 + slot + 1] = sb[j0 + 1]; w[j * 4 + slot + 1] = f * fj
			tw += f
		if tw > 0.0:
			if absf(tw - 1.0) > 0.000001:
				for q in 4: w[j * 4 + q] /= tw
		else:
			w[j * 4] = 1.0; b[j * 4] = first_bone


static func _strip_joints_values(flat_pos: PackedVector3Array, flat_info: PackedVector3Array, mem: Array, n: int) -> Dictionary:
	var root := Vector3.ZERO; var rn := maxi(1, mem.size() / 10)
static func _strip_joints_values(flat_pos: PackedVector3Array, flat_info: PackedVector3Array, mem: Array, n: int, root_share := 10) -> Dictionary:
	var root := Vector3.ZERO; var rn := maxi(1, mem.size() / root_share)
	var keys: Array[int] = []
	keys.resize(mem.size())
	for j in mem.size():
		var fi: int = mem[j]
		keys[j] = (int(flat_info[fi].y * 1000000.0) << 24) | fi
	keys.sort()
	for j in rn: root += flat_pos[keys[j] & 0xFFFFFF]
	root /= float(rn)
	var dists := PackedFloat32Array(); dists.resize(mem.size())
	var far := 0.0
	for j in mem.size():
		var d: float = flat_pos[mem[j]].distance_to(root)
		dists[j] = d
		if d > far: far = d
	far = maxf(far, 0.01)
	var sums_j: Array[Vector3] = []
	var counts_j: Array[int] = []
	for j in n:
		sums_j.append(Vector3.ZERO); counts_j.append(0)
	for j in mem.size():
		var t := dists[j] / far
		if t < 0.0: t = 0.0
		elif t > 1.0: t = 1.0
		var kk := roundi(t * (n - 1))
		if kk < 0: kk = 0
		elif kk > n - 1: kk = n - 1
		sums_j[kk] += flat_pos[mem[j]]
		counts_j[kk] += 1
	var joints: Array[Vector3] = []
	var known: Array[int] = []
	for j in n:
		if counts_j[j] > 0:
			joints.append(sums_j[j] / float(counts_j[j]))
			known.append(j)
		else:
			joints.append(Vector3.INF)
	if not known.is_empty():
		for j in n:
			if joints[j].is_finite(): continue
			var lo := -1; var hi := -1
			for q: int in known:
				if q < j: lo = q
				elif hi < 0: hi = q
			if lo >= 0 and hi >= 0: joints[j] = joints[lo].lerp(joints[hi], float(j - lo) / float(hi - lo))
			else: joints[j] = joints[lo if lo >= 0 else hi]
		for j in range(1, n):
			var d := joints[j] - joints[j - 1]
			if d.length() < 0.002:
				var dir := (joints[j - 1] - joints[j - 2]).normalized() if j >= 2 and (joints[j - 1] - joints[j - 2]).length() > 0.0001 else Vector3.DOWN
				joints[j] = joints[j - 1] + dir * 0.002
	joints[0] = root
	for j in range(1, n):
		if joints[j].distance_to(joints[j - 1]) < 0.002:
			var back := joints[j - 1] - (joints[j - 2] if j >= 2 else root + Vector3.UP * 0.01)
			joints[j] = joints[j - 1] + back.normalized() * 0.002
	return {"root": root, "far": far, "joints": joints}


## The whole mane on strips rooted along her neck (0.2.3): one skeleton (under her hair skeleton,
## in its space) holding, per lock, a few strips by where along her neck crest its hair grows; each
## strip a chain from its roots outward ("along" = distance from the strip's root), its root riding
## the hair skeleton's mChest / mNeck / mHead blended by its place on the crest; the mesh skinned
## across the two nearest strips and the two nearest joints, so nothing tears between strips.
## mane_rig.gd moves it. Carried accessories (Applejack's tie) are skinned the same way.
const STRIP_EVERY := 0.10   # m of crest per strip (1 to 4 per lock)
func _strip_rig(row: Dictionary, rig: MeshInstance3D, sk: Skeleton3D, spec: Dictionary, locks: Array, carried: Dictionary) -> Dictionary:
	var n := int(spec.chain)   # joints per strip (a flowing strand has FLOW_JOINTS)
	var head_pose := sk.get_bone_global_pose(sk.find_bone(str(spec.bone)))
	var ids: Array[int] = []
	var spine: Array[Vector3] = []
	for nm: String in ["mChest", "mNeck", "mHead"]:
		var bone := sk.find_bone(nm)
		if bone < 0: return {}
		ids.append(bone); spine.append(sk.get_bone_global_pose(bone).origin)
	spine.append(sk.get_bone_global_pose(ids[2]) * Vector3(0, 0.25, 0))   # the top of her head (forelock)
	var seg_len: Array[float] = []; var total := 0.0
	for i in 3: seg_len.append(spine[i].distance_to(spine[i + 1])); total += seg_len[i]
	total = maxf(total, 0.001)
	var mskel := Skeleton3D.new()
	mskel.name = "LMTMane_" + str(spec.part)
	mskel.set_meta(OWN, true)
	sk.add_child(mskel)
	mskel.modifier_callback_mode_process = sk.modifier_callback_mode_process
	var skin := Skin.new()
	var strip_list: Array = []
	var mesh := ArrayMesh.new()
	var tris_total := 0
	# For _follow: up her neck (chest to head), the head bone's place on the crest, and how far
	# below her head the mane's lowest hair hangs.
	var up_axis := (spine[2] - spine[0]).normalized() if spine[2].distance_to(spine[0]) > 0.001 else Vector3.UP
	var t_head := (seg_len[0] + seg_len[1]) / total
	var mane_low := 0.0
	for lock0: Array in locks:
		for surf0: Dictionary in lock0:
			var l0: PackedVector3Array = surf0.local
			for i0 in (surf0.tris as PackedInt32Array): mane_low = minf(mane_low, (l0[i0] - spine[2]).dot(up_axis))
	for li in locks.size():
		var lock: Array = locks[li]
		if lock.is_empty(): continue
		# Its surfaces (and any accessory it carries) in hair-skeleton space, each compacted to the
		# vertices its triangles use (one buffer per lock surface).
		var surfs: Array = []
		for surf: Dictionary in lock:
			var local: PackedVector3Array = surf.local
			var tris: PackedInt32Array = surf.tris
			var used := PackedInt32Array()
			var remap := PackedInt32Array(); remap.resize(local.size()); remap.fill(-1)
			var ctris := PackedInt32Array(); ctris.resize(tris.size())
			for ti in tris.size():
				var oi := tris[ti]
				var ri := remap[oi]
				if ri < 0:
					ri = used.size(); remap[oi] = ri; used.append(oi)
				ctris[ti] = ri
			var pos := PackedVector3Array(); pos.resize(used.size())
			for j in used.size(): pos[j] = local[used[j]]
			surfs.append({"arrays": surf.arrays, "tris": ctris, "used": used, "material": surf.material, "pos": pos,
				"lnorm": surf.lnorm, "ltan": surf.ltan, "acc": false, "info": PackedVector3Array()})
		for acc: Dictionary in carried.get(li, []):
			for asurf: Dictionary in acc.surfaces:
				var a: Array = asurf.arrays
				var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ind: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if ind.is_empty():
					ind.resize(av.size())
					for i in av.size(): ind[i] = i
				var used := PackedInt32Array()
				var remap := PackedInt32Array(); remap.resize(av.size()); remap.fill(-1)
				for oi in ind:
					if remap[oi] >= 0: continue
					remap[oi] = used.size()
					used.append(oi)
				var ctris := PackedInt32Array(); ctris.resize(ind.size())
				for ti in ind.size(): ctris[ti] = remap[ind[ti]]
				var pos := PackedVector3Array(); pos.resize(used.size())
				for j in used.size(): pos[j] = head_pose * av[used[j]]
				surfs.append({"arrays": a, "tris": ctris, "used": used, "material": asurf.material, "pos": pos,
					"lnorm": PackedVector3Array(), "ltan": PackedFloat32Array(), "acc": true, "info": PackedVector3Array()})
			if not row.has("carried"): row.carried = []
			(row.carried as Array).append(acc.mi)
		# Where along the crest (0 chest .. 1 top of head) each vertex grows, and its distance from it.
		var tmin := INF; var tmax := -INF
		for sf: Dictionary in surfs:
			var p: PackedVector3Array = sf.pos
			var nverts := p.size()
			var info := PackedVector3Array(); info.resize(nverts)
			_crest_range(0, nverts, p, info, spine, seg_len, total)
			sf.info = info
			if not bool(sf.acc):
				for c: Vector3 in info:
					if c.x < tmin: tmin = c.x
					if c.x > tmax: tmax = c.x
		if not is_finite(tmin): continue
		# Where this lock sits on her head and how big it is, for the pony's per-part rules (2026-12-17).
		var linfo := _lock_info(surfs, sk, ids)
		var lrule := _lock_rule(spec, linfo)
		var k_strips := clampi(roundi((tmax - tmin) * total / STRIP_EVERY), 1, 4)
		# A flowing lock isn't cut across: strands from her crown (the top of the crest) to the tips,
		# side by side round her head (_sectors). Bows, buns and short or standing hair keep their springs.
		var flow := bool(spec.get("flow", true)) and float(linfo.height) > FLOW_LENGTH and float(linfo.low) < FLOW_BELOW \
			and not bool(lrule.keep) and is_equal_approx(float(lrule.stiff), 1.0)
		var one := spec.has("strands")
		n = FLOW_JOINTS if flow else int(spec.chain)
		if flow: k_strips = int(spec.strands) if one else _sectors(surfs, spine)
		var span := maxf(tmax - tmin, 0.0001)
		# Each strip's vertices (nearest strip), its root (the tenth nearest the crest line) and joints.
		var members: Array = []
		for k in k_strips:
			var bucket: Array[int] = []
			members.append(bucket)
		var flat_pos := PackedVector3Array()
		var flat_info := PackedVector3Array()
		var non_acc: Array[Dictionary] = []
		for sf: Dictionary in surfs:
			if not bool(sf.acc): non_acc.append(sf)
		if non_acc.size() == 1:
			flat_pos = non_acc[0].pos
			flat_info = non_acc[0].info
		elif non_acc.size() > 1:
			for sf: Dictionary in non_acc:
				flat_pos.append_array(sf.pos)
				flat_info.append_array(sf.info)
		var base := 0
		for si in surfs.size():
			var sf: Dictionary = surfs[si]
			if bool(sf.acc): continue
			if bool(sf.acc) and not sf.has("s0"): continue
			if sf.has("s0"):   # flowing: already placed (_sectors)
				if bool(sf.acc): continue
				var s0f: PackedInt32Array = sf.s0; var pff: PackedFloat32Array = sf.pf
				for i in s0f.size(): (members[mini(s0f[i] + (1 if pff[i] > 0.5 else 0), k_strips - 1)] as Array).append(base + i)
				base += s0f.size()
				continue
			var p: PackedVector3Array = sf.pos
			var info: PackedVector3Array = sf.info
			var s0s := PackedInt32Array(); s0s.resize(p.size())
			var pfs := PackedFloat32Array(); pfs.resize(p.size())
			for i in p.size():
				var c: Vector3 = info[i]
				var s0i := 0; var pf := 0.0
				if k_strips > 1:
					var tv := (c.x - tmin) / span
					if tv < 0.0: tv = 0.0
					elif tv > 1.0: tv = 1.0
					var x := tv * k_strips - 0.5
					s0i = floori(x)
					if s0i < 0: s0i = 0
					elif s0i > k_strips - 2: s0i = k_strips - 2
					pf = x - s0i
					if pf < 0.0: pf = 0.0
					elif pf > 1.0: pf = 1.0
				s0s[i] = s0i; pfs[i] = pf
				var nearest := s0i + (1 if pf > 0.5 else 0)
				(members[mini(nearest, k_strips - 1)] as Array).append(base + i)
			sf.s0 = s0s
			sf.pf = pfs
			base += p.size()
		var strips_here := []
		for k in k_strips:
			var mem: Array = members[k]
			var data: Variant = _strip_joints_values(flat_pos, flat_info, mem, n) if mem.size() >= 3 else null
			var from_crown := flat_info
			if flow:
				from_crown = PackedVector3Array(); from_crown.resize(flat_pos.size())
				for fi in flat_pos.size(): from_crown[fi] = Vector3(0, flat_pos[fi].distance_to(spine[3]), 0)
			var data: Variant = _strip_joints_values(flat_pos, from_crown, mem, n, 40 if flow else 10) if mem.size() >= 3 else null
			if data == null:
				strips_here.append(null); continue
			var root: Vector3 = data.root
			var far: float = data.far
			var joints: Array[Vector3] = data.joints
			var bones := PackedInt32Array()
			for j in n:
				var bone := mskel.add_bone("%s_%d_%d_%d" % [spec.part, li, k, j])
				if j > 0: mskel.set_bone_parent(bone, bone - 1)
				mskel.set_bone_rest(bone, Transform3D(Basis.IDENTITY, joints[j] - (joints[j - 1] if j > 0 else Vector3.ZERO)))
				var bi := skin.get_bind_count()
				skin.set_bind_count(bi + 1)
				skin.set_bind_name(bi, mskel.get_bone_name(bone))
				skin.set_bind_pose(bi, Transform3D(Basis.IDENTITY, joints[j]).affine_inverse())
				bones.append(bone)
			# Which of her chest / neck / head each joint rides (2026-12-29, user: "I'd rather manes
			# not crease"): by where the joint itself lies, not only the strip's root (_ride).
			var jb: Array = []; var jrest: Array[Transform3D] = []; var twist := false
			for j in n:
				var jt := _ride(joints[j], spine, seg_len, total, up_axis, mane_low, t_head, FLOW_LOW if flow else 0.0)
				var jbl := _crest_bones(jt, ids, seg_len, total)
				var a0 := sk.get_bone_global_pose(int(jbl[0])); var a1 := sk.get_bone_global_pose(int(jbl[1]))
				var jblend := a0.interpolate_with(a1, float(jbl[2])) if int(jbl[0]) != int(jbl[1]) else a0
				jb.append(jbl); jrest.append(jblend.affine_inverse() * Transform3D(Basis.IDENTITY, joints[j]))
				if j > 0 and (int(jbl[0]) != int(jb[0][0]) or int(jbl[1]) != int(jb[0][1]) or absf(float(jbl[2]) - float(jb[0][2])) > 0.02): twist = true
			var bl: Array = jb[0]
			var t0 := sk.get_bone_global_pose(int(bl[0])); var t1 := sk.get_bone_global_pose(int(bl[1]))
			var blend := t0.interpolate_with(t1, float(bl[2])) if int(bl[0]) != int(bl[1]) else t0
			var offsets: Array[Vector3] = []; var dirs: Array[Vector3] = []
			for j in n: offsets.append(joints[j] - (joints[j - 1] if j > 0 else joints[0]))
			for j in n:
				var dvec := (joints[j + 1] - joints[j]) if j < n - 1 else (joints[j] - joints[j - 1])
				dirs.append(dvec.normalized() if dvec.length() > 0.0001 else Vector3.DOWN)
			var strip := {"bones": bones, "b0": int(bl[0]), "b1": int(bl[1]), "f": float(bl[2]), "rest_root": Transform3D(Basis.IDENTITY, root),
				"build_inv": blend.affine_inverse(), "offsets": offsets, "dirs": dirs, "root": root, "far": far, "joints": joints,
				"lock": li, "info": linfo, "keep": bool(lrule.keep), "stiff": float(lrule.stiff), "limit": float(lrule.limit), "push": float(lrule.push),
				"jh": joints.map(func(j: Vector3) -> Vector3: return head_pose.affine_inverse() * j), "hold": 0,
				"jb": jb, "jrest": jrest, "twist": twist, "flow": flow}
			if flow:
				# How far each joint lies from her neck and her barrel as modelled: it never comes nearer.
				var pel := sk.find_bone("mPelvis"); var clear: Array[Vector3] = []
				for j in n:
					var dn := Geometry3D.get_closest_point_to_segment(joints[j], spine[0], spine[2]).distance_to(joints[j])
					var db := Geometry3D.get_closest_point_to_segment(joints[j], sk.get_bone_global_pose(pel).origin, spine[0]).distance_to(joints[j]) if pel >= 0 else 0.0
					clear.append(Vector3(minf(dn, FLOW_NECK), minf(db, FLOW_BARREL), minf((head_pose * FLOW_SKULL_AT).distance_to(joints[j]), FLOW_SKULL)))
				strip.clear = clear; strip.pelvis = pel; strip.chest = ids[0]; strip.head = ids[2]; strip.skull = FLOW_SKULL_AT
				if not one:
					# How bulky it is (mean distance of its hair from the strand): a thick poof bends less.
					var bulk := 0.0; var every := maxi(1, mem.size() / 400); var counted := 0
					for mi0 in range(0, mem.size(), every):
						var hp := flat_pos[mem[mi0]]; var near := INF
						for q in n - 1: near = minf(near, Geometry3D.get_closest_point_to_segment(hp, joints[q], joints[q + 1]).distance_to(hp))
						bulk += near; counted += 1
					strip.bulk = bulk / maxi(counted, 1) if bool(spec.get("bulky", true)) else 0.0
					_loosen(strip, joints, spine, head_pose * FLOW_SKULL_AT, float(lrule.limit))
			# Short strands (spikes, a fringe, curls) keep their shape: stiffer (spec "short", m of hair).
			if spec.has("short") and far < float(spec.short): strip.stiff = maxf(float(strip.stiff), float(spec.get("short_stiff", 2.5)))
			strips_here.append(strip)
			strip_list.append(strip)
		# A strip with (almost) no hair of its own borrows its neighbour's chain.
		for k in k_strips:
			if strips_here[k] != null: continue
			for dk in range(1, k_strips):
				if k - dk >= 0 and strips_here[k - dk] != null: strips_here[k] = strips_here[k - dk]; break
				if k + dk < k_strips and strips_here[k + dk] != null: strips_here[k] = strips_here[k + dk]; break
		if strips_here.all(func(x): return x == null): continue
		var first_strip: Dictionary = strips_here.filter(func(x): return x != null)[0]
		var first: PackedInt32Array = first_strip.bones
		var st_root: Array[Vector3] = []
		var st_far: Array[float] = []
		var st_bones: Array[PackedInt32Array] = []
		var st_firm := PackedFloat32Array()
		if flow and not one:
			for k in k_strips: st_firm.append(float(strips_here[k].firm) if strips_here[k] != null else 0.0)
		for k in k_strips:
			var st: Variant = strips_here[k]
			if st == null:
				st_root.append(Vector3.ZERO); st_far.append(0.0); st_bones.append(PackedInt32Array())
			else:
				st_root.append(st.root); st_far.append(float(st.far)); st_bones.append(st.bones)
		# Skin every vertex across its two nearest strips and, in each, its two nearest joints.
		for si in surfs.size():
			var sf: Dictionary = surfs[si]
			var count := (sf.pos as PackedVector3Array).size()
			var b := PackedInt32Array(); b.resize(count * 4); b.fill(first[0])
			var w := PackedFloat32Array(); w.resize(count * 4); w.fill(0.0)
			var info: PackedVector3Array = sf.info
			var pos: PackedVector3Array = sf.pos
			var s0s: PackedInt32Array = sf.get("s0", PackedInt32Array())
			var pfs: PackedFloat32Array = sf.get("pf", PackedFloat32Array())
			_skin_range(0, count, b, w, info, pos, s0s, pfs, tmin, span, k_strips, st_root, st_far, st_bones, n, first[0])
			_skin_range(0, count, b, w, info, pos, s0s, pfs, tmin, span, k_strips, st_root, st_far, st_bones, n, first[0], st_firm, spine[2].y)
			var src: Array = sf.arrays
			var used: PackedInt32Array = sf.used
			var orig_count := (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = pos
			if not bool(sf.acc):
				var ln: PackedVector3Array = sf.lnorm
				if not ln.is_empty():
					var nout := PackedVector3Array(); nout.resize(count)
					for i in count: nout[i] = ln[used[i]]
					a[Mesh.ARRAY_NORMAL] = nout
				var lt: PackedFloat32Array = sf.ltan
				if not lt.is_empty():
					var tout := PackedFloat32Array(); tout.resize(count * 4)
					for i in count:
						var oi: int = used[i]
						tout[i * 4] = lt[oi * 4]; tout[i * 4 + 1] = lt[oi * 4 + 1]; tout[i * 4 + 2] = lt[oi * 4 + 2]; tout[i * 4 + 3] = lt[oi * 4 + 3]
					a[Mesh.ARRAY_TANGENT] = tout
			else:
				var nrm: Variant = src[Mesh.ARRAY_NORMAL]
				if nrm is PackedVector3Array:
					var nout := PackedVector3Array(); nout.resize(count)
					var nin := nrm as PackedVector3Array
					for i in count: nout[i] = (head_pose.basis * nin[used[i]]).normalized()
					a[Mesh.ARRAY_NORMAL] = nout
				if src[Mesh.ARRAY_TANGENT] != null:
					var tout: Variant = _compact_attr(src[Mesh.ARRAY_TANGENT], used, orig_count)
					if tout != null: a[Mesh.ARRAY_TANGENT] = tout
			for at in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
				if at < src.size() and src[at] != null:
					var packed_attr: Variant = _compact_attr(src[at], used, orig_count)
					if packed_attr != null: a[at] = packed_attr
			a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = w
			a[Mesh.ARRAY_INDEX] = sf.tris
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(mesh.get_surface_count() - 1, sf.material)
			if not bool(sf.acc): tris_total += (sf.tris as PackedInt32Array).size() / 3
	if strip_list.is_empty():
		mskel.queue_free(); return {}
	mskel.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.name = "Hair"
	_copy_instance(rig, mi)
	mskel.add_child(mi)
	mi.mesh = mesh
	mi.skin = skin
	mi.skeleton = NodePath("..")
	mi.set_meta(OWN, true)
	var mover: SkeletonModifier3D = MANE_RIG.new()
	mover.name = "ManeRig"
	mskel.add_child(mover)
	mover.call("setup", sk, strip_list)
	mskel.visible = false
	return {"part": str(spec.part), "spec": spec.duplicate(), "attach": mskel, "chain": mskel, "spring": mover, "rig": mover, "mesh": mi, "shape": null, "tris": tris_total, "joints": [], "strips": strip_list.size()}


## Copies a per-vertex mesh attribute to the compact buffers (stride inferred for packed floats).
static func _compact_attr(arr: Variant, used: PackedInt32Array, orig_count: int) -> Variant:
	var count := used.size()
	if arr is PackedVector2Array:
		var src := arr as PackedVector2Array
		var out := PackedVector2Array(); out.resize(count)
		for i in count: out[i] = src[used[i]]
		return out
	if arr is PackedColorArray:
		var src := arr as PackedColorArray
		var out := PackedColorArray(); out.resize(count)
		for i in count: out[i] = src[used[i]]
		return out
	if arr is PackedFloat32Array:
		var src := arr as PackedFloat32Array
		var stride := src.size() / maxi(orig_count, 1)
		var out := PackedFloat32Array(); out.resize(count * stride)
		for i in count:
			var oi := used[i]
			for k in stride: out[i * stride + k] = src[oi * stride + k]
		return out
	return null

## A lock's place and size (hair-skeleton space, metres): centre above her head bone ("up"), in front
## of it ("front"), to the side ("side"); its height, its size (box diagonal), triangles, materials.
static func _lock_info(surfs: Array, sk: Skeleton3D, ids: Array[int]) -> Dictionary:
	var head := sk.get_bone_global_pose(ids[2]).origin
	var chest := sk.get_bone_global_pose(ids[0]).origin
	var fwd := signf(head.z - chest.z) if absf(head.z - chest.z) > 0.001 else 1.0
	var c := Vector3.ZERO; var n := 0; var lo := Vector3(INF, INF, INF); var hi := -lo
	var tris := 0; var mats := []
	for sf: Dictionary in surfs:
		if bool(sf.acc): continue
		var pos: PackedVector3Array = sf.pos
		for p: Vector3 in pos: c += p; n += 1; lo = lo.min(p); hi = hi.max(p)
		tris += (sf.tris as PackedInt32Array).size() / 3
		var m: Material = sf.material
		if m != null: mats.append(m.resource_name.to_lower())
	if n == 0: return {"up": 0.0, "front": 0.0, "side": 0.0, "height": 0.0, "low": 0.0, "size": 0.0, "tris": 0, "mats": mats}
	c /= float(n)
	return {"up": c.y - head.y, "front": (c.z - head.z) * fwd, "side": c.x - head.x, "height": hi.y - lo.y, "low": lo.y - head.y,
		"size": (hi - lo).length(), "tris": tris, "mats": mats}


## The pony's rule for one lock (spec "pieces": the first whose "pick" all match). A pick may hold
## up_min/up_max, front_min/front_max, size_min/size_max, tris_min/tris_max (lock info), and
## "material" (part of a material's name) or "material_is" (a material's whole name). A rule: "keep" (stays put on her head: a bun, a hat), or
## scales "stiffness", "limit" (how far it may bend), "push" (how hard her moves swing it).
## Spec "limit"/"push" scale every lock.
static func _lock_rule(spec: Dictionary, info: Dictionary) -> Dictionary:
	var out := {"keep": false, "stiff": 1.0, "limit": float(spec.get("limit", 1.0)), "push": float(spec.get("push", 1.0))}
	for rule: Dictionary in spec.get("pieces", []):
		var pick: Dictionary = rule.get("pick", {})
		var ok := true
		for key in ["up", "front", "size", "tris", "side"]:
			if pick.has(key + "_min") and float(info[key]) < float(pick[key + "_min"]): ok = false
			if pick.has(key + "_max") and float(info[key]) > float(pick[key + "_max"]): ok = false
		if pick.has("material"):
			var hit := false
			for m: String in info.mats: if m.contains(str(pick.material).to_lower()): hit = true
			ok = ok and hit
		if pick.has("material_is"):
			ok = ok and (str(pick.material_is).to_lower() in info.mats)
		if not ok: continue
		out.keep = bool(rule.get("keep", false))
		out.stiff = float(rule.get("stiffness", 1.0))
		out.limit = float(out.limit) * float(rule.get("limit", 1.0))
		out.push = float(out.push) * float(rule.get("push", 1.0))
		break
	return out


## Where on her neck crest (0 chest .. 1 top of head) a point of hair rides. Hair lying on her neck
## or head rides the crest beside it (her neck turns under it). Hair hanging away from her neck (a
## long curtain mane: Fluttershy) used to do the same, so a head turn was all taken up in the short
## band beside her neck bones: a crease, the hair above it turning with her head and the hair below
## it staying on her chest. Away from the crest it now rides by its height instead: with her head at
## head height, less and less down to the mane's lowest hair, which stays with her chest: the turn
## is spread along the whole length of the hair.
## _crest: a stretch of the crest shares a point's place when it is within this share of the nearest one's distance.
const CREST_BAND := 2.0
## Flowing locks: longer than this (m, top to bottom) and hanging lower than this below her head bone;
## joints per strand; how far up the crest the lowest hair rides (0 her chest, 1 her head); her
## neck's and barrel's reach that they keep out of (m).
const FLOW_LENGTH := 0.28
const FLOW_BELOW := -0.04
const FLOW_JOINTS := 9
const FLOW_LOW := 0.5
const FLOW_NECK := 0.15
const FLOW_BARREL := 0.23
const FLOW_SKULL := 0.19
const FLOW_SKULL_AT := Vector3(0, 0.17, 0)   # the middle of her head, from her head bone
const FOLLOW_NEAR := 0.07   # m from the crest line: on her neck (as before)
const FOLLOW_FAR := 0.16    # m: hanging free (by height)
## Places a flowing lock's hair on strands side by side round her head, and returns how many (1 to 4,
## about one per FLOW_SECTOR degrees of hair). Many manes are one piece from the forelock over the crown
## to the back: each part gets a strand down its own middle. The round is cut open where there is least hair.
const FLOW_SECTOR := 70.0
static func _sectors(surfs: Array, spine: Array[Vector3]) -> int:
	const BINS := 36
	var mid := Vector2(spine[2].x, spine[3].z)
	var fwd := signf(spine[2].z - spine[0].z) if absf(spine[2].z - spine[0].z) > 0.001 else 1.0
	var bins := PackedFloat32Array(); bins.resize(BINS); var sum := 0.0
	for sf: Dictionary in surfs:
		if bool(sf.acc): continue
		for p: Vector3 in (sf.pos as PackedVector3Array):
			var q := Vector2(p.x - mid.x, (p.z - mid.y) * fwd)
			var w := maxf(q.length() - 0.05, 0.0)   # over her crown the angle means nothing
			bins[clampi(floori((atan2(q.x, q.y) / TAU + 0.5) * BINS), 0, BINS - 1)] += w; sum += w
	var k := 1; var cut := 0; var lo := 0.0; var hi := 1.0
	if sum > 0.0:
		# The emptiest stretch (three bins wide), then from there round to where it began.
		var least := INF; var thin := sum * 0.004
		var run := 0; var best_run := 0
		for i in BINS * 2:
			if bins[i % BINS] < thin:
				run += 1
				if run > best_run and run <= BINS: best_run = run; cut = (i - run / 2) % BINS
			else: run = 0
		if best_run == 0:
			for i in BINS:
				var three := bins[(i + BINS - 1) % BINS] + bins[i] + bins[(i + 1) % BINS]
				if three < least: least = three; cut = i
		var acc := 0.0; var from := -1; var to := BINS
		for i in BINS:
			acc += bins[(cut + i) % BINS]
			if from < 0 and acc > sum * 0.02: from = i
			if acc < sum * 0.98: to = i + 2
		lo = float(from) / BINS; hi = minf(float(to) / BINS, 1.0)
		k = clampi(roundi((hi - lo) * 360.0 / FLOW_SECTOR), 1, 4)
	for sf: Dictionary in surfs:
		var pos: PackedVector3Array = sf.pos
		var s0 := PackedInt32Array(); s0.resize(pos.size())
		var pf := PackedFloat32Array(); pf.resize(pos.size())
		if k > 1:
			for i in pos.size():
				var q := Vector2(pos[i].x - mid.x, (pos[i].z - mid.y) * fwd)
				var u := fposmod(atan2(q.x, q.y) / TAU + 0.5 - float(cut) / BINS, 1.0)
				var x := clampf((u - lo) / maxf(hi - lo, 0.001), 0.0, 1.0) * k - 0.5
				s0[i] = clampi(floori(x), 0, k - 2)
				pf[i] = clampf(x - s0[i], 0.0, 1.0)
		sf.s0 = s0; sf.pf = pf
	return k


## How freely each stretch of a strand moves: not where it lies on her head, more and more once it
## hangs clear ("loose"). "air" (how much it streams) is less for short hair and for a forelock,
## which would blow through her face; "quick" makes short hair answer faster; "side" is the side it
## hangs on (0: down the middle of her back).
const FLOW_ON_HEAD := 0.21
const FLOW_BULK := 0.65
static func _loosen(strip: Dictionary, joints: Array[Vector3], spine: Array[Vector3], skull: Vector3, limit: float) -> void:
	var fwd := signf(spine[2].z - spine[0].z) if absf(spine[2].z - spine[0].z) > 0.001 else 1.0
	var arc := PackedFloat32Array([0.0])
	for j in range(1, joints.size()): arc.append(arc[j - 1] + joints[j].distance_to(joints[j - 1]))
	var from := 0.06
	for j in joints.size():
		if joints[j].distance_to(skull) < FLOW_ON_HEAD and joints[j].y > spine[2].y: from = maxf(from, arc[j])
	var hang := maxf(arc[arc.size() - 1] - from, 0.0)
	var loose := PackedFloat32Array(); var front := 0.0; var side := 0.0; var total := 0.0
	for j in range(1, joints.size()):
		# Hair standing up from her crown (a poof, the foot of a ponytail) rides her head whole.
		var free := smoothstep(0.0, 0.25, arc[j] - from) * (1.0 - smoothstep(0.02, 0.26, joints[j].y - spine[2].y))
		loose.append(free)
		front += (joints[j].z - spine[2].z) * fwd * free; side += (joints[j].x - spine[2].x) * free; total += free
	if total > 0.0: front /= total; side /= total
	strip.loose = loose
	var firm := 0
	while firm < loose.size() - 1 and loose[firm] < 0.02: firm += 1
	strip.firm = float(firm) / loose.size()
	strip.air = lerpf(0.5, 1.0, smoothstep(0.12, 0.5, hang)) * (1.0 - 0.7 * smoothstep(0.02, 0.14, front)) * limit
	var thick := smoothstep(0.045, 0.085, float(strip.get("bulk", 0.0)))
	strip.air = float(strip.air) * (1.0 - FLOW_BULK * thick); strip.give = 1.0 - FLOW_BULK * thick
	strip.quick = lerpf(1.6, 1.0, smoothstep(0.15, 0.6, hang))
	strip.side = side
	# Kept off her barrel sideways only where it hangs well out on its own side; else straight out.
	var beside := PackedByteArray()
	for j in joints.size():
		var off := joints[j].x - spine[2].x
		beside.append(1 if off * side > 0.0 and absf(off) > 0.6 * float((strip.clear as Array)[j].y) else 0)
	strip.beside = beside


static func _ride(p: Vector3, spine: Array[Vector3], seg_len: Array[float], total: float, up_axis: Vector3, mane_low: float, t_head: float, low := 0.0) -> float:
	var c := _crest(p, spine, seg_len, total)
	var h := (p - spine[2]).dot(up_axis)   # below her head bone: negative
	if h >= 0.0 or mane_low > -0.05: return c.x
	var wide := t_head * lerpf(1.0, low, clampf(h / mane_low, 0.0, 1.0))
	# Only ever further up her neck than the crest beside it: hair that grows on her head stays her head's.
	return maxf(c.x, lerpf(c.x, wide, smoothstep(FOLLOW_NEAR, FOLLOW_FAR, c.y)))


## Where along her neck crest a point grows: Vector3(t 0 chest .. 1 top of head, distance, 0).
static func _crest(p: Vector3, spine: Array[Vector3], seg_len: Array[float], total: float) -> Vector3:
	# Not simply the nearest point: on the inside of the crest's bend (beside her withers) the nearest
	# point jumps from one stretch of the crest to another between two neighbouring hairs, which put
	# them on different strips and tore a crease there when her head turned (2026-12-29). A stretch
	# nearly as near as the nearest (within CREST_BAND of its distance) shares the place, so it
	# changes smoothly there and is the nearest point's everywhere else.
	var d0 := 0.0; var d1 := 0.0; var d2 := 0.0; var a0 := 0.0; var a1 := 0.0; var a2 := 0.0
	var acc := 0.0
	for i in 3:
		var q := Geometry3D.get_closest_point_to_segment(p, spine[i], spine[i + 1])
		var d := q.distance_to(p); var at := acc + q.distance_to(spine[i])
		if i == 0: d0 = d; a0 = at
		elif i == 1: d1 = d; a1 = at
		else: d2 = d; a2 = at
		acc += seg_len[i]
	var best := minf(d0, minf(d1, d2))
	var band := best * CREST_BAND + 0.005
	var w0 := maxf(0.0, 1.0 - (d0 - best) / band); var w1 := maxf(0.0, 1.0 - (d1 - best) / band); var w2 := maxf(0.0, 1.0 - (d2 - best) / band)
	w0 *= w0; w1 *= w1; w2 *= w2
	return Vector3((w0 * a0 + w1 * a1 + w2 * a2) / (w0 + w1 + w2) / total, best, 0.0)


## The hair bones to blend for a place on the crest: [bone a, bone b, share of b].
static func _crest_bones(t: float, ids: Array[int], seg_len: Array[float], total: float) -> Array:
	var x := t * total
	if x <= seg_len[0]: return [ids[0], ids[1], x / maxf(seg_len[0], 0.0001)]
	x -= seg_len[0]
	if x <= seg_len[1]: return [ids[1], ids[2], x / maxf(seg_len[1], 0.0001)]
	return [ids[2], ids[2], 0.0]


## A crest place among k strips: Vector2(first strip, share of the next).
static func _strip_place(t: float, tmin: float, span: float, k: int) -> Vector2:
	if k == 1: return Vector2(0, 0)
	var x := clampf((t - tmin) / span, 0.0, 1.0) * k - 0.5
	var s0 := clampi(floori(x), 0, k - 2)
	return Vector2(s0, clampf(x - s0, 0.0, 1.0))

## One piece on its chain: joints down its middle, the piece re-skinned to them, a spring.
func _chain(row: Dictionary, rig: MeshInstance3D, sk: Skeleton3D, spec: Dictionary, bind: Transform3D, surfaces: Array) -> Dictionary:
	var n := int(spec.chain)
	# The piece's vertices (used ones), in the bone's space (its bind pose), and how far along each lies.
	var used_at: Array = []
	var surface_ids: Array = []
	var points: Array[Vector3] = []
	var raw: Array[Vector3] = []   # mesh space, for "down"
	for surf: Dictionary in surfaces:
		var verts: PackedVector3Array = surf.arrays[Mesh.ARRAY_VERTEX]
		var local: PackedVector3Array = surf.local
		var map := PackedInt32Array(); map.resize(verts.size()); map.fill(-1)
		var ids := PackedInt32Array()
		for i in (surf.tris as PackedInt32Array):
			if map[i] >= 0: continue
			map[i] = points.size()
			ids.append(i)
			points.append(local[i])
			raw.append(verts[i])
		used_at.append(map)
		surface_ids.append(ids)
	if points.size() < 3: return {}
	var along := _alongs(points, raw, str(spec.axis))
	if str(spec.axis) == "down":
		var top := -INF; var bottom := INF
		for q: Vector3 in raw: top = maxf(top, q.y); bottom = minf(bottom, q.y)
		if top - bottom < SHORT_LOCK: spec.stiffness = float(spec.stiffness) * SHORT_STIFF
	var joints := _joints(points, along, n)
	var tris_total := 0
	var pmesh := ArrayMesh.new()
	for si in surfaces.size():
		var surf: Dictionary = surfaces[si]
		var arrays: Array = (surf.arrays as Array).duplicate()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		# (Vertices outside the piece keep zeros: no triangle of this mesh uses them.)
		arrays[Mesh.ARRAY_VERTEX] = surf.local
		if not (surf.lnorm as PackedVector3Array).is_empty(): arrays[Mesh.ARRAY_NORMAL] = surf.lnorm
		if not (surf.ltan as PackedFloat32Array).is_empty(): arrays[Mesh.ARRAY_TANGENT] = surf.ltan
		# Skinned to the chain by how far along it lies: each stretch to the joint above it,
		# blended into the next across each joint. Vertices not in the piece: joint 0.
		var b := PackedInt32Array(); b.resize(verts.size() * 4); b.fill(0)
		var w := PackedFloat32Array(); w.resize(verts.size() * 4); w.fill(0.0)
		for i in verts.size(): w[i * 4] = 1.0
		var map: PackedInt32Array = used_at[si]
		for i: int in (surface_ids[si] as PackedInt32Array):
			var at: int = map[i]
			var v := clampf(along[at], 0.0, 1.0) * (n - 1) - 0.5
			var s := clampi(floori(v), 0, n - 2)
			var f := clampf(v - s, 0.0, 1.0)
			b[i * 4] = s; b[i * 4 + 1] = s + 1
			w[i * 4] = 1.0 - f; w[i * 4 + 1] = f
			w[i * 4 + 2] = 0.0; w[i * 4 + 3] = 0.0
		arrays[Mesh.ARRAY_BONES] = b
		arrays[Mesh.ARRAY_WEIGHTS] = w
		arrays[Mesh.ARRAY_INDEX] = surf.tris
		pmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		pmesh.surface_set_material(pmesh.get_surface_count() - 1, surf.material)
		tris_total += (surf.tris as PackedInt32Array).size() / 3
	# Its skeleton rides the bone.
	# Its skeleton rides the bone: the hair skeleton's, or (manes) the same-named bone of her real
	# head skeleton, with the fixed offset between the two taken now (the game copies the head's
	# bones onto the hair skeleton with that offset every tick).
	var ride_sk := sk
	var offset := Transform3D.IDENTITY
	if str(spec.get("ride", "")) == "head":
		var head: Variant = (row.pony as Node).get("head")
		var hs: Variant = (head as Object).get("skeleton") if head is Object else null
		if hs is Skeleton3D and (hs as Skeleton3D).find_bone(str(spec.bone)) >= 0:
			var hsk := hs as Skeleton3D
			var hair_bone := hsk.global_transform * hsk.get_bone_global_pose(hsk.find_bone(str(spec.bone)))
			var mine := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(str(spec.bone)))
			offset = hair_bone.affine_inverse() * mine
			ride_sk = hsk
	var attach := BoneAttachment3D.new()
	attach.name = "LMTChain_" + str(spec.part)
	attach.bone_name = str(spec.bone)
	attach.set_meta(OWN, true)
	ride_sk.add_child(attach)
	var holder := Node3D.new()
	holder.name = "Offset"
	attach.add_child(holder)
	holder.transform = offset
	var chain := Skeleton3D.new()
	chain.name = "Chain"
	# (Left on the default, idle, as Anon's are: the springs step every drawn frame, smooth at any
	# frame rate, rather than in the game's physics ticks.)
	holder.add_child(chain)
	for k in n:
		var bone := chain.add_bone("%s_%d" % [spec.part, k])
		if k > 0: chain.set_bone_parent(bone, bone - 1)
		var parent_at := joints[k - 1] if k > 0 else Vector3.ZERO
		chain.set_bone_rest(bone, Transform3D(Basis.IDENTITY, joints[k] - parent_at))
	chain.reset_bone_poses()
	var skin := Skin.new()
	skin.set_bind_count(n)
	for k in n:
		skin.set_bind_name(k, "%s_%d" % [spec.part, k])
		skin.set_bind_pose(k, Transform3D(Basis.IDENTITY, joints[k]).affine_inverse())
	var mi := MeshInstance3D.new()
	mi.name = "Hair"
	_copy_instance(rig, mi)
	chain.add_child(mi)
	mi.mesh = pmesh
	mi.skin = skin
	mi.skeleton = NodePath("..")
	mi.set_meta(OWN, true)
	var shape: Node = null
	if bool(spec.get("tip", false)):
		shape = TipShape.new()
		shape.name = "TipShape"
		shape.set("straight", _straighteners(joints))
		chain.add_child(shape)
	var spring := SpringBoneSimulator3D.new()
	spring.name = "Spring"
	chain.add_child(spring)
	spring.set_setting_count(1)
	spring.set_root_bone_name(0, "%s_1" % spec.part)
	spring.set_end_bone_name(0, "%s_%d" % [spec.part, n - 1])
	spring.set_drag(0, float(spec.drag))
	spring.set_radius(0, JOINT_RADIUS)
	spring.set_enable_all_child_collisions(0, false)
	var limit := SwingLimit.new()
	limit.name = "SwingLimit"
	chain.add_child(limit)
	attach.visible = false
	return {"part": str(spec.part), "spec": spec, "attach": attach, "chain": chain, "spring": spring, "mesh": mi, "shape": shape, "tris": tris_total, "joints": joints}


## 0 at the root, 1 at the tip: "down" by height in the mesh (top of the piece to its bottom);
## "out" by distance from the bone it rides.
static func _alongs(points: Array[Vector3], raw: Array[Vector3], axis: String) -> PackedFloat32Array:
	var along := PackedFloat32Array(); along.resize(points.size())
	if axis == "down":
		var top := -INF; var bottom := INF
		for p: Vector3 in raw: top = maxf(top, p.y); bottom = minf(bottom, p.y)
		for i in raw.size(): along[i] = (top - raw[i].y) / maxf(0.001, top - bottom)
		return along
	var near := INF; var far := -INF
	for p: Vector3 in points: near = minf(near, p.length()); far = maxf(far, p.length())
	for i in points.size(): along[i] = (points[i].length() - near) / maxf(0.001, far - near)
	return along


## n joints down the middle of the piece: the centre of the vertices in each slice along it.
static func _joints(points: Array[Vector3], along: PackedFloat32Array, n: int) -> Array[Vector3]:
	var sums: Array[Vector3] = []; var counts: Array[int] = []
	for k in n: sums.append(Vector3.ZERO); counts.append(0)
	for i in points.size():
		var k := clampi(int(round(clampf(along[i], 0.0, 1.0) * (n - 1))), 0, n - 1)
		sums[k] += points[i]; counts[k] += 1
	var joints: Array[Vector3] = []
	var known: Array[int] = []
	for k in n:
		joints.append(sums[k] / float(counts[k]) if counts[k] > 0 else Vector3.INF)
		if counts[k] > 0: known.append(k)
	if known.is_empty(): return joints
	# Empty slices (a short lock): between their neighbours, or held past the ends.
	for k in n:
		if joints[k].is_finite(): continue
		var lo := -1; var hi := -1
		for q: int in known:
			if q < k: lo = q
			elif hi < 0: hi = q
		if lo >= 0 and hi >= 0: joints[k] = joints[lo].lerp(joints[hi], float(k - lo) / float(hi - lo))
		else: joints[k] = joints[lo if lo >= 0 else hi]
	# No zero-length stretch (the spring needs a direction): at least 2 mm apart, carried on downward.
	for k in range(1, n):
		var d := joints[k] - joints[k - 1]
		if d.length() < 0.002:
			var dir := (joints[k - 1] - joints[k - 2]).normalized() if k >= 2 and (joints[k - 1] - joints[k - 2]).length() > 0.0001 else Vector3.DOWN
			joints[k] = joints[k - 1] + dir * 0.002
	return joints


## Per joint: the turn that lines its segment up with the one above it (the piece evened out).
static func _straighteners(joints: Array[Vector3]) -> Array:
	var out: Array = [Quaternion.IDENTITY]
	for k in range(1, joints.size()):
		if k + 1 >= joints.size(): out.append(Quaternion.IDENTITY); continue
		var a := (joints[k + 1] - joints[k]).normalized()
		var b := (joints[k] - joints[k - 1]).normalized()
		out.append(Quaternion(a, b) if a.is_normalized() and b.is_normalized() and a.dot(b) > -0.999 else Quaternion.IDENTITY)
	return out


# ---------------------------------------------------------------- collisions

## Each spring's own collision shapes, as its children (a spring only takes shapes in its own
## skeleton's tree): skull and neck for the manes, the floor for the tail. _follow puts them on her
## every frame.
func _make_colliders(row: Dictionary) -> void:
	for p: Dictionary in row.parts:
		var spring: SpringBoneSimulator3D = p.spring
		var shapes := {}
		if str(p.part).begins_with("tail"):
			var floor := SpringBoneCollisionPlane3D.new(); floor.name = "Floor"; spring.add_child(floor); floor.top_level = true
			shapes.floor = floor
		else:
			var skull := SpringBoneCollisionSphere3D.new(); skull.name = "Skull"; spring.add_child(skull); skull.top_level = true
			var neck := SpringBoneCollisionCapsule3D.new(); neck.name = "Neck"; spring.add_child(neck); neck.top_level = true
			shapes.skull = skull; shapes.neck = neck
		p.shapes = shapes
		p.fit = false
		p.off = []
		# Which shapes it uses is decided once she's in place (_fit): none until then.
		spring.set_enable_all_child_collisions(0, false)
		spring.clear_collisions(0)


## Once per activation, with the shapes on her: a shape that any of the lock's joints already sits
## in at rest would shove the lock out of the shape she was modelled in, so that lock leaves it out
## (listed in `mane info`). The floor always counts.
func _fit(p: Dictionary, size: float) -> void:
	var spring: SpringBoneSimulator3D = p.spring
	var chain: Skeleton3D = p.chain
	var shapes: Dictionary = p.shapes
	var joint_r := JOINT_RADIUS * size
	var use: Array = []
	var off: Array = []
	for key: String in shapes:
		var c: Node3D = shapes[key]
		var inside := false
		for k in range(1, chain.get_bone_count()):
			var at := chain.global_transform * chain.get_bone_global_rest(k).origin
			if c is SpringBoneCollisionSphere3D:
				inside = inside or at.distance_to(c.global_position) < (c as SpringBoneCollisionSphere3D).radius + joint_r
			elif c is SpringBoneCollisionCapsule3D:
				var cap := c as SpringBoneCollisionCapsule3D
				var half := maxf(0.0, cap.height * 0.5 - cap.radius)
				var axis := c.global_basis.y.normalized() * half
				var near := Geometry3D.get_closest_point_to_segment(at, c.global_position - axis, c.global_position + axis)
				inside = inside or at.distance_to(near) < cap.radius + joint_r
		if inside: off.append(key)
		else: use.append(c)
	spring.clear_collisions(0)
	spring.set_collision_count(0, use.size())
	for i in use.size(): spring.set_collision_path(0, i, spring.get_path_to(use[i]))
	p.off = off
	p.fit = true


## Every frame while active: the skull and neck shapes onto her head and neck; teleports and size
## changes restart the springs; the tail tip's straightening eased toward its target.
func _follow(row: Dictionary, delta: float) -> void:
	_mirror_modes(row)
	var pony: Node3D = row.pony
	var at := pony.global_position
	var last: Vector3 = row.last
	var size := _size(pony)
	if (last.is_finite() and at.distance_to(last) > TELEPORT) or absf(size - float(row.size)) > RESIZED * float(row.size):
		row.size = size
		for p: Dictionary in row.parts:
			_spring_to_size(p, size)
			p.spring.call("reset")
	row.last = at
	var skull_at := Vector3.INF
	var skull_r := 0.085
	var boop: Variant = pony.get("boop_node")
	if boop != null and is_instance_valid(boop) and boop.has_method("skull_world"):
		var c: Vector3 = boop.call("skull_world")
		if c.is_finite():
			skull_at = c
			var r := float(boop.get("SKULL_RADIUS")) if boop.get("SKULL_RADIUS") != null else 0.085
			var head_sk: Variant = boop.get("head_skeleton")
			var s := (head_sk as Node3D).global_basis.get_scale().x if head_sk is Node3D else 1.0
			skull_r = r * s * SKULL_SHRINK
	var neck_xf := Transform3D()
	var neck_len := 0.0
	var sk: Variant = pony.get("hair_skeleton")
	if sk is Skeleton3D:
		var hs := sk as Skeleton3D
		var nb := hs.find_bone("mNeck"); var hb := hs.find_bone("mHead")
		if nb >= 0 and hb >= 0:
			var a := hs.global_transform * hs.get_bone_global_pose(nb).origin
			var b := hs.global_transform * hs.get_bone_global_pose(hb).origin
			var d := b - a
			if d.length() > 0.001:
				neck_xf = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) * 0.5)
				neck_len = d.length()
	for p: Dictionary in row.parts:
		var shapes: Dictionary = p.get("shapes", {})
		if shapes.has("skull") and skull_at.is_finite():
			(shapes.skull as Node3D).global_position = skull_at
			(shapes.skull as SpringBoneCollisionSphere3D).radius = skull_r
		if shapes.has("neck") and neck_len > 0.0:
			var cap := shapes.neck as SpringBoneCollisionCapsule3D
			cap.global_transform = neck_xf
			cap.radius = NECK_RADIUS * size
			cap.height = neck_len + cap.radius * 2.0
		if shapes.has("floor") and row.has("floor_xf"):
			(shapes.floor as Node3D).global_transform = row.floor_xf
		if not bool(p.get("fit", true)) and not shapes.is_empty(): _fit(p, size)
	for p: Dictionary in row.parts:
		var shape: Variant = p.get("shape")
		if shape != null and is_instance_valid(shape): shape.set("target", float(row.tip))


## The floor under her tail (every CHECK): a plane at the ground straight below her rump.
func _floor(row: Dictionary) -> void:
	var pony: Node3D = row.pony
	if not pony.is_inside_tree(): return
	var space := pony.get_world_3d().direct_space_state
	var from := pony.global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0)
	# All her own colliders left out (body, hitboxes, boop shapes): the ray used to stop on her
	# chest and put the tail's floor there.
	if not row.has("own"):
		var own: Array[RID] = []
		if pony is CollisionObject3D: own.append((pony as CollisionObject3D).get_rid())
		for n: Node in pony.find_children("*", "CollisionObject3D", true, false):
			own.append((n as CollisionObject3D).get_rid())
		row.own = own
	query.exclude = row.own
	var hit := space.intersect_ray(query)
	if hit.is_empty(): return
	var nrm := (hit.normal as Vector3).normalized()
	row.floor_xf = Transform3D(Basis(Quaternion(Vector3.UP, nrm)), hit.position)


func _spring_to_size(p: Dictionary, size: float) -> void:
	if p.has("rig"):
		(p.rig as Object).call("tune", float(p.spec.stiffness), float(p.spec.drag), float(p.spec.gravity), size)
		return
	var spring: SpringBoneSimulator3D = p.spring
	spring.set_stiffness(0, float(p.spec.stiffness) * size)
	spring.set_gravity(0, float(p.spec.gravity) * size)
	spring.set_drag(0, float(p.spec.drag))


static func _size(pony: Node) -> float:
	var s: Variant = pony.get("body_scale")
	return maxf(float(s), 0.01) if s != null else 1.0


# ---------------------------------------------------------------- showing

func _activate(row: Dictionary) -> void:
	row.active = true
	_mirror_modes(row)
	for rig: Variant in row.remainders:
		var mi: MeshInstance3D = row.remainders[rig]
		if is_instance_valid(mi): mi.visible = true
	for p: Dictionary in row.parts:
		(p.attach as Node3D).visible = true
		(p.spring as SkeletonModifier3D).active = true
		p.spring.call("reset")
		if p.has("shapes"): p.fit = false
	_hide_game_hair(row)
	_debug_marks(row)


func _deactivate(row: Dictionary) -> void:
	var was := bool(row.active)
	row.active = false
	for rig: Variant in row.remainders:
		var mi: Variant = row.remainders[rig]
		if is_instance_valid(mi): (mi as MeshInstance3D).visible = false
	for p: Dictionary in row.parts:
		if is_instance_valid(p.attach): (p.attach as Node3D).visible = false
		if is_instance_valid(p.spring): (p.spring as SkeletonModifier3D).active = false
	if was: _show_game_hair(row)


## While active: her merged hair (and the rig mane/tail, when no merged mesh is in use) hidden.
func _hide_game_hair(row: Dictionary) -> void:
	var pony: Node3D = row.pony
	var sk: Variant = pony.get("hair_skeleton")
	if sk is Skeleton3D:
		for child: Node in (sk as Skeleton3D).get_children():
			if child is MeshInstance3D and child.has_meta(&"near_mesh") and (child as MeshInstance3D).visible:
				child.set_meta(&"lmt_hid", true)
				(child as MeshInstance3D).visible = false
	var hide: Array = (row.rigs as Array) + (row.get("carried", []) as Array)
	if sk is Skeleton3D:
		for mi: Node in (sk as Skeleton3D).find_children("*LOD1", "MeshInstance3D", true, false):
			if _replaced(row, String(mi.name)) and not mi in hide: hide.append(mi)
	for rig: Variant in hide:
		if is_instance_valid(rig) and (rig as MeshInstance3D).visible:
			(rig as MeshInstance3D).set_meta(&"lmt_hid", true)
			(rig as MeshInstance3D).visible = false
	# The merged mesh also stood in for her other hair meshes (a tail without a chain, Applejack's hat
	# and ties): those the game hid for it (meta near_hidden = was shown) show while it's hidden.
	if sk is Skeleton3D:
		for mi: Node in (sk as Skeleton3D).find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta(OWN) or mi.has_meta(&"near_mesh") or mi in hide or (mi as MeshInstance3D).visible: continue
			# Never a mesh a chain stands in for, near or far version: if the game made its merged hair
			# while she was far, it remembers her low-detail mane (…LOD1) as the one showing (user saw
			# a blocky mane under the moving one, 2026-12-08).
			if _replaced(row, String(mi.name)): continue
			# Chains only run up close, so her full-detail hair (never the far …LOD1 copies), whatever
			# the game remembered when it merged; accessories as the game had them.
			var nm := String(mi.name)
			if nm.ends_with("LOD1"): continue
			var full_hair := nm.contains("DevkitMane") or nm.contains("DevkitTail")
			if not full_hair and not bool(mi.get_meta(&"near_hidden", false)): continue
			mi.set_meta(&"lmt_shown", true)
			(mi as MeshInstance3D).visible = true


## True when `name` is one of the rig meshes a chain replaces, or its far (LOD1) copy.
func _replaced(row: Dictionary, name: String) -> bool:
	var base := name.trim_suffix("LOD1")
	for rig: Variant in row.rigs:
		if is_instance_valid(rig) and String((rig as Node).name) == base: return true
	return false


## Back to the game's own hair: whatever this mod hid shows again (the game's LOD pass decides from there).
func _show_game_hair(row: Dictionary) -> void:
	var pony: Variant = row.pony
	var sk: Variant = pony.get("hair_skeleton") if is_instance_valid(pony) else null
	var nodes: Array = []
	if is_instance_valid(sk) and sk is Skeleton3D: nodes.append_array((sk as Skeleton3D).find_children("*", "MeshInstance3D", true, false))
	nodes.append_array(row.rigs)
	nodes.append_array(row.get("carried", []))
	for n: Variant in nodes:
		if not is_instance_valid(n) or not n is MeshInstance3D: continue
		if (n as Node).has_meta(&"lmt_hid"):
			(n as Node).remove_meta(&"lmt_hid")
			(n as MeshInstance3D).visible = true
		if (n as Node).has_meta(&"lmt_shown"):
			(n as Node).remove_meta(&"lmt_shown")
			(n as MeshInstance3D).visible = false


func _drop(row: Dictionary) -> void:
	_deactivate(row)
	_show_game_hair(row)
	for rig: Variant in row.remainders:
		var mi: Variant = row.remainders[rig]
		if is_instance_valid(mi): (mi as Node).queue_free()
	for p: Dictionary in row.parts:
		if is_instance_valid(p.attach): (p.attach as Node).queue_free()
	row.parts = []; row.remainders = {}; row.built = false


# ---------------------------------------------------------------- debug marks

func set_show(value: bool) -> void:
	show_debug = value
	for pony: Variant in _rows.keys(): _debug_marks(_rows[pony])


## `mane show`: a small ball at each chain joint and see-through shapes for the colliders.
func _debug_marks(row: Dictionary) -> void:
	for p: Dictionary in row.parts:
		var chain: Variant = p.get("chain")
		if not chain is Skeleton3D: continue
		for child: Node in (chain as Node).get_children():
			if child.name.begins_with("Mark"): child.queue_free()
		if not show_debug: continue
		for k in (chain as Skeleton3D).get_bone_count():
			var mark := BoneAttachment3D.new(); mark.name = "Mark%d" % k; mark.bone_name = (chain as Skeleton3D).get_bone_name(k)
			(chain as Node).add_child(mark)
			var ball := MeshInstance3D.new(); var sphere := SphereMesh.new(); sphere.radius = JOINT_RADIUS; sphere.height = JOINT_RADIUS * 2.0
			ball.mesh = sphere
			var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(1, 0.2, 0.6); mat.no_depth_test = true
			ball.material_override = mat
			mark.add_child(ball)
	for p: Dictionary in row.parts:
		var shapes: Dictionary = p.get("shapes", {})
		for c: Variant in shapes.values():
			if not is_instance_valid(c): continue
			for m: Node in (c as Node).get_children(): m.queue_free()
			if not show_debug: continue
			var vis := MeshInstance3D.new()
			var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(0.2, 0.8, 1.0, 0.35); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if c is SpringBoneCollisionSphere3D:
				var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; vis.mesh = sm
				vis.set_meta(&"lmt_sphere", true)
			elif c is SpringBoneCollisionCapsule3D:
				vis.mesh = CapsuleMesh.new()
				vis.set_meta(&"lmt_capsule", true)
			else:
				var pm := PlaneMesh.new(); pm.size = Vector2(0.6, 0.6); vis.mesh = pm
			vis.material_override = mat
			(c as Node).add_child(vis)


func _physics_process(_d: float) -> void:
	if not show_debug: return
	for pony: Variant in _rows.keys():
		for p: Dictionary in _rows[pony].parts:
			for c: Variant in (p.get("shapes", {}) as Dictionary).values():
				if not is_instance_valid(c): continue
				for m: Node in (c as Node).get_children():
					if m.has_meta(&"lmt_sphere"): (m as Node3D).scale = Vector3.ONE * float((c as SpringBoneCollisionSphere3D).radius)
					elif m.has_meta(&"lmt_capsule"):
						var cm := (m as MeshInstance3D).mesh as CapsuleMesh
						cm.radius = float((c as SpringBoneCollisionCapsule3D).radius); cm.height = float((c as SpringBoneCollisionCapsule3D).height)


## Each joint's swing (its turn away from the chain's rest) softly capped: up to SWING_SOFT as is,
## then eased toward SWING_MAX (tanh), so a hard turn or stop can't fold a lock over.
class SwingLimit extends SkeletonModifier3D:
	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		if sk == null: return
		var soft := deg_to_rad(SWING_SOFT)
		var span := deg_to_rad(SWING_MAX - SWING_SOFT)
		for b in range(1, sk.get_bone_count()):
			var q := sk.get_bone_pose_rotation(b)
			if not q.is_finite(): sk.set_bone_pose_rotation(b, Quaternion.IDENTITY); continue
			var a := q.get_angle()
			if a <= soft: continue
			var to := soft + span * tanh((a - soft) / span)
			sk.set_bone_pose_rotation(b, Quaternion.IDENTITY.slerp(q, to / a))


## The tail tip's chain, eased between its modelled curve (0) and evened out (1), before its spring
## swings it: the spring then springs about that shape.
class TipShape extends SkeletonModifier3D:
	var straight: Array = []
	var target := 0.0
	var amount := 0.0
	func _process_modification_with_delta(delta: float) -> void:
		amount = move_toward(amount, target, delta * 2.0)
		if amount <= 0.001: return
		var sk := get_skeleton()
		if sk == null: return
		for k in mini(straight.size(), sk.get_bone_count()):
			sk.set_bone_pose_rotation(k, Quaternion.IDENTITY.slerp(straight[k], amount))
