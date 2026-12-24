class_name TopsideSmoke extends Node3D
# Breakfast, as seen from the other end of the beach: a thin column that leans with the wind. Origin at the chimney.

func _ready() -> void:
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_texture = load("res://world/textures/noise/wisp.png")
	tint.albedo_color = Color(0.93, 0.90, 0.88, 0.75)
	tint.vertex_color_use_as_albedo = true
	tint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tint.billboard_keep_scale = true
	tint.proximity_fade_enabled = true
	tint.proximity_fade_distance = 0.8
	tint.backlight_enabled = true
	tint.backlight = Color(0.6, 0.45, 0.32)
	var p := WorldEffect._emitter(110, 19.0, Vector3(0.05, 0.05, 0.05), Vector2(3.4, 3.4), tint)
	p.visibility_aabb = AABB(Vector3(-30, -2, -30), Vector3(60, 50, 60))
	p.preprocess = 19.0
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.UP
	m.spread = 3.0
	m.initial_velocity_min = 1.5
	m.initial_velocity_max = 1.9
	m.gravity = Vector3(0.045, 0.0, 0.028)
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.scale_min = 0.8
	m.scale_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.10))
	grow.add_point(Vector2(0.25, 0.45))
	grow.add_point(Vector2(1.0, 1.0))
	var sizes := CurveTexture.new()
	sizes.curve = grow
	m.scale_curve = sizes
	WorldEffect._fade(m, Color(1, 1, 1, 0.95), 0.04, 0.5)
	add_child(p)
