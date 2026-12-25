class_name StormAir
# What the water, sky, rain, island and glass of the opening must agree on (storm_air.gdshaderinc), set in one place.

static var _all: Array[ShaderMaterial] = []

static func material(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	_all.append(m)
	return m

static func tell(what: StringName, value: Variant) -> void:
	for m in _all:
		m.set_shader_parameter(what, value)

static func forget() -> void:
	_all.clear()
