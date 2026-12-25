class_name EngineAir
# Particles this level needs and the shared set does not have.

## Streaks and grit going up a pipe of air.
static func rising(radius: float, height: float, speed: float, count: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(count, 1)
	p.lifetime = height / speed
	p.preprocess = p.lifetime
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(radius * 0.8, 0.5, radius * 0.8)
	m.direction = Vector3.UP
	m.spread = 3.0
	m.initial_velocity_min = speed * 0.7
	m.initial_velocity_max = speed * 1.3
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 3.0
	m.scale_min = 0.4
	m.scale_max = 1.4
	p.process_material = m
	var streak := QuadMesh.new()
	streak.size = Vector2(0.035, 0.75)
	streak.material = _soft(Color(1.0, 0.90, 0.80, 0.22), true)
	p.draw_pass_1 = streak
	p.visibility_aabb = AABB(Vector3(-radius - 2, -1, -radius - 2), Vector3(radius * 2 + 4, height + 4, radius * 2 + 4))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Stones, scales and dust leaving the floor all round the camera, as everything lifts.
static func lifting() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 130
	p.lifetime = 3.4
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(11, 1.0, 11)
	m.direction = Vector3.UP
	m.spread = 20.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 3.4
	m.gravity = Vector3(0, 1.4, 0)
	m.angular_velocity_min = -160.0
	m.angular_velocity_max = 160.0
	m.particle_flag_rotate_y = true
	m.scale_min = 0.25
	m.scale_max = 1.5
	p.process_material = m
	var bit := SphereMesh.new()
	bit.radius = 0.05
	bit.height = 0.07
	bit.radial_segments = 5
	bit.rings = 2
	bit.material = Build.paint("5a4a44", 0.0, 0.9)
	p.draw_pass_1 = bit
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-16, -6, -16), Vector3(32, 24, 32))
	return p

static func _soft(tint: Color, upright: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = tint
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if upright else BaseMaterial3D.BILLBOARD_ENABLED
	return m
