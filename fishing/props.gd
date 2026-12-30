extends RefCounted
## Fishing: small models built in code: the garden pond and its kit, the derby trophy, the gem, the
## bottle and the stand your rod is sold in. tools/_fish_lab/bake.gd saves the items as scenes.
const FISH := preload("res://mods/fishing/fish_model.gd")

static func paint(colour: Color, rough := .85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = colour; m.roughness = rough; m.metallic = metal; return m

static func part(root: Node3D, mesh: Mesh, m: Material, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.transform = at; root.add_child(mi); return mi

## A turned shape: [[radius, height], ...] from the bottom up.
static func lathe(profile: Array, sides := 20) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in sides:
		var a := TAU * i / sides; var b := TAU * (i + 1) / sides
		for k in profile.size() - 1:
			var lo: Array = profile[k]; var hi: Array = profile[k + 1]
			var p := [Vector3(cos(a) * lo[0], lo[1], sin(a) * lo[0]), Vector3(cos(b) * lo[0], lo[1], sin(b) * lo[0]), Vector3(cos(b) * hi[0], hi[1], sin(b) * hi[0]), Vector3(cos(a) * hi[0], hi[1], sin(a) * hi[0])]
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				if (p[tri[1]] - p[tri[0]]).cross(p[tri[2]] - p[tri[0]]).length_squared() < 1e-14: continue
				for v: int in tri: st.add_vertex(p[v])
	st.generate_normals(); return st.commit()

static func trophy() -> Node3D:
	var root := Node3D.new(); root.name = "Trophy"
	var gold := paint(Color("f0bd3f"), .32, .25); var wood := paint(Color("7a4e2c"))
	part(root, lathe([[0, 0], [.075, 0], [.075, .012], [.066, .02], [.066, .05], [.058, .058], [0, .058]], 24), wood)
	part(root, lathe([[0, .058], [.044, .058], [.040, .068], [.014, .082], [.011, .115], [.020, .126], [.050, .150], [.068, .19], [.074, .235], [.079, .238], [.079, .245], [.071, .245], [.064, .19], [.045, .156], [0, .145]], 28), gold)
	for side: float in [-1.0, 1.0]:
		var ring := TorusMesh.new(); ring.inner_radius = .022; ring.outer_radius = .032; ring.rings = 20; ring.ring_segments = 8
		part(root, ring, gold, Transform3D(Basis(Vector3.RIGHT, PI * .5) * Basis.from_scale(Vector3(.8, 1, 1.15)), Vector3(side * .083, .196, 0)))
	var fish := FISH.build(FISH.PERCH); var k := .15 / float(FISH.PERCH.length); root.add_child(fish)
	# Leaping out of the cup, nose up.
	fish.transform = Transform3D(Basis(Vector3.UP, PI * .5) * Basis(Vector3.RIGHT, 1.05) * Basis.from_scale(Vector3.ONE * k), Vector3(0, .262, 0))
	for mi: MeshInstance3D in fish.find_children("*", "MeshInstance3D", true, false): mi.material_override = gold
	var plate := BoxMesh.new(); plate.size = Vector3(.06, .02, .004); part(root, plate, gold, Transform3D(Basis.IDENTITY, Vector3(0, .035, .066)))
	return root

static func gem() -> Node3D:
	var root := Node3D.new(); root.name = "Gem"
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var ring := func(r: float, y: float, turn: float) -> Array: return range(8).map(func(i: int) -> Vector3: return Vector3(cos(TAU * (i + turn) / 8) * r, y, sin(TAU * (i + turn) / 8) * r))
	var table: Array = ring.call(.026, .058, .5); var girdle: Array = ring.call(.045, .040, 0.0); var tip := Vector3(0, 0, 0)
	for i in 8:
		var j := (i + 1) % 8
		for tri: Array in [[Vector3(0, .058, 0), table[i], table[j]], [girdle[i], girdle[j], table[i]], [table[i], girdle[j], table[j]], [tip, girdle[j], girdle[i]]]:
			var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized(); var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0 - Vector3(0, .035, 0)
			var order := [0, 1, 2] if n.dot(mid) > 0 else [0, 2, 1]
			for v: int in order: st.set_normal(n if n.dot(mid) > 0 else -n); st.add_vertex(tri[v])
	var m := paint(Color("e2497f"), .12); m.emission_enabled = true; m.emission = Color("e2497f"); m.emission_energy_multiplier = .18
	part(root, st.commit(), m, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, .058, 0))); return root

