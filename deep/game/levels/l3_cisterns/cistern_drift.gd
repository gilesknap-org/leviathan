class_name CisternDrift extends MultiMeshInstance3D
# Small harmless things that move by themselves, all in the vertex shader: they keep out of the player's way.
# bells: lights that swim in the air over a pool. fry: a shoal in the water. moths: round one of Vance's lamps.

@export var kind := "bells"
@export var count := 10
@export var size := Vector3(8, 3, 8)
## 0 blue, 0.5 green, 1 coral.
@export var tint := 0.2

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = {bells = _bell, fry = _fry, moths = _moth}[kind].call()
	many.instance_count = count
	for i in count:
		var at := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * size
		if kind != "bells":
			at.x *= 0.15
			at.z *= 0.15
		var big: float = {bells = rng.randf_range(0.09, 0.24), fry = rng.randf_range(0.09, 0.17), moths = rng.randf_range(0.035, 0.06)}[kind]
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * big), at))
		var reach := rng.randf_range(0.5, 1.0) * minf(size.x, size.z) * (0.12 if kind == "bells" else 0.42)
		many.set_instance_custom_data(i, Color(rng.randf(), reach, rng.randf_range(0.7, 1.3), clampf(tint + rng.randfn(0.0, 0.08), 0.0, 1.0)))
	multimesh = many
	var skin := ShaderMaterial.new()
	skin.shader = load("res://levels/l3_cisterns/drift.gdshader")
	skin.set_shader_parameter("kind", {bells = 0, fry = 1, moths = 2}[kind])
	material_override = skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	custom_aabb = AABB(-size * 0.75 - Vector3.ONE, size * 1.5 + Vector3.ONE * 2.0)
	visibility_range_end = 60.0 if kind == "bells" else 26.0

static func _strip(points: PackedVector3Array, uv: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

## A dome and five trailing ribbons. UV.y: 0 crown, 1 rim, on to 2 at the end of a ribbon.
static func _bell() -> ArrayMesh:
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for j in 5:
		for i in 13:
			var a := TAU * i / 12.0
			var b := j / 4.0 * 1.75
			points.append(Vector3(cos(a) * sin(b), cos(b) * 0.8, sin(a) * sin(b)))
			uv.append(Vector2(i / 12.0, j / 4.0))
	for j in 4:
		for i in 12:
			var a := j * 13 + i
			index.append_array([a, a + 1, a + 13, a + 1, a + 14, a + 13])
	for n in 5:
		var a := TAU * n / 5.0
		var root := Vector3(cos(a), 0, sin(a)) * 0.6
		var across := Vector3(-sin(a), 0, cos(a)) * 0.05
		var first := points.size()
		for k in 6:
			for side: float in [-1.0, 1.0]:
				points.append(root * (1.0 - k * 0.08) + across * side * (1.0 - k * 0.15) + Vector3.DOWN * (0.05 + k * (0.45 + 0.08 * n)))
				uv.append(Vector2(0.5 + side * 0.5, 1.0 + k / 5.0))
			if k:
				var b := first + k * 2
				index.append_array([b - 2, b - 1, b, b - 1, b + 1, b])
	return _strip(points, uv, index)

## A sliver that looks towards -Z. UV.y: 0 nose to 1 tail.
static func _fry() -> ArrayMesh:
	var points := PackedVector3Array([Vector3(0, 0, -0.5), Vector3(0, 0.12, -0.12), Vector3(0.05, 0, -0.12), Vector3(0, -0.12, -0.12), Vector3(-0.05, 0, -0.12), Vector3(0, 0, 0.32), Vector3(0, 0.13, 0.55), Vector3(0, -0.13, 0.55)])
	var uv := PackedVector2Array([Vector2(0.5, 0), Vector2(1, 0.3), Vector2(0.5, 0.3), Vector2(0, 0.3), Vector2(0.5, 0.3), Vector2(0.5, 0.8), Vector2(1, 1), Vector2(0, 1)])
	return _strip(points, uv, PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 1, 5, 2, 1, 5, 3, 2, 5, 4, 3, 5, 1, 4, 5, 6, 7]))

## Two wings. UV.x: 0 at the body to 1 at the wing's tip.
static func _moth() -> ArrayMesh:
	var points := PackedVector3Array([Vector3(0, 0, -0.4), Vector3(0, 0, 0.4), Vector3(1, 0, -0.55), Vector3(0.7, 0, 0.55), Vector3(-1, 0, -0.55), Vector3(-0.7, 0, 0.55)])
	var uv := PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(1, 0), Vector2(1, 1)])
	return _strip(points, uv, PackedInt32Array([0, 2, 1, 2, 3, 1, 0, 1, 4, 4, 1, 5]))
