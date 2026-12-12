extends Node3D
const C := preload("res://mods/marry_that_mare/common.gd")
## Marry that Mare: the wedding necklace. A fitted silver chain rides the neck bone; the heart
## pendant hangs from its lowest point as a damped pendulum, so it sways as she walks and settles
## when she stops. It never swings into her chest (kept on the outside of a plane at the neck).
## Use: MTMNecklace.wear(pony, "sapphire")
const SCENE := preload("res://mods/marry_that_mare/models/necklace.glb")
const NECK_BONE := "pony_neck1"
const PRINCESSES := ["celestia", "luna"]
const GEMS := {"sapphire": Color(0.04, 0.12, 0.62), "ruby": Color(0.62, 0.02, 0.07), "emerald": Color(0.03, 0.45, 0.16),
	"amethyst": Color(0.36, 0.08, 0.55), "topaz": Color(0.9, 0.55, 0.06), "diamond": Color(0.82, 0.86, 0.92)}
const HANG := 0.012        ## pivot → pendant centre (m, body scale 1)
const DAMPING := 2.2       ## per second
const STIFF := 18.0        ## pull back towards hanging straight down (keeps it from flapping)
const FAR := 18.0          ## m: beyond this the pendant stops simulating and hangs still

var pony: Node3D
var gem := "sapphire"
var skeleton: Skeleton3D
var attach: BoneAttachment3D
var pendant: Node3D
var anchor_local := Vector3.ZERO   ## pendant pivot in neck-bone space
var _p := Vector3.ZERO             ## simulated pendant centre (world)
var _prev := Vector3.ZERO
var _ready_sim := false

static func wear(p: Node3D, gem_name: String = "sapphire") -> Node:
	if C.young_node(p) or C.off("necklace"): return null   # adults only; not while another mod has rewritten it
	var old := p.get_node_or_null("MTMNecklace")
	if old: old.queue_free()
	var n: Node3D = load("res://mods/marry_that_mare/necklace.gd").new()
	n.name = "MTMNecklace"; n.pony = p; n.gem = gem_name
	p.add_child(n)
	return n

func _ready() -> void:
	skeleton = pony.get("skeleton") if pony.get("skeleton") is Skeleton3D else pony.find_child("Skeleton3D", true, false)
	if skeleton == null: push_warning("[MTM] no skeleton on %s" % pony.name); return
	var bone := skeleton.find_bone(NECK_BONE)
	if bone < 0: push_warning("[MTM] no %s bone" % NECK_BONE); return
	var src: Node3D = SCENE.instantiate()
	var kind := "princess" if _is_princess() else "mare"
	# The chain was fitted in the model's rest space: undo the neck bone's rest so it rides the bone.
	var root: Node3D = skeleton.owner if skeleton.owner is Node3D else skeleton.get_parent()
	var skel_in_root: Transform3D = root.global_transform.affine_inverse() * skeleton.global_transform
	var bone_in_root: Transform3D = skel_in_root * skeleton.get_bone_global_rest(bone)
	attach = BoneAttachment3D.new(); attach.name = "MTMNecklaceBone"; attach.bone_name = NECK_BONE
	skeleton.add_child(attach)
	var chain: MeshInstance3D = src.find_child("Chain_" + kind, true, false)
	chain.get_parent().remove_child(chain); attach.add_child(chain)
	chain.transform = bone_in_root.affine_inverse() * chain.transform
	chain.material_override = _silver(); chain.visibility_range_end = 30.0
	var anchor: Node3D = src.find_child("Anchor_" + kind, true, false)
	anchor_local = bone_in_root.affine_inverse() * anchor.position
	pendant = src.find_child("Pendant", true, false)
	pendant.get_parent().remove_child(pendant); add_child(pendant); pendant.top_level = true
	for mi in pendant.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 25.0
		var n := String(mi.name)
		mi.material_override = _gem() if n.contains("Gem") else (_sparkle() if n.contains("Halo") or n.contains("BailStone") else _silver())
	src.queue_free()

func _is_princess() -> bool:
	var id := String(pony.get_meta("relationship_id", pony.name)).to_lower()
	var ident: Variant = pony.get("identity")
	if ident is Resource and ident.get("id") != null: id = String(ident.get("id")).to_lower()
	return id in PRINCESSES

func _physics_process(dt: float) -> void:
	if attach == null or pendant == null: return
	var bone_xf := attach.global_transform
	var scale := bone_xf.basis.get_scale().x
	var a := bone_xf * anchor_local
	var r := HANG * scale
	# chest normal: the pony's forward, flattened; the pendant stays on that side of the anchor
	var fwd := -pony.global_basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var cam := get_viewport().get_camera_3d()
	if not _ready_sim or (cam and cam.global_position.distance_to(a) > FAR * scale):
		_p = a + Vector3.DOWN * r; _prev = _p; _ready_sim = true
	else:
		var vel := (_p - _prev) / maxf(dt, 1e-4)
		var hang_target := a + Vector3.DOWN * r
		var acc := Vector3.DOWN * 9.8 + (hang_target - _p) * STIFF - vel * DAMPING
		var nxt := _p + vel * dt + acc * dt * dt
		_prev = _p; _p = nxt
		# keep length
		var d := _p - a
		if d.length() < 1e-6: d = Vector3.DOWN
		d = d.normalized()
		# keep off the chest: d must lean at least CHEST_GAP outward... only when it would swing inward
		var out := d.dot(fwd)
		if out < -0.05: d = (d - fwd * (out + 0.05)).normalized()
		_p = a + d * r
	var up := (a - _p).normalized()
	var face := (fwd - up * fwd.dot(up)).normalized()
	if face.length() < 0.5: face = fwd
	pendant.global_transform = Transform3D(Basis.looking_at(face, up).scaled(Vector3.ONE * scale), a)

func _exit_tree() -> void:
	if attach and is_instance_valid(attach): attach.queue_free()

static var _mats := {}
func _silver() -> Material:
	if not _mats.has("silver"):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.87, 0.9); m.metallic = 1.0; m.roughness = 0.22; _mats["silver"] = m
	return _mats["silver"]
func _sparkle() -> Material:
	if not _mats.has("sparkle"):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.95, 0.97, 1.0); m.metallic = 0.4; m.roughness = 0.05
		m.emission_enabled = true; m.emission = Color(0.6, 0.65, 0.75); m.emission_energy_multiplier = 0.25; _mats["sparkle"] = m
	return _mats["sparkle"]
func _gem() -> Material:
	var key := "gem_" + gem
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = GEMS.get(gem, GEMS["sapphire"]); m.metallic = 0.15; m.roughness = 0.04
		m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.02
		m.rim_enabled = true; m.rim = 0.4; m.rim_tint = 0.6
		if gem == "diamond": m.emission_enabled = true; m.emission = Color(0.7, 0.75, 0.85); m.emission_energy_multiplier = 0.2
		_mats[key] = m
	return _mats[key]
