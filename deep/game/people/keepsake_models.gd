class_name KeepsakeModels
# The eight keepsakes as objects, a hand's breadth or so across, origin underneath.
# res://models/people/keep_<thing>.glb is used instead when there is one.

static func make(thing: StringName) -> Node3D:
	var path := "res://models/people/keep_%s.glb" % thing
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var top := Node3D.new()
	top.name = "Model"
	match thing:
		&"record": _record(top)
		&"darts": _darts(top)
		&"sourdough": _sourdough(top)
		&"wool": _wool(top)
		&"dominoes": _dominoes(top)
		&"stamp": _stamp(top)
		&"kite": _kite(top)
		&"photo": _photograph(top)
	return top

static func _record(top: Node3D) -> void:
	var sleeve := Build.joint(top, "sleeve", Vector3(0, 0.155, 0), Vector3(-12, 0, 0))
	Build.part(sleeve, Build.block(Vector3(0.31, 0.31, 0.008), 0.002), Build.paint("c8743a", 0.0, 0.85))
	Build.part(sleeve, Build.block(Vector3(0.25, 0.05, 0.002), 0.0005), Build.paint("efe2bd", 0.0, 0.9), Vector3(0, 0.105, -0.005))
	var sun := Build.part(sleeve, Build.tube(0.08, 0.08, 0.002, 40), Build.paint("efc35a", 0.0, 0.85), Vector3(0, -0.035, -0.005), Vector3(90, 0, 0))
	sun.name = "Sun"
	Build.part(sleeve, Build.tube(0.147, 0.147, 0.004, 48), Build.paint("0c0b0c", 0.1, 0.22), Vector3(0.09, 0.0, 0.001), Vector3(90, 0, 0))

static func _darts(top: Node3D) -> void:
	Build.part(top, Build.block(Vector3(0.2, 0.03, 0.1), 0.006), Build.paint("5c3a22", 0.0, 0.6), Vector3(0, 0.015, 0))
	Build.part(top, Build.block(Vector3(0.185, 0.006, 0.086), 0.002), Build.paint("6f1f1c", 0.0, 0.95), Vector3(0, 0.031, 0))
	for i in 3:
		var one := dart(["b5442f", "e8dcc0", "2f6a62"][i])
		one.position = Vector3(-0.01, 0.045, (i - 1) * 0.026)
		one.rotation_degrees.y = 90
		top.add_child(one)

## A dart pointing along -Z, its point at z = -0.075.
static func dart(color: String) -> Node3D:
	var d := Node3D.new()
	Build.part(d, Build.tube(0.0004, 0.0013, 0.035, 8), Build.paint("b9bcbd", 1.0, 0.2), Vector3(0, 0, -0.0575), Vector3(-90, 0, 0))
	Build.part(d, Build.tube(0.0032, 0.0032, 0.05, 12), Build.paint("a8843f", 1.0, 0.3), Vector3(0, 0, -0.018), Vector3(-90, 0, 0))
	Build.part(d, Build.tube(0.0018, 0.0018, 0.045, 8), Build.paint("1c1b1a", 0.0, 0.4), Vector3(0, 0, 0.029), Vector3(-90, 0, 0))
	for i in 2:
		Build.part(d, Build.block(Vector3(0.034, 0.0012, 0.036), 0.0004), Build.paint(color, 0.0, 0.7), Vector3(0, 0, 0.062), Vector3(0, 0, 45 + i * 90))
	return d

static func _sourdough(top: Node3D) -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.8, 0.9, 0.88, 0.2)
	glass.roughness = 0.05
	Build.part(top, StandIn.loft([[0.002, 0.045, 0.045], [0.05, 0.046, 0.046], [0.082, 0.041, 0.041], [0.1, 0.03, 0.03]], 24, 2.0), Build.paint("dccba0", 0.0, 0.85))
	for i in 9:
		Build.part(top, Build.ball(Vector3.ONE * (0.008 + 0.004 * (i % 3))), Build.paint("efe3c2", 0.0, 0.6), Vector3(cos(i * 2.4) * 0.042, 0.02 + i * 0.008, sin(i * 2.4) * 0.042))
	Build.part(top, StandIn.loft([[0.0, 0.05, 0.05], [0.12, 0.05, 0.05], [0.145, 0.042, 0.042]], 24, 2.0), glass)
	Build.part(top, StandIn.loft([[0.138, 0.058, 0.058], [0.15, 0.05, 0.05], [0.165, 0.046, 0.046], [0.17, 0.02, 0.02]], 24, 2.0), Build.paint("b5442f", 0.0, 0.95))
	Build.part(top, Build.block(Vector3(0.06, 0.035, 0.002), 0.0006), Build.paint("efe6cf", 0.0, 0.9), Vector3(0, 0.07, -0.051))

