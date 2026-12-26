class_name EngineHeartCut
# Gives the sculptor's heart this level's skin shader, with openings where people walk (heart_real.gdshader), and keeps the foot of
# the level's own heart under it, so that what stops a shot down at the ring can be seen.

static var on := true

## Along the vessels, a metre or so over the floor; then the first draught; then the two bridges of the crown.
const WAYS: Array[Array] = [
	[2.3, Vector3(-44, 33, -13.5), Vector3(-31, 34, -10.6), Vector3(-20, 34.3, -8.2), Vector3(-13, 34, -7.6), Vector3(-8.5, 33.7, -9.4), Vector3(-3, 33.6, -11), Vector3(3, 33.6, -11), Vector3(7, 33.4, -10), Vector3(9, 32.6, -18), Vector3(12.5, 29.8, -29), Vector3(16, 27.2, -42)],
	[2.9, Vector3(17.5, 18, 2.9), Vector3(17.5, 42, 2.9), Vector3(9, 42, 3)],
	[2.2, Vector3(17.3, 40.5, -36.4), Vector3(13.5, 41.2, -25), Vector3(8.6, 41.2, -12.3)],
	[2.2, Vector3(-1.2, 41.2, -12.4), Vector3(-1, 42.6, -22), Vector3(0, 44, -39)],
]
const DECK_LO := Vector3(-7.4, 39.3, -13.4)
const DECK_HI := Vector3(12.3, 60.0, 8.8)
## Height of the foot that stays.
const FOOT := 6.6

static func skin(painted: StandardMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://levels/l5_engine/heart_real.gdshader")
	m.set_shader_parameter(&"albedo_map", painted.albedo_texture)
	m.set_shader_parameter(&"normal_map", painted.normal_texture)
	m.set_shader_parameter(&"orm_map", painted.roughness_texture)
	m.set_shader_parameter(&"emission_map", painted.emission_texture)
	m.set_shader_parameter(&"flesh_map", load("res://world/textures/flesh/albedo.webp"))
	m.set_shader_parameter(&"flesh_nrh", load("res://world/textures/flesh/nrh.webp"))
	m.set_shader_parameter(&"emission", painted.emission)
	m.set_shader_parameter(&"emission_adds", painted.emission_operator == BaseMaterial3D.EMISSION_OP_ADD)
	return _open(m)

## What her still shadow wears.
static func shade() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://levels/l5_engine/heart_shade.gdshader")
	return _open(m)

static func _open(m: ShaderMaterial) -> ShaderMaterial:
	var from := PackedVector4Array()
	var to := PackedVector3Array()
	for way in WAYS:
		for i in range(1, way.size() - 1):
			var a: Vector3 = way[i]
			from.append(Vector4(a.x, a.y, a.z, way[0]))
			to.append(way[i + 1])
	m.set_shader_parameter(&"cuts", from.size())
	from.resize(20)
	to.resize(20)
	m.set_shader_parameter(&"cut_from", from)
	m.set_shader_parameter(&"cut_to", to)
	m.set_shader_parameter(&"box_lo", DECK_LO)
	m.set_shader_parameter(&"box_hi", DECK_HI)
	return m

## Only the foot of the level's own mesh. Returns its material, which must be kept in step with her other skin.
static func foot(own: MeshInstance3D, like: ShaderMaterial) -> ShaderMaterial:
	var m: ShaderMaterial = like.duplicate()
	m.set_shader_parameter(&"top", FOOT)
	own.material_override = m
	own.show()
	return m
