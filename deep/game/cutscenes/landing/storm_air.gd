class_name StormAir
# What the water, sky, rain, island and glass of the opening must agree on (storm_air.gdshaderinc), set in one place.

static var _all: Array[ShaderMaterial] = []
## All that has been told, for materials that are made later.
static var _told := {}

static func material(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for what: StringName in _told:
		m.set_shader_parameter(what, _told[what])
	_all.append(m)
	return m

static func tell(what: StringName, value: Variant) -> void:
	_told[what] = value
	for m in _all:
		m.set_shader_parameter(what, value)

static func forget() -> void:
	_all.clear()
	_told.clear()
