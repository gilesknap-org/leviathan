class_name StandIn extends Node3D
# A person made in code, to stand where the artist's model will: right size, right silhouette, right
# colours, moving and talking. Joints are plain nodes, posed each frame.

const PEOPLE := {
	&"olwen": {tall = 1.68, wide = 0.62, girth = 1.28, skin = "c98f6e", hair = "7d7a74", top = "4b5f63", legs = "3f4e52", shoes = "3a2a1f", head = 1.04},
	&"kit": {tall = 1.86, wide = 0.42, girth = 0.80, skin = "a9714c", hair = "2b1d16", top = "b8702f", legs = "4a4238", shoes = "5b4630", head = 0.98},
	&"lamb": {tall = 1.58, wide = 0.44, girth = 0.92, skin = "e0b196", hair = "5a4634", top = "5c5f6e", legs = "50535f", shoes = "1f1c1b", head = 1.02},
	&"dobbs": {tall = 1.70, wide = 0.42, girth = 0.82, skin = "e2b9a0", hair = "d8d4ca", top = "7a3f38", legs = "59564c", shoes = "3b2c22", head = 1.0},
	&"anselm": {tall = 1.98, wide = 0.78, girth = 1.50, skin = "8a5a3c", hair = "3a2216", top = "2f6a62", legs = "3a3f45", shoes = "2a2320", head = 1.06},
	&"tully": {tall = 1.08, wide = 0.6, girth = 1.0, skin = "d9cdb0", hair = "000000", top = "d9cdb0", legs = "8e3a26", shoes = "2a2c2e", head = 1.0},
}
const LENGTHS := {&"wave": 1.9, &"listen": 1.6, &"startled": 1.2}

## Yaw and pitch of the head, radians.
var look := Vector2.ZERO
var mouth := 0.0
var id := &""

var _spec: Dictionary
var _j := {}
var _rest := {}
var _now := {}
var _clip := &"idle"
var _time := 0.0
var _clock := randf() * 20.0
var _lips: Node3D
var _lids: Array[Node3D] = []
var _blink := 2.0

static func make(who: StringName) -> StandIn:
	var out := StandIn.new()
	out.id = who
	out._spec = PEOPLE.get(who, PEOPLE[&"olwen"])
	if who == &"tully":
		out._build_robot()
	else:
		out._build_person()
	for key: StringName in out._j:
		out._rest[key] = (out._j[key] as Node3D).transform
		out._now[key] = Vector3.ZERO
	return out

func play(clip: StringName) -> float:
	_clip = clip
	_time = 0.0
	return LENGTHS.get(clip, 2.0)

func joint(key: StringName) -> Node3D:
	return _j.get(key)

# ---- shapes --------------------------------------------------------------

## A smooth body from rings of [height, half width, half depth, forward], bottom to top.
static func loft(rings: Array, sides := 18, square := 2.4) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var point := func(ring: Array, k: int) -> Vector3:
		var a := TAU * k / sides
		var c := cos(a)
		var s := sin(a)
		var r := pow(pow(absf(c), square) + pow(absf(s), square), -1.0 / square)
		return Vector3(c * r * ring[1], ring[0], s * r * ring[2] - (ring[3] if ring.size() > 3 else 0.0))
	for i in rings.size() - 1:
		for k in sides:
			var a: Vector3 = point.call(rings[i], k)
			var b: Vector3 = point.call(rings[i], k + 1)
			var c: Vector3 = point.call(rings[i + 1], k + 1)
			var d: Vector3 = point.call(rings[i + 1], k)
			for p: Vector3 in [a, b, c, a, c, d]:
				st.add_vertex(p)
	for end: int in [0, rings.size() - 1]:
		var ring: Array = rings[end]
		var middle := Vector3(0, ring[0], -(ring[3] if ring.size() > 3 else 0.0))
		for k in sides:
			var a: Vector3 = point.call(ring, k)
			var b: Vector3 = point.call(ring, k + 1)
			for p: Vector3 in ([middle, b, a] if end == 0 else [middle, a, b]):
				st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()

func _add(key: StringName, parent: StringName, at: Vector3, turned := Vector3.ZERO) -> Node3D:
	var node := Build.joint(_j[parent] if _j.has(parent) else self, String(key), at, turned)
	_j[key] = node
	return node

static func _cloth(color: String) -> Material:
	return Build.paint(color, 0.0, 0.92)

# ---- a person --------------------------------------------------------------