static func bottle() -> Node3D:
	var root := Node3D.new(); root.name = "Bottle"
	var glass := paint(Color(.55, .83, .68, .42), .08); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	part(root, lathe([[.0, .006], [.030, .0], [.036, .006], [.036, .125], [.030, .150], [.014, .172], [.013, .205], [.016, .207], [.016, .215], [.012, .216]], 20), glass)
	part(root, lathe([[0, .196], [.0105, .196], [.0125, .232], [0, .234]], 14), paint(Color("b98a57")))
	part(root, lathe([[0, .022], [.013, .022], [.013, .128], [0, .128]], 14), paint(Color("f3e6c4")), Transform3D(Basis(Vector3.FORWARD, .10), Vector3(-.004, 0, 0)))
	part(root, lathe([[0, .066], [.0145, .066], [.0145, .078], [0, .078]], 14), paint(Color("c8483c")), Transform3D(Basis(Vector3.FORWARD, .10), Vector3(-.004, 0, 0)))
	return root

static func stones(root: Node3D, half: Vector2, count: int, size: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_value
	var shades := [paint(Color("a7a39a")), paint(Color("8f8b86")), paint(Color("bdb6a6"))]
	var ball := SphereMesh.new(); ball.radius = .5; ball.height = 1.0; ball.radial_segments = 10; ball.rings = 5
	for i in count:
		var a := TAU * i / count + rng.randf_range(-.03, .03); var s := size * rng.randf_range(.95, 1.18)
		var tangent := Vector3(-sin(a) * half.x, 0, cos(a) * half.y).normalized()
		var turn := Basis(Vector3.UP, atan2(-tangent.z, tangent.x) + rng.randf_range(-.2, .2)) * Basis.from_scale(Vector3(s * 1.35, s * .95, s))
		part(root, ball, shades[i % 3], Transform3D(turn, Vector3(cos(a) * half.x, s * .22, sin(a) * half.y)))

static func pond() -> Node3D:
	var root := Node3D.new(); root.name = "PondModel"
	var disc := CylinderMesh.new(); disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = .16; disc.radial_segments = 36
	part(root, disc, paint(Color("3f5a55")), Transform3D(Basis.from_scale(Vector3(1.12, 1, .79)), Vector3(0, -.068, 0)))
	var top := CylinderMesh.new(); top.top_radius = 1.0; top.bottom_radius = 1.0; top.height = .004; top.radial_segments = 36
	var water := paint(Color(.32, .62, .70, .38), .08); water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	part(root, top, water, Transform3D(Basis.from_scale(Vector3(1.09, 1, .76)), Vector3(0, .125, 0)))
	stones(root, Vector2(1.14, .81), 25, .25, 7)
	var pad := SurfaceTool.new(); pad.begin(Mesh.PRIMITIVE_TRIANGLES); pad.set_normal(Vector3.UP)
	for i in 14:
		var a := .25 + (TAU - .5) * i / 14.0; var b := .25 + (TAU - .5) * (i + 1) / 14.0
		pad.add_vertex(Vector3.ZERO); pad.add_vertex(Vector3(cos(a), 0, sin(a))); pad.add_vertex(Vector3(cos(b), 0, sin(b)))
	var leaf := pad.commit(); var green := paint(Color("5f9a4e"), .6)
	for p: Array in [[-.62, .30, .13, .4], [-.42, .44, .10, 2.0], [.70, -.28, .12, 3.6], [.50, -.45, .09, 5.0]]:
		part(root, leaf, green, Transform3D(Basis(Vector3.UP, p[3]) * Basis.from_scale(Vector3.ONE * p[2]), Vector3(p[0], .130, p[1])))
	var petal := SphereMesh.new(); petal.radius = .5; petal.height = 1.0; petal.radial_segments = 8; petal.rings = 4; var pink := paint(Color("f3b6cf"), .6)
	for i in 7: part(root, petal, pink, Transform3D(Basis(Vector3.UP, TAU * i / 7) * Basis(Vector3.RIGHT, .7) * Basis.from_scale(Vector3(.028, .012, .06)), Vector3(-.62, .155, .30) + Basis(Vector3.UP, TAU * i / 7) * Vector3(0, .006, .024)))
	part(root, petal, paint(Color("f2cf5b")), Transform3D(Basis.from_scale(Vector3.ONE * .026), Vector3(-.62, .162, .30)))
	return root

static func pond_kit() -> Node3D:
	var root := Node3D.new(); root.name = "PondKit"; var wood := paint(Color("b98a57")); var dark := paint(Color("8a5f3a"))
	var add := func(size: Vector3, at: Vector3, m: Material) -> void: var b := BoxMesh.new(); b.size = size; part(root, b, m, Transform3D(Basis.IDENTITY, at))
	add.call(Vector3(.56, .02, .38), Vector3(0, .01, 0), wood)
	for z: float in [-.19, .19]: for y: float in [.06, .15]: add.call(Vector3(.60, .075, .018), Vector3(0, y, z), wood)
	for x: float in [-.29, .29]: for y: float in [.06, .15]: add.call(Vector3(.018, .075, .362), Vector3(x, y, 0), wood)
	for x: float in [-.27, .27]: for z: float in [-.17, .17]: add.call(Vector3(.03, .19, .03), Vector3(x, .095, z), dark)
	var ball := SphereMesh.new(); ball.radius = .5; ball.height = 1.0; ball.radial_segments = 10; ball.rings = 5; var grey := [paint(Color("a7a39a")), paint(Color("8f8b86")), paint(Color("bdb6a6"))]
	var n := 0
	for x: float in [-.18, -.06, .06, .18]:
		for z: float in [-.09, .02]: part(root, ball, grey[n % 3], Transform3D(Basis(Vector3.UP, n * 1.3) * Basis.from_scale(Vector3(.135, .10, .115)), Vector3(x, .15 + .012 * (n % 3), z))); n += 1
	var roll := CylinderMesh.new(); roll.top_radius = .042; roll.bottom_radius = .042; roll.height = .50; roll.radial_segments = 16
	part(root, roll, paint(Color("4d8ea6"), .5), Transform3D(Basis(Vector3.FORWARD, PI * .5), Vector3(0, .185, .125)))
	return root

## A round foot with a post and two rings: the shop's stand for the rod.
static func rod_stand() -> Node3D:
	var root := Node3D.new(); root.name = "RodStand"; var wood := paint(Color("8a5f3a")); var brass := paint(Color("d9a93f"), .4, .15)
	part(root, lathe([[0, 0], [.20, 0], [.20, .03], [.17, .05], [0, .05]], 24), wood)
	part(root, lathe([[.0, .05], [.022, .05], [.022, .90], [0, .91]], 12), wood, Transform3D(Basis.IDENTITY, Vector3(0, 0, -.075)))
	for y: float in [.30, .84]:
		var ring := TorusMesh.new(); ring.inner_radius = .036; ring.outer_radius = .048; ring.rings = 20; ring.ring_segments = 8; part(root, ring, brass, Transform3D(Basis.IDENTITY, Vector3(0, y, -.012)))
	return root