static func _wool(top: Node3D) -> void:
	Build.part(top, StandIn.loft([[0.0, 0.11, 0.09], [0.05, 0.14, 0.115], [0.11, 0.16, 0.13], [0.125, 0.165, 0.135], [0.13, 0.15, 0.12]], 22, 2.4), Build.paint("9a7444", 0.0, 0.9))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.13
	hoop.outer_radius = 0.142
	Build.part(top, hoop, Build.paint("7f5c34", 0.0, 0.9), Vector3(0, 0.12, 0), Vector3(90, 0, 0))
	var balls := [["c9682f", -0.07, 0.14, 0.03], ["2f6a62", 0.05, 0.145, 0.04], ["d8a23a", 0.0, 0.16, -0.05], ["8c2f2a", 0.085, 0.135, -0.03], ["e2d3a8", -0.075, 0.135, -0.05]]
	for b: Array in balls:
		var at := Vector3(b[1], b[2], b[3])
		Build.part(top, Build.ball(Vector3.ONE * 0.088), Build.paint(b[0], 0.0, 0.95), at)
		for i in 5:
			var strand := TorusMesh.new()
			strand.inner_radius = 0.0425
			strand.outer_radius = 0.0465
			strand.rings = 24
			strand.ring_segments = 5
			Build.part(top, strand, Build.paint(b[0], 0.0, 0.95), at, Vector3(i * 41, i * 67, i * 23))
	for s: float in [-1.0, 1.0]:
		Build.part(top, Build.tube(0.004, 0.004, 0.3, 6), Build.paint("c9b27a", 0.0, 0.4), Vector3(s * 0.03, 0.22, 0), Vector3(12, 0, s * 24))

static func _dominoes(top: Node3D) -> void:
	Build.part(top, Build.block(Vector3(0.2, 0.05, 0.075), 0.005), Build.paint("5c3a22", 0.0, 0.55), Vector3(0, 0.025, 0))
	Build.part(top, Build.block(Vector3(0.16, 0.004, 0.075), 0.001), Build.paint("7a5230", 0.0, 0.5), Vector3(0.05, 0.052, 0), Vector3(0, 6, 0))
	for i in 3:
		var tile := domino(6 - i, i + 1)
		tile.position = Vector3(-0.07 + i * 0.012, 0.055, 0.004 * i)
		tile.rotation_degrees.y = 8 * i
		top.add_child(tile)

## A domino lying face up, long side along X, `a` at -X.
static func domino(a: int, b: int) -> Node3D:
	var d := Node3D.new()
	Build.part(d, Build.block(Vector3(0.05, 0.009, 0.025), 0.0018), Build.paint("efe6d0", 0.0, 0.28), Vector3(0, 0.0045, 0))
	var ink := Build.paint("17130f", 0.0, 0.5)
	Build.part(d, Build.block(Vector3(0.0008, 0.0006, 0.021), 0.0002), ink, Vector3(0, 0.0091, 0))
	Build.part(d, Build.tube(0.0016, 0.0016, 0.001, 10), Build.paint("a8843f", 1.0, 0.3), Vector3(0, 0.0092, 0))
	for half: Array in [[a, -0.0125], [b, 0.0125]]:
		for spot: Vector2 in pips(half[0]):
			Build.part(d, Build.tube(0.0021, 0.0021, 0.0008, 10), ink, Vector3(half[1] + spot.x * 0.0068, 0.0091, spot.y * 0.0068))
	return d