func _build_person() -> void:
	var h: float = _spec.tall / 1.75
	var g: float = _spec.girth
	var skin := Build.paint(_spec.skin, 0.0, 0.62)
	var top := _cloth(_spec.top)
	var legs := _cloth(_spec.legs)
	var hips := _add(&"hips", &"", Vector3(0, 0.93 * h, 0))
	Build.part(hips, loft([[-0.13, 0.13 * g, 0.115 * g], [-0.04, 0.165 * g, 0.135 * g], [0.10, 0.15 * g, 0.12 * g]]), legs)
	var chest := _add(&"spine", &"hips", Vector3(0, 0.08 * h, 0))
	var belly := 0.03 * (g - 0.9)
	Build.part(chest, loft([[-0.05, 0.155 * g, 0.125 * g, belly], [0.08, 0.158 * g, 0.13 * g, belly * 1.5], [0.24 * h, 0.17 * g, 0.125 * g, 0.012],
		[0.36 * h, 0.178 * g, 0.115 * g, 0.0], [0.43 * h, 0.14 * g, 0.09 * g, -0.012], [0.475 * h, 0.065 * g, 0.062, -0.012]]), top)
	_add(&"neck", &"spine", Vector3(0, 0.46 * h, 0.012))
	Build.part(_j[&"neck"], Build.tube(0.05 * sqrt(g), 0.058 * sqrt(g), 0.11), skin, Vector3(0, 0.03, 0))
	_build_head(skin)
	for s: float in [-1.0, 1.0]:
		var side := &"r" if s > 0.0 else &"l"
		var arm := _add(StringName("arm_" + side), &"spine", Vector3(s * 0.185 * lerpf(1.0, g, 0.85), 0.40 * h, 0.0), Vector3(3, 0, s * 7))
		var a := 0.052 * lerpf(1.0, g, 0.75)
		Build.part(arm, loft([[-0.29 * h, a * 0.8, a * 0.8], [-0.14 * h, a, a], [0.0, a * 1.12, a * 1.12], [0.045, a * 0.7, a * 0.7]], 12), top)
		var fore := _add(StringName("fore_" + side), StringName("arm_" + side), Vector3(0, -0.28 * h, 0), Vector3(12, 0, 0))
		var bare := id == &"olwen"
		Build.part(fore, loft([[-0.235 * h, a * 0.6, a * 0.56], [-0.08 * h, a * 0.9, a * 0.88], [0.02, a * 0.84, a * 0.84]], 12), skin if bare else top)
		if bare:
			Build.part(fore, Build.tube(a * 1.05, a * 1.0, 0.06), top, Vector3(0, -0.01, 0))
		var hand := _add(StringName("hand_" + side), StringName("fore_" + side), Vector3(0, -0.245 * h, 0))
		Build.part(hand, Build.ball(Vector3(0.052, 0.10, 0.085) * sqrt(g)), skin, Vector3(0, -0.035, 0))
		Build.part(hand, Build.ball(Vector3(0.026, 0.07, 0.03) * sqrt(g)), skin, Vector3(-s * 0.018, -0.02, -0.042), Vector3(-28, 0, 0))
		var leg := _add(StringName("leg_" + side), &"hips", Vector3(s * 0.088 * g, -0.06 * h, 0))
		var l := 0.078 * lerpf(1.0, g, 0.7)
		Build.part(leg, loft([[-0.42 * h, l * 0.78, l * 0.8], [-0.2 * h, l, l], [0.03, l * 1.12, l * 1.15]], 12), legs)
		var shin := _add(StringName("shin_" + side), StringName("leg_" + side), Vector3(0, -0.41 * h, 0))
		Build.part(shin, loft([[-0.40 * h, l * 0.62, l * 0.66], [-0.14 * h, l * 0.8, l * 0.86], [0.02, l * 0.8, l * 0.82]], 12), legs)
		var foot := _add(StringName("foot_" + side), StringName("shin_" + side), Vector3(0, -0.40 * h, 0))
		_shoe(foot, s)
	call("_dress_" + String(id))

func _shoe(foot: Node3D, s: float) -> void:
	if id == &"lamb" and s > 0.0:
		var green := Build.paint("3f5a34", 0.0, 0.35)
		Build.part(foot, loft([[-0.02, 0.062, 0.066], [0.2, 0.068, 0.07], [0.3, 0.075, 0.077]], 14), green)
		Build.part(foot, Build.ball(Vector3(0.105, 0.11, 0.27)), green, Vector3(0, -0.02, -0.06))
		return
	Build.part(foot, Build.ball(Vector3(0.1, 0.11, 0.27)), Build.paint(_spec.shoes, 0.0, 0.45), Vector3(0, -0.02, -0.055))
	Build.part(foot, Build.block(Vector3(0.094, 0.022, 0.25), 0.008), Build.paint("17130f", 0.0, 0.8), Vector3(0, -0.062, -0.055))

