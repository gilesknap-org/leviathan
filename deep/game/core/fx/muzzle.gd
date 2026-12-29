extends MeshInstance3D
# One draw per firing muzzle. Each shot borrows a different jet of gas
# from the same atlas. No extra random calls in the firing loop.
const LIFE := 0.045
var _left := 0.0
var _shot := Vector4.ZERO

func setup(first_person: bool) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.34
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://core/fx/muzzle.gdshader")
	mat.set_shader_parameter(&"jets", load("res://core/fx/tex/flash.png"))
	mat.set_shader_parameter(&"depth", 0.33 if first_person else 1.0)
	quad.material = mat
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func fire(roll: float, width: float, arc := false) -> void:
	_left = LIFE
	scale = Vector3.ONE * width
	_shot = Vector4(floorf(fposmod(roll * 16.0, 16.0)), roll * TAU, 0.0, 0.19 if Settings.on(&"reduce_motion") else 1.0)
	set_instance_shader_parameter(&"plasma", arc)
	set_instance_shader_parameter(&"wide", width >= 1.45)
	set_instance_shader_parameter(&"shot", _shot)
	show()

func advance(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		hide()
		return
	_shot.z = 1.0 - _left / LIFE
	set_instance_shader_parameter(&"shot", _shot)