static func pips(n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if n % 2 == 1:
		out.append(Vector2.ZERO)
	if n >= 2:
		out.append_array([Vector2(-1, -1), Vector2(1, 1)])
	if n >= 4:
		out.append_array([Vector2(-1, 1), Vector2(1, -1)])
	if n >= 6:
		out.append_array([Vector2(0, -1), Vector2(0, 1)])
	return out

static func _stamp(top: Node3D) -> void:
	Build.part(top, Build.block(Vector3(0.075, 0.03, 0.045), 0.005), Build.paint("5c3a22", 0.0, 0.45), Vector3(0, 0.02, 0))
	Build.part(top, Build.block(Vector3(0.07, 0.008, 0.04), 0.001), Build.paint("7d2622", 0.0, 0.8), Vector3(0, 0.004, 0))
	Build.part(top, StandIn.loft([[0.034, 0.012, 0.012], [0.06, 0.009, 0.009], [0.08, 0.014, 0.014], [0.1, 0.019, 0.019], [0.115, 0.013, 0.013], [0.12, 0.004, 0.004]], 18, 2.0), Build.paint("8a2f24", 0.0, 0.3))
	Build.part(top, Build.block(Vector3(0.11, 0.014, 0.08), 0.004), Build.paint("2c3033", 0.6, 0.4), Vector3(0.12, 0.007, 0.01))
	Build.part(top, Build.block(Vector3(0.095, 0.004, 0.065), 0.001), Build.paint("4a1418", 0.0, 0.9), Vector3(0.12, 0.0145, 0.01))

static func _kite(top: Node3D) -> void:
	var k := Build.joint(top, "kite", Vector3(0, 0.42, 0), Vector3(-14, 0, 0))
	k.add_child(kite_sail())

## The kite by itself, upright, facing -Z, about 0.8 m tall.
static func kite_sail() -> Node3D:
	var k := Node3D.new()
	var corners := [Vector3(0, 0.36, 0), Vector3(0.29, 0.1, -0.02), Vector3(0, -0.46, 0), Vector3(-0.29, 0.1, -0.02)]
	var colors := ["c0452f", "e2b64a", "2f6a8a", "e8dcc0"]
	for i in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		for p: Vector3 in [Vector3(0, 0.1, 0.012), a, b, Vector3(0, 0.1, 0.012), b, a]:
			st.add_vertex(p)
		st.generate_normals()
		Build.part(k, st.commit(), Build.paint(colors[i], 0.0, 0.8))
	Build.part(k, Build.tube(0.005, 0.005, 0.82, 6), Build.paint("a98350", 0.0, 0.7), Vector3(0, -0.05, 0.016))
	Build.part(k, Build.tube(0.005, 0.005, 0.58, 6), Build.paint("a98350", 0.0, 0.7), Vector3(0, 0.1, 0.0), Vector3(0, 0, 90))
	for i in 7:
		var at := Vector3(sin(i * 0.9) * 0.05, -0.52 - i * 0.075, 0.0)
		Build.part(k, Build.tube(0.0015, 0.0015, 0.08, 5), Build.paint("d8d0bc", 0.0, 0.9), at + Vector3(0, 0.03, 0))
		if i % 2 == 0:
			for s: float in [-1.0, 1.0]:
				Build.part(k, Build.ball(Vector3(0.05, 0.022, 0.008)), Build.paint(colors[(i / 2) % 4], 0.0, 0.8), at + Vector3(s * 0.024, 0, 0), Vector3(0, 0, s * 20))
	return k

static func _photograph(top: Node3D) -> void:
	var frame := Build.joint(top, "frame", Vector3(0, 0.12, 0), Vector3(-14, 0, 0))
	frame.add_child(photograph())

static func photograph() -> Node3D:
	var p := Node3D.new()
	Build.part(p, Build.block(Vector3(0.36, 0.25, 0.018), 0.006), Build.paint("5c3a22", 0.0, 0.5))
	var picture := QuadMesh.new()
	picture.size = Vector2(0.315, 0.205)
	var m := StandardMaterial3D.new()
	m.roughness = 0.35
	var path := "res://people/textures/crew.webp"
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	else:
		m.albedo_color = Color("b7a27c")
	Build.part(p, picture, m, Vector3(0, 0, -0.0098), Vector3(0, 180, 0))
	return p