func _build_head(skin: Material) -> void:
	var k: float = _spec.head
	var head := _add(&"head", &"neck", Vector3(0, 0.085, 0))
	Build.part(head, loft([[-0.02, 0.035 * k, 0.04 * k, 0.03], [0.0, 0.055 * k, 0.062 * k, 0.022], [0.05, 0.072 * k, 0.085 * k, 0.012], [0.11, 0.079 * k, 0.098 * k, 0.002],
		[0.165, 0.076 * k, 0.096 * k, -0.004], [0.21, 0.056 * k, 0.074 * k, -0.008], [0.236, 0.02 * k, 0.03 * k, -0.01]], 20, 2.15), skin)
	Build.part(head, Build.ball(Vector3(0.026, 0.045, 0.04) * k), skin, Vector3(0, 0.092, -0.103 * k), Vector3(-14, 0, 0))
	for s: float in [-1.0, 1.0]:
		Build.part(head, Build.ball(Vector3(0.018, 0.055, 0.035) * k), skin, Vector3(s * 0.08 * k, 0.10, 0.012))
		var eye := Build.joint(head, "eye", Vector3(s * 0.031 * k, 0.123, -0.078 * k))
		Build.part(eye, Build.ball(Vector3(0.027, 0.021, 0.022) * k), Build.paint("efe9df", 0.0, 0.2))
		Build.part(eye, Build.ball(Vector3(0.0125, 0.0125, 0.008) * k), Build.paint("22160f", 0.0, 0.1), Vector3(0, 0, -0.0088 * k))
		var lid := Build.joint(eye, "lid")
		Build.part(lid, Build.ball(Vector3(0.03, 0.025, 0.0245) * k), skin, Vector3(0, 0.0125 * k, -0.0005))
		_lids.append(lid)
		Build.part(head, Build.block(Vector3(0.036, 0.008, 0.012) * k, 0.003), Build.paint(_spec.hair, 0.0, 0.9), Vector3(s * 0.032 * k, 0.149, -0.093 * k), Vector3(0, s * -14, s * -5))
	_lips = Build.joint(head, "lips", Vector3(0, 0.052, -0.087 * k))
	Build.part(_lips, Build.ball(Vector3(0.046, 0.013, 0.014) * k), Build.paint("5e2a22", 0.0, 0.6))

func _hair(rings: Array, color: String) -> void:
	Build.part(_j[&"head"], loft(rings, 18, 2.1), _cloth(color))

# ---- who they are ------------------------------------------------------------

func _dress_olwen() -> void:
	var scarf := _cloth("a8382f")
	_hair([[0.125, 0.087, 0.09, -0.028], [0.17, 0.088, 0.106, -0.012], [0.225, 0.068, 0.085, -0.014], [0.26, 0.02, 0.03, -0.018]], "a8382f")
	Build.part(_j[&"head"], Build.ball(Vector3(0.05, 0.045, 0.05)), scarf, Vector3(0, 0.10, 0.115))
	for s: float in [-1.0, 1.0]:
		Build.part(_j[&"head"], Build.ball(Vector3(0.03, 0.1, 0.02)), scarf, Vector3(s * 0.025, 0.055, 0.125), Vector3(12, 0, s * 18))
		for i in 4:
			Build.part(_j[&"head"], Build.ball(Vector3.ONE * 0.012), Build.paint("e8dcc0", 0.0, 0.9), Vector3(s * (0.02 + i * 0.018), 0.20 - i * 0.006, -0.088 + i * 0.012))
	var white := _cloth("cfc5ae")
	Build.part(_j[&"spine"], loft([[-0.09, 0.21, 0.172, 0.018], [0.08, 0.206, 0.172, 0.02], [0.13, 0.19, 0.166, 0.018]], 18), white)
	Build.part(_j[&"spine"], Build.block(Vector3(0.24, 0.26, 0.03), 0.012), white, Vector3(0, 0.22, -0.158), Vector3(-3, 0, 0))
	Build.part(_j[&"hips"], loft([[-0.42, 0.25, 0.20, 0.02], [-0.1, 0.225, 0.186, 0.012], [0.06, 0.208, 0.17, 0.012]], 18), white)
	Build.part(_j[&"hips"], loft([[0.0, 0.216, 0.178, 0.012], [0.035, 0.214, 0.178, 0.012]], 18), _cloth("8f8672"))
	_ladle(_j[&"hand_r"], Vector3(0, -0.05, -0.03), Vector3(-78, 0, 0))

func _ladle(on: Node3D, at: Vector3, turned: Vector3) -> void:
	var tool := Build.joint(on, "ladle", at, turned)
	Build.part(tool, Build.tube(0.006, 0.006, 0.34, 8), Build.paint("a9a39a", 0.9, 0.3), Vector3(0, -0.1, 0))
	Build.part(tool, Build.ball(Vector3(0.085, 0.05, 0.085)), Build.paint("a9a39a", 0.9, 0.3), Vector3(0, -0.28, -0.02))

