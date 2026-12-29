extends MeshInstance3D
# One short-lived mesh per splash. The crown, both wave fronts and flying
# drops share one material. No particle emitter seeds for a crossing shot.
static var _sheet: ArrayMesh
var _life: Tween

func _init() -> void:
	if not _sheet:
		_sheet = _build()
	mesh = _sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 1.4, 2))
	hide()

func start(at: Vector3, size: float) -> void:
	global_position = at
	scale = Vector3.ONE * size
	if _life:
		_life.kill()
	show()
	_age(0.0)
	_life = create_tween()
	_life.tween_method(_age, 0.0, 0.58, 0.58)
	_life.tween_callback(hide)

func _age(t: float) -> void:
	set_instance_shader_parameter(&"age", t)

static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 0 is the crown, 1 and 2 are the ripples, 3 is a drop with a tail.
	for layer in 4:
		var count := 48 if layer < 3 else 29
		for i in count:
			for corner: int in [0, 1, 2, 2, 1, 3]:
				var side := corner % 2
				var top := floorf(corner / 2.0)
				var u := float(i + (side if layer < 3 else 0)) / count
				st.set_uv(Vector2(u, layer))
				st.set_uv2(Vector2(side, top))
				st.add_vertex(Vector3(cos(u * TAU), top, sin(u * TAU)))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://core/fx/water_strike.gdshader")
	mat.render_priority = 1
	st.set_material(mat)
	return st.commit()
