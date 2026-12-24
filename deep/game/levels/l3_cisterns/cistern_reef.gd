class_name CisternReef extends Node3D
# What grows on the rock beside one stop of a route: ruffled shelves with a fringe of threads, and tubes at the wall's
# foot that draw in when somebody comes close. Laid out by reef.py. No collision: it never reaches the walking line.

## Six numbers each: x, y, z, radius, yaw out of the wall, colour (0 blue, 0.5 green, 1 coral).
@export var shelves := PackedFloat32Array()
## Six numbers each: x, y, z, scale, yaw, colour.
@export var tubes := PackedFloat32Array()

const FAR := 42.0
const FRINGE_FROM := 0.27

static var _shelf: ArrayMesh
static var _fringe: ArrayMesh
static var _tube: ArrayMesh

func _ready() -> void:
	if not _shelf:
		_shelf = _shelf_mesh()
		_tube = _tube_mesh()
		_fringe = _fringe_mesh()
	_plant(_shelf, shelves, 0.0, FAR)
	_plant(_fringe, shelves, FRINGE_FROM, FAR * 0.8)
	_plant(_tube, tubes, 0.0, FAR * 0.7)

func _plant(mesh: ArrayMesh, rows: PackedFloat32Array, least: float, far: float) -> void:
	var picked: Array[int] = []
	for i in range(0, rows.size(), 6):
		if rows[i + 3] >= least:
			picked.append(i)
	if picked.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = picked.size()
	for k in picked.size():
		var i := picked[k]
		var seed_ := fposmod(rows[i] * 7.31 + rows[i + 2] * 3.17 + rows[i + 1], 1.0)
		var turn := Basis(Vector3.UP, rows[i + 4]) * Basis(Vector3.BACK, (seed_ - 0.5) * 0.3)
		many.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * rows[i + 3]), Vector3(rows[i], rows[i + 1], rows[i + 2])))
		many.set_instance_custom_data(k, Color(rows[i + 5], seed_, rows[i + 3], 0.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.extra_cull_margin = 0.5
	node.visibility_range_end = far
	node.visibility_range_end_margin = 4.0
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(node)

static func _skin() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://levels/l3_cisterns/reef.gdshader")
	m.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	return m

## The part of a thick ruffled plate that stands out of the wall, towards +Z. UV: angle, 0 middle to 1 rim to 2 below.
static func _shelf_mesh() -> ArrayMesh:
	var profile := [Vector2(0.1, 0.12), Vector2(0.35, 0.07), Vector2(0.6, 0.03), Vector2(0.8, 0.03), Vector2(0.92, 0.055), Vector2(0.985, 0.06), Vector2(1.0, 0.03), Vector2(0.96, -0.015), Vector2(0.8, -0.08), Vector2(0.5, -0.22), Vector2(0.12, -0.5)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 26
	for j in profile.size():
		for i in seg + 1:
			var a := lerpf(-1.75, 1.75, float(i) / seg)
			var p: Vector2 = profile[j]
			var r := p.x * (1.0 + p.x * p.x * (0.08 * sin(a * 2.0 + 0.7) + 0.06 * sin(a * 5.0) + 0.025 * sin(a * 13.0)))
			st.set_uv(Vector2(a / TAU, 2.0 * j / (profile.size() - 1)))
			st.add_vertex(Vector3(sin(a) * r, p.y + p.x * p.x * 0.05 * sin(a * 3.0 + 1.0), cos(a) * r))
	_stitch(st, profile.size(), seg)
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, _skin())
	return out

static func _stitch(st: SurfaceTool, rows: int, seg: int, first := 0) -> void:
	for j in rows - 1:
		for i in seg:
			var a := first + j * (seg + 1) + i
			var b := a + seg + 1
			for k: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(k)

static func _fringe_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var strands := []
	for i in 14:
		var a := rng.randf_range(-1.7, 1.7)
		var r := rng.randf_range(0.5, 0.93)
		strands.append([Vector3(sin(a) * r, 0.0, cos(a) * r), rng.randf_range(0.35, 1.5), 5])
	var out := CisternThreads.mesh(strands, 4)
	out.surface_set_material(0, CisternThreads.material(0.75))
	return out

## A handful of soft tubes on one root. UV: angle, 0 root to 1 lip to 2 inside.
static func _tube_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var profile := [Vector2(0.75, 0.0), Vector2(0.62, 0.35), Vector2(0.72, 0.75), Vector2(1.0, 0.97), Vector2(0.92, 1.0), Vector2(0.6, 0.9), Vector2(0.45, 0.55)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 9
	var first := 0
	for n in 7:
		var around := TAU * n / 6.0
		var foot := Vector3(cos(around), 0, sin(around)) * (rng.randf_range(0.16, 0.34) if n < 6 else 0.0)
		var tall := rng.randf_range(0.35, 0.85) if n < 6 else 1.05
		var wide := rng.randf_range(0.06, 0.10) if n < 6 else 0.11
		var lean := foot * rng.randf_range(0.3, 0.9)
		for j in profile.size():
			var p: Vector2 = profile[j]
			for i in seg + 1:
				var a := TAU * i / seg
				st.set_uv(Vector2(float(i) / seg, 2.0 * j / (profile.size() - 1)))
				st.set_color(Color(fposmod(n * 0.37, 1.0), p.y, 0))
				st.add_vertex(foot + lean * p.y * p.y + Vector3(cos(a) * p.x * wide, p.y * tall - 0.08, sin(a) * p.x * wide))
		_stitch(st, profile.size(), seg, first)
		first += profile.size() * (seg + 1)
	st.generate_normals()
	var out := st.commit()
	var skin := _skin()
	skin.set_shader_parameter("shy", 1.0)
	out.surface_set_material(0, skin)
	return out
