class_name PilotLamp extends Node3D
# A small coloured lamp that a flag lights or puts out. With `along` it is one of a string that points the way.

@export var color := Color.WHITE
## Burns once this is set...
@export var when_flag := &""
## ...and until this is.
@export var until_flag := &""
## From then on it burns in this colour instead, if one is given.
@export var after := Color(0, 0, 0, 0)
@export var along := -1.0
@export var size := 0.045
## Light it throws, if any.
@export var reach := 0.0
@export var energy := 1.5

static var _glass: ShaderMaterial
static var _ball: SphereMesh

var _mesh := MeshInstance3D.new()
var _light: OmniLight3D

func _ready() -> void:
	if not _glass:
		_glass = ShaderMaterial.new()
		_glass.shader = load("res://world/shaders/pilot.gdshader")
		_ball = SphereMesh.new()
		_ball.radius = 1.0
		_ball.height = 2.0
		_ball.radial_segments = 16
		_ball.rings = 8
		_ball.material = _glass
	_mesh.mesh = _ball
	_mesh.scale = Vector3.ONE * size
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mesh.visibility_range_end = 70.0
	_mesh.set_instance_shader_parameter(&"along", along)
	add_child(_mesh)
	if reach > 0.0:
		_light = OmniLight3D.new()
		_light.omni_range = reach
		_light.position.z = -0.35
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 35.0
		add_child(_light)
	Game.flag_changed.connect(func(f: StringName, _v: Variant) -> void:
		if f == when_flag or f == until_flag:
			refresh())
	refresh()

func burning() -> bool:
	return (not when_flag or bool(Game.flag(when_flag))) and not (until_flag and bool(Game.flag(until_flag)))

func refresh() -> void:
	var on := burning()
	var tone := color
	if not on and after.a > 0.0 and until_flag and Game.flag(until_flag):
		on = true
		tone = after
	_mesh.set_instance_shader_parameter(&"colour", Vector3(tone.r, tone.g, tone.b))
	_mesh.set_instance_shader_parameter(&"lit", 1.0 if on else 0.0)
	if _light:
		_light.visible = on
		_light.light_color = tone
		_light.light_energy = energy
