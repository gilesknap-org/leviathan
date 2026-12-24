class_name CisternPuddle extends MeshInstance3D
# Standing water in a hollow of the floor. `edge`: how far the water reaches in each direction round the middle, from reef.py.

@export var edge := PackedFloat32Array()
@export var drip := false

static var _still: ShaderMaterial
static var _dripped: ShaderMaterial

func _ready() -> void:
	if not _still:
		_still = ShaderMaterial.new()
		_still.shader = load("res://levels/l3_cisterns/puddle.gdshader")
		_dripped = _still.duplicate()
		_dripped.set_shader_parameter("drip", 1.0)
	var n := edge.size()
	var points := PackedVector3Array([Vector3.ZERO])
	var uv := PackedVector2Array([Vector2.ZERO])
	var index := PackedInt32Array()
	for ring: float in [0.6, 0.86, 1.06]:
		for i in n:
			var a := TAU * i / n
			points.append(Vector3(cos(a), 0, sin(a)) * edge[i] * ring)
			uv.append(Vector2(0, 1.0 if ring > 1.0 else 0.0))
	for i in n:
		var j := (i + 1) % n
		index.append_array([0, 1 + i, 1 + j])
		for k in 2:
			var a := 1 + k * n
			index.append_array([a + i, a + n + i, a + j, a + j, a + n + i, a + n + j])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = made
	material_override = _dripped if drip else _still
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visibility_range_end = 32.0
