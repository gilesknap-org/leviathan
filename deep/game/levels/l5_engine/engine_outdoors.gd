class_name EngineOutdoors extends Node3D
# Evening over the island and the sea. Any camera that comes out into the open gets this sky, this sun and this water.

const SUN := Vector3(-0.97, 0.11, -0.12)
## How far the player's camera sees under the ground, and in the open. The card sorts lamps by depth in 32 steps of this length: the shorter, the
## fewer each point has to ask. The furthest sight inside is 144 m (test/sight.py).
const REACH_IN := 180.0
const REACH_OUT := 600.0

## Above this height, or this far west, is open air.
@export var above := 157.0
@export var sea_level := 132.0

var outside := false
var ocean: MeshInstance3D
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _fog := 0.0

func _ready() -> void:
	process_priority = 20
	var sky := Sky.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://levels/l5_engine/sunset_sky.gdshader")
	m.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
	m.set_shader_parameter(&"sun_dir", SUN)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 1.25
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.25
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.12
	_env.adjustment_contrast = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.2
	_env.ssao_enabled = true
	_env.fog_enabled = true
	_env.fog_light_color = Color("a86a5c")
	_env.fog_density = 0.0008
	_env.fog_sky_affect = 0.0
	_env.fog_sun_scatter = 0.12
	_sun.light_color = Color("ffa462")
	_sun.light_energy = 3.0
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 140.0
	_sun.light_angular_distance = 0.8
	_sun.look_at_from_position(Vector3.ZERO, -SUN)
	_sun.hide()
	add_child(_sun)
	ocean = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(7000, 7000)
	plane.subdivide_width = 220
	plane.subdivide_depth = 220
	ocean.mesh = plane
	var water := ShaderMaterial.new()
	water.shader = load("res://levels/l5_engine/ocean.gdshader")
	water.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
	water.set_shader_parameter(&"sun_dir", SUN)
	ocean.material_override = water
	ocean.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.hide()
	add_child(ocean)
	Settings.apply_environment(_env)

func _open(at: Vector3) -> bool:
	return at.y > above or at.x < -900.0

## How far the player's camera sees from here
func reach(at: Vector3) -> float:
	return REACH_OUT if _open(at) else REACH_IN

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var p := cam.global_position
	var now := _open(p)
	if now != outside:
		outside = now
		_sun.visible = now
		ocean.visible = now
		_fog = 1.0 if p.y < above + 8.0 else 0.0
	cam.environment = _env if now else null
	var level := Game.level as Level
	if level and level.player and cam == level.player.view.camera:
		cam.far = reach(p)
	if now:
		# Eyes used to the dark: it is far too bright at first.
		_fog = move_toward(_fog, 0.0, delta * 0.45)
		_env.tonemap_exposure = 1.25 + 4.5 * _fog * _fog
		RenderingServer.global_shader_parameter_set(&"gloom", Vector3(0.10, 0.065, 0.06))
		ocean.global_position = Vector3(snappedf(p.x, 32.0), sea_level, snappedf(p.z, 32.0))