func _dress_kit() -> void:
	_hair([[0.10, 0.088, 0.06, -0.05], [0.17, 0.094, 0.108, -0.012], [0.225, 0.082, 0.1, -0.006], [0.265, 0.04, 0.05, 0.0]], "2b1d16")
	var tuft := _cloth("2b1d16")
	for i in 9:
		var a := i * 0.7
		Build.part(_j[&"head"], Build.ball(Vector3(0.045, 0.06, 0.045)), tuft, Vector3(cos(a) * 0.065, 0.235 + 0.012 * sin(i * 2.3), sin(a) * 0.075), Vector3(sin(a) * 30, 0, -cos(a) * 30))
	var rim := Build.paint("2a1a10", 0.1, 0.35)
	for s: float in [-1.0, 1.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.028
		ring.outer_radius = 0.036
		ring.rings = 20
		ring.ring_segments = 8
		Build.part(_j[&"head"], ring, rim, Vector3(s * 0.036, 0.121, -0.107), Vector3(90, 0, 0))
		Build.part(_j[&"head"], Build.block(Vector3(0.006, 0.008, 0.11), 0.002), rim, Vector3(s * 0.074, 0.125, -0.055), Vector3(0, s * 5, 0))
	Build.part(_j[&"head"], Build.block(Vector3(0.022, 0.018, 0.016), 0.004), Build.paint("e8e2cf", 0.0, 0.8), Vector3(0, 0.124, -0.111))
	# Too many pencils.
	for i in 5:
		Build.part(_j[&"head"], Build.tube(0.0035, 0.0035, 0.15, 6), Build.paint(["d9a72e", "c0452f", "d9a72e", "3a6b8c", "d9a72e"][i], 0.0, 0.5),
			Vector3(0.082 - i * 0.004 if i < 3 else -0.084, 0.15 + i * 0.008, 0.02 + i * 0.012), Vector3(62 + i * 9, 0, 10 - i * 6))
	for i in 3:
		Build.part(_j[&"spine"], Build.tube(0.004, 0.004, 0.13, 6), Build.paint("d9a72e", 0.0, 0.5), Vector3(-0.07 - i * 0.014, 0.33, -0.10), Vector3(6, 0, 4 - i * 5))
	Build.part(_j[&"spine"], Build.block(Vector3(0.075, 0.08, 0.02), 0.006), _cloth("94561f"), Vector3(-0.075, 0.27, -0.098))
	# Charts across the back.
	for i in 3:
		Build.part(_j[&"spine"], Build.tube(0.026, 0.026, 0.72), Build.paint(["d8ceb2", "c9bd9b", "a9b7b4"][i], 0.0, 0.9), Vector3(0.03 * i - 0.03, 0.2 + 0.03 * i, 0.145 + (i % 2) * 0.03), Vector3(0, 0, 32 + i * 7))
	Build.part(_j[&"spine"], loft([[-0.02, 0.148, 0.114], [0.0, 0.15, 0.116], [0.012, 0.148, 0.114]], 18), Build.paint("3b2a1a", 0.0, 0.5))
	var chart := Build.joint(_j[&"hand_l"], "chart", Vector3(0, -0.05, -0.05), Vector3(-65, 0, 0))
	Build.part(chart, Build.block(Vector3(0.24, 0.32, 0.012), 0.003), Build.paint("7a5b38", 0.0, 0.7), Vector3(0.05, 0.0, 0))
	Build.part(chart, Build.block(Vector3(0.21, 0.28, 0.004), 0.001), Build.paint("e4dcc4", 0.0, 0.9), Vector3(0.05, 0.0, 0.009))
	Build.part(_j[&"hand_r"], Build.tube(0.004, 0.004, 0.16, 6), Build.paint("d9a72e", 0.0, 0.5), Vector3(0, -0.06, -0.05), Vector3(50, 0, 0))

func _dress_lamb() -> void:
	_hair([[0.09, 0.083, 0.06, -0.045], [0.16, 0.084, 0.095, -0.018], [0.20, 0.072, 0.09, -0.010], [0.236, 0.03, 0.05, -0.012]], "5a4634")
	var white := _cloth("d8d3c4")
	Build.part(_j[&"spine"], Build.block(Vector3(0.09, 0.3, 0.02), 0.008), white, Vector3(0, 0.27, -0.104), Vector3(-3, 0, 0))
	Build.part(_j[&"neck"], Build.tube(0.058, 0.064, 0.035), white, Vector3(0, 0.0, 0))
	Build.part(_j[&"spine"], loft([[0.05, 0.004, 0.006], [0.09, 0.024, 0.007], [0.36, 0.014, 0.007], [0.385, 0.019, 0.011], [0.41, 0.015, 0.01]], 10), _cloth("8c2f2a"), Vector3(0, 0, -0.118), Vector3(-3, 0, 0))
	for s: float in [-1.0, 1.0]:
		Build.part(_j[&"spine"], Build.block(Vector3(0.07, 0.3, 0.018), 0.008), _cloth("4e515f"), Vector3(s * 0.075, 0.25, -0.108), Vector3(-3, s * -10, s * 9))
	Build.part(_j[&"spine"], Build.block(Vector3(0.05, 0.03, 0.008), 0.003), Build.paint("b9892f", 0.8, 0.4), Vector3(-0.085, 0.33, -0.122))
	Build.part(_j[&"head"], Build.ball(Vector3(0.05, 0.011, 0.016)), _cloth("5a4634"), Vector3(0, 0.071, -0.096))
	var clip := Build.joint(_j[&"hand_l"], "clipboard", Vector3(0.02, -0.05, -0.06), Vector3(-60, 0, 0))
	Build.part(clip, Build.block(Vector3(0.23, 0.32, 0.01), 0.004), Build.paint("6b4a2b", 0.0, 0.6), Vector3(0.05, 0.02, 0))
	Build.part(clip, Build.block(Vector3(0.205, 0.28, 0.008), 0.001), Build.paint("e6e0ce", 0.0, 0.9), Vector3(0.05, 0.01, 0.008))
	Build.part(clip, Build.block(Vector3(0.08, 0.03, 0.014), 0.004), Build.paint("9a9c9c", 0.9, 0.3), Vector3(0.05, 0.165, 0.012))
	Build.part(_j[&"hand_r"], Build.tube(0.005, 0.005, 0.13, 6), Build.paint("1b2440", 0.2, 0.3), Vector3(0, -0.06, -0.05), Vector3(50, 0, 0))

func _dress_dobbs() -> void:
	# What is left of it goes round the sides.
	_hair([[0.085, 0.086, 0.07, -0.04], [0.135, 0.087, 0.085, -0.03], [0.165, 0.080, 0.078, -0.028]], "d8d4ca")
	for s: float in [-1.0, 1.0]:
		Build.part(_j[&"head"], Build.ball(Vector3(0.055, 0.02, 0.022)), _cloth("e4e0d6"), Vector3(s * 0.022, 0.068, -0.1), Vector3(0, 0, s * -16))
		var cup := Build.joint(_j[&"neck"], "cup", Vector3(s * 0.085, 0.0, -0.045), Vector3(0, 0, 90))
		Build.part(cup, Build.tube(0.038, 0.038, 0.03), Build.paint("1c1b1a", 0.1, 0.6))
		Build.part(cup, Build.tube(0.028, 0.028, 0.034), Build.paint("6d6f6e", 0.8, 0.4))
	var band := TorusMesh.new()
	band.inner_radius = 0.083
	band.outer_radius = 0.094
	Build.part(_j[&"neck"], band, Build.paint("1c1b1a", 0.3, 0.5), Vector3(0, 0.0, 0.0), Vector3(-14, 0, 0))
	var shirt := _cloth("cfd2c6")
	Build.part(_j[&"spine"], Build.block(Vector3(0.085, 0.3, 0.02), 0.008), shirt, Vector3(0, 0.26, -0.092), Vector3(-3, 0, 0))
	Build.part(_j[&"neck"], Build.tube(0.056, 0.062, 0.03), shirt)
	for i in 4:
		Build.part(_j[&"spine"], Build.ball(Vector3(0.018, 0.018, 0.01)), Build.paint("3a2a1c", 0.0, 0.4), Vector3(0.052, 0.08 + i * 0.075, -0.105))
	for s: float in [-1.0, 1.0]:
		Build.part(_j[&"spine"], Build.block(Vector3(0.075, 0.075, 0.018), 0.006), _cloth("6b352f"), Vector3(s * 0.085, 0.03, -0.104))

func _dress_anselm() -> void:
	_hair([[0.09, 0.09, 0.07, -0.045], [0.14, 0.09, 0.095, -0.02]], "3a2216")
	# Beard, then the hat with its bobble.
	Build.part(_j[&"head"], loft([[-0.115, 0.03, 0.02, 0.075], [-0.06, 0.075, 0.055, 0.055], [0.0, 0.092, 0.075, 0.032], [0.055, 0.092, 0.085, 0.012], [0.095, 0.088, 0.06, -0.01]], 18), _cloth("3a2216"))
	for i in 5:
		var y := 0.152 + i * 0.026
		var r: float = [0.094, 0.096, 0.088, 0.07, 0.044][i]
		Build.part(_j[&"head"], loft([[y - 0.016, r, r * 1.2, -0.004], [y, r * 1.03, r * 1.23, -0.004], [y + 0.014, r * 0.94, r * 1.13, -0.004]], 18), _cloth(["d8a23a", "b5442f", "d8a23a", "b5442f", "d8a23a"][i]))
	Build.part(_j[&"head"], Build.ball(Vector3.ONE * 0.06), _cloth("e8dfc8"), Vector3(0, 0.295, 0.004))
	# A jumper with a yoke of its own invention.
	for i in 3:
		var y := 0.30 + i * 0.045
		Build.part(_j[&"spine"], loft([[y, 0.272 - i * 0.012, 0.183 - i * 0.006, 0.004], [y + 0.02, 0.272 - i * 0.014, 0.183 - i * 0.007, 0.004]], 20), _cloth(["e2d3a8", "b5442f", "e2d3a8"][i]))
	Build.part(_j[&"hips"], loft([[0.0, 0.243, 0.198, 0.0], [0.05, 0.246, 0.2, 0.0]], 20), _cloth("28594f"))
	for s: float in [-1.0, 1.0]:
		var needle := Build.joint(_j[&"hand_r" if s > 0 else &"hand_l"], "needle", Vector3(-s * 0.03, -0.07, -0.04), Vector3(70, s * 52, 0))
		Build.part(needle, Build.tube(0.0045, 0.0045, 0.3, 6), Build.paint("c9b27a", 0.0, 0.4))
		Build.part(needle, Build.ball(Vector3.ONE * 0.016), Build.paint("a03224", 0.0, 0.4), Vector3(0, 0.15, 0))
	Build.part(_j[&"hand_l"], loft([[-0.32, 0.075, 0.012], [-0.16, 0.07, 0.016], [-0.06, 0.05, 0.014]], 14), _cloth("c9682f"), Vector3(0.09, 0.0, -0.09), Vector3(-10, 0, 0))

# ---- the robot -----------------------------------------------------------------

func _build_robot() -> void:
	var cream := Build.paint("cfc3a4", 0.35, 0.45)
	var red := Build.paint("8e3a26", 0.35, 0.5)
	var dark := Build.paint("3a3e41", 0.8, 0.45)
	var hips := _add(&"hips", &"", Vector3(0, 0.42, 0))
	var torso := _add(&"spine", &"hips", Vector3(0, 0.05, 0))
	Build.part(torso, loft([[-0.02, 0.17, 0.15], [0.04, 0.23, 0.2], [0.16, 0.25, 0.215]], 24, 3.0), red)
	Build.part(torso, loft([[0.162, 0.252, 0.217], [0.18, 0.252, 0.217]], 24, 3.0), Build.paint("e8e2d2", 0.1, 0.5))
	Build.part(torso, loft([[0.18, 0.25, 0.215], [0.3, 0.24, 0.205], [0.38, 0.19, 0.165], [0.41, 0.1, 0.09]], 24, 3.0), cream)
	Build.part(torso, Build.block(Vector3(0.15, 0.1, 0.02), 0.01), dark, Vector3(0.05, 0.26, -0.206))
	_add(&"neck", &"spine", Vector3(0, 0.40, -0.02))
	Build.part(_j[&"neck"], Build.tube(0.045, 0.05, 0.08), dark)
	var head := _add(&"head", &"neck", Vector3(0, 0.06, 0))
	Build.part(head, loft([[-0.02, 0.1, 0.08], [0.02, 0.15, 0.12], [0.12, 0.15, 0.12], [0.17, 0.09, 0.075]], 22, 2.8), cream)
	Build.part(head, Build.tube(0.07, 0.075, 0.07), dark, Vector3(0, 0.07, -0.13), Vector3(90, 0, 0))
	Build.part(head, Build.ball(Vector3(0.105, 0.105, 0.06)), Build.paint("8fe0ff", 0.0, 0.1, 1.6), Vector3(0, 0.07, -0.155))
	_lips = Build.joint(head, "voice", Vector3(0, 0.005, -0.12))
	Build.part(_lips, Build.block(Vector3(0.07, 0.012, 0.01), 0.004), Build.paint("ffb45a", 0.0, 0.3, 1.8))
	Build.part(head, Build.tube(0.004, 0.006, 0.2, 6), dark, Vector3(-0.1, 0.24, 0.02), Vector3(8, 0, 6))
	Build.part(head, Build.block(Vector3(0.07, 0.045, 0.004), 0.001), _cloth("b5442f"), Vector3(-0.075, 0.325, 0.03))
	for s: float in [-1.0, 1.0]:
		var side := &"r" if s > 0.0 else &"l"
		var arm := _add(StringName("arm_" + side), &"spine", Vector3(s * 0.285, 0.27, 0), Vector3(4, 0, s * 9))
		Build.part(arm, Build.ball(Vector3.ONE * 0.11), dark)
		Build.part(arm, Build.tube(0.035, 0.035, 0.22), cream, Vector3(0, -0.12, 0))
		var fore := _add(StringName("fore_" + side), StringName("arm_" + side), Vector3(0, -0.23, 0), Vector3(24, 0, 0))
		Build.part(fore, Build.ball(Vector3.ONE * 0.075), dark)
		Build.part(fore, Build.tube(0.045, 0.035, 0.2), red, Vector3(0, -0.1, 0))
		var hand := _add(StringName("hand_" + side), StringName("fore_" + side), Vector3(0, -0.21, 0))
		if s > 0.0:
			for t: float in [-1.0, 1.0]:
				Build.part(hand, Build.block(Vector3(0.018, 0.09, 0.04), 0.006), dark, Vector3(t * 0.026, -0.04, 0), Vector3(0, 0, t * 9))
		else:
			# The left wrench, which everything seems to want.
			Build.part(hand, Build.block(Vector3(0.03, 0.12, 0.022), 0.006), Build.paint("9aa0a2", 0.95, 0.3), Vector3(0, -0.05, 0))
			for t: float in [-1.0, 1.0]:
				Build.part(hand, Build.block(Vector3(0.02, 0.05, 0.022), 0.005), Build.paint("9aa0a2", 0.95, 0.3), Vector3(t * 0.026, -0.12, 0), Vector3(0, 0, t * 14))
		var leg := _add(StringName("leg_" + side), &"hips", Vector3(s * 0.12, 0.0, 0))
		Build.part(leg, Build.tube(0.04, 0.045, 0.18), dark, Vector3(0, -0.1, 0))
		var shin := _add(StringName("shin_" + side), StringName("leg_" + side), Vector3(0, -0.19, 0))
		Build.part(shin, Build.tube(0.05, 0.062, 0.17), red, Vector3(0, -0.08, 0))
		var foot := _add(StringName("foot_" + side), StringName("shin_" + side), Vector3(0, -0.18, 0))
		Build.part(foot, Build.block(Vector3(0.15, 0.09, 0.26), 0.025), dark, Vector3(0, -0.005, -0.03))

# ---- moving ----------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	_time += delta
	var p := {}
	var t := _clock
	# Everybody breathes and shifts their weight.
	p[&"spine"] = Vector3(sin(t * 1.5) * 0.9, sin(t * 0.37) * 2.0, sin(t * 0.53) * 1.2)
	p[&"hips"] = Vector3(0, 0, sin(t * 0.31) * 1.1)
	p[&"leg_l"] = Vector3(0, 0, -sin(t * 0.31) * 1.1)
	p[&"leg_r"] = Vector3(0, 0, -sin(t * 0.31) * 1.1)
	p[&"arm_l"] = Vector3(sin(t * 0.9) * 1.5, 0, 0)
	p[&"arm_r"] = Vector3(sin(t * 0.9 + 1.0) * 1.5, 0, 0)
	match _clip:
		&"work":
			call("_work_" + String(id) if has_method("_work_" + String(id)) else "_work", p, t)
		&"talk_a", &"talk_b":
			var beat := t * (2.1 if _clip == &"talk_a" else 1.5)
			var big: float = {&"kit": 1.5, &"anselm": 0.6, &"dobbs": 0.8}.get(id, 1.0)
			p[&"arm_r"] = Vector3(26 + sin(beat) * 9, 0, 4) * Vector3(big, 1, 1)
			p[&"fore_r"] = Vector3(48 + sin(beat * 1.3 + 0.6) * 22 * big, 0, 0)
			if _clip == &"talk_b" or id == &"kit":
				p[&"arm_l"] = Vector3(20 + sin(beat * 0.8 + 2.0) * 8 * big, 0, -5)
				p[&"fore_l"] = Vector3(44 + sin(beat * 1.1 + 1.0) * 16 * big, 0, 0)
			p[&"head"] = Vector3(sin(beat * 1.7) * 3.5, 0, sin(beat * 0.7) * 3.0)
			p[&"spine"] += Vector3(-2, sin(beat * 0.5) * 4.0, 0)
		&"listen":
			var nod := maxf(sin(t * 1.9), 0.0) * maxf(sin(t * 0.7), 0.0)
			p[&"head"] = Vector3(-nod * 9.0, 0, 5.0)
			p[&"spine"] += Vector3(-3, 0, 0)
			p[&"fore_r"] = Vector3(18, 0, 0)
			p[&"fore_l"] = Vector3(22, 0, 0)
		&"wave":
			var up := smoothstep(0.0, 0.25, _time) * (1.0 - smoothstep(1.4, 1.9, _time))
			p[&"arm_r"] = Vector3(20 * up, 0, 118 * up)
			p[&"fore_r"] = Vector3(20 * up, 0, (28 + sin(_time * 13.0) * 24) * up)
			p[&"head"] = Vector3(0, 0, -5 * up)
		&"startled":
			var jolt := smoothstep(0.0, 0.12, _time)
			p[&"spine"] = Vector3(6 * jolt, 0, 0)
			p[&"arm_l"] = Vector3(24 * jolt, 0, -14 * jolt)
			p[&"arm_r"] = Vector3(24 * jolt, 0, 14 * jolt)
			p[&"fore_l"] = Vector3(52 * jolt, 0, 0)
			p[&"fore_r"] = Vector3(52 * jolt, 0, 0)
		&"walk":
			var s := t * 5.2
			for side: Array in [[&"l", 0.0], [&"r", PI]]:
				var a: float = s + side[1]
				p[StringName("leg_" + side[0])] = Vector3(sin(a) * 26, 0, 0)
				p[StringName("shin_" + side[0])] = Vector3(-maxf(cos(a), 0.0) * 42, 0, 0)
				p[StringName("arm_" + side[0])] = Vector3(-sin(a) * 20, 0, 0)
	p[&"neck"] = p.get(&"neck", Vector3.ZERO) + Vector3(rad_to_deg(look.y) * 0.35, rad_to_deg(look.x) * 0.4, 0)
	p[&"head"] = p.get(&"head", Vector3.ZERO) + Vector3(rad_to_deg(look.y) * 0.65, rad_to_deg(look.x) * 0.6, 0)
	var blend := 1.0 - exp(-(16.0 if _clip in [&"startled", &"wave"] else 8.0) * delta)
	for key: StringName in _j:
		_now[key] = (_now[key] as Vector3).lerp(p.get(key, Vector3.ZERO), blend)
		(_j[key] as Node3D).basis = (_rest[key] as Transform3D).basis * Basis.from_euler((_now[key] as Vector3) * (PI / 180.0))
	if _lips:
		_lips.scale = Vector3(1.0 - mouth * 0.25, 1.0 + mouth * (3.4 if id != &"tully" else 1.5), 1.0)
	_blink -= delta
	if _blink < -0.14:
		_blink = randf_range(1.8, 5.5)
	var shut := 1.0 if _blink < 0.0 else (0.0 if _clip == &"startled" else 0.12)
	for lid in _lids:
		lid.position.y = lerpf(0.011, 0.0, shut) * float(_spec.head)
		lid.visible = shut > 0.05

func _work(_p: Dictionary, _t: float) -> void:
	pass

## Stirring, one hand on the hip.
func _work_olwen(p: Dictionary, t: float) -> void:
	p[&"arm_r"] = Vector3(38 + sin(t * 2.2) * 6, 0, cos(t * 2.2) * 9)
	p[&"fore_r"] = Vector3(58 + cos(t * 2.2) * 7, 0, 0)
	p[&"arm_l"] = Vector3(-16, 0, -34)
	p[&"fore_l"] = Vector3(14, 0, 76)
	p[&"spine"] += Vector3(-5, sin(t * 2.2) * 2.5, 0)
	p[&"head"] = Vector3(-14, 6, 0)

## Writing it down before it stops being true.
func _work_kit(p: Dictionary, t: float) -> void:
	var busy := smoothstep(-0.2, 0.2, sin(t * 0.6))
	p[&"arm_l"] = Vector3(34, 0, 6)
	p[&"fore_l"] = Vector3(62, 0, 16)
	p[&"arm_r"] = Vector3(36 + 30 * (1.0 - busy), 0, -4)
	p[&"fore_r"] = Vector3(72 + 28 * (1.0 - busy) + sin(t * 14.0) * 3.0 * busy, 0, -22 + sin(t * 3.0) * 8.0 * busy)
	p[&"head"] = Vector3(-22 * busy + 8 * (1.0 - busy), 0, 6 * (1.0 - busy))
	p[&"spine"] += Vector3(-6, 0, 0)

## A tick for everything. Then a look round for something else.
func _work_lamb(p: Dictionary, t: float) -> void:
	var tick := pow(maxf(sin(t * 1.4), 0.0), 6.0)
	p[&"arm_l"] = Vector3(28, 0, 4)
	p[&"fore_l"] = Vector3(66, 0, 20)
	p[&"arm_r"] = Vector3(30, 0, -4)
	p[&"fore_r"] = Vector3(70 - tick * 14, 0, -24 + tick * 10)
	p[&"head"] = Vector3(-18 + 16 * smoothstep(0.6, 0.9, sin(t * 0.43)), 18 * sin(t * 0.43) * smoothstep(0.6, 0.9, absf(sin(t * 0.43))), 0)

## One hand to an ear that has no phone on it, one on the dial.
func _work_dobbs(p: Dictionary, t: float) -> void:
	p[&"arm_r"] = Vector3(46, 0, -4)
	p[&"fore_r"] = Vector3(34, sin(t * 0.8) * 22, 0)
	p[&"arm_l"] = Vector3(42, 0, -30)
	p[&"fore_l"] = Vector3(112, 0, 30)
	p[&"spine"] += Vector3(-8, 0, 0)
	p[&"head"] = Vector3(-8 + sin(t * 0.5) * 4, 0, 10)

## Knit one, purl one.
func _work_anselm(p: Dictionary, t: float) -> void:
	var s := sin(t * 5.4)
	p[&"arm_l"] = Vector3(24 + s * 2, 0, 8)
	p[&"arm_r"] = Vector3(24 - s * 2, 0, -8)
	p[&"fore_l"] = Vector3(74 + s * 7, 0, 30)
	p[&"fore_r"] = Vector3(74 - s * 7, 0, -30)
	p[&"head"] = Vector3(-20, 0, sin(t * 0.4) * 4)
	p[&"spine"] += Vector3(-3, 0, 0)

func _work_tully(p: Dictionary, t: float) -> void:
	p[&"head"] = Vector3(sin(t * 0.6) * 5, sin(t * 0.35) * 14, 0)
