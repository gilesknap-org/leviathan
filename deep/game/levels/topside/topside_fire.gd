class_name TopsideFire extends Node3D
# The campfire everybody on the island steers by: flames, sparks, a warm light that never sits still, and the smoke.

var _light := OmniLight3D.new()
var _time := 0.0

func _ready() -> void:
	_flames()
	_sparks()
	var smoke := TopsideSmoke.new()
	smoke.position.y = 0.7
	add_child(smoke)
	_light.position.y = 0.6
	_light.light_color = Color("ff9540")
	_light.omni_range = 6.5
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	add_child(_light)

func _process(delta: float) -> void:
	_time += delta
	_light.light_energy = 2.4 + 0.5 * sin(_time * 9.1) + 0.35 * sin(_time * 15.7 + 1.0)

func _paint(texture: String, color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(texture)
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	return m

func _flames() -> void:
	var p := WorldEffect._emitter(34, 0.75, Vector3(0.20, 0.03, 0.20), Vector2(0.42, 0.62), _paint("res://core/fx/tex/smoke_1.png", Color(1.0, 0.42, 0.10, 0.85)))
	p.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 3, 2))
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.UP
	m.spread = 7.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.35
	m.gravity = Vector3(0.25, 0.5, 0.15)
	m.angle_max = 360.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.75))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1.0, 0.15))
	var sizes := CurveTexture.new()
	sizes.curve = shrink
	m.scale_curve = sizes
	WorldEffect._fade(m, Color(1, 1, 1, 0.9), 0.1, 0.4)
	add_child(p)

func _sparks() -> void:
	var p := WorldEffect._emitter(14, 2.2, Vector3(0.18, 0.05, 0.18), Vector2(0.022, 0.022), _paint("res://core/fx/tex/dot.png", Color(2.2, 0.9, 0.25)))
	p.visibility_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(5, 5, 5))
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.UP
	m.spread = 14.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.7
	m.gravity = Vector3(0.3, 0.1, 0.2)
	WorldEffect._fade(m, Color.WHITE, 0.05, 0.5)
	add_child(p)
