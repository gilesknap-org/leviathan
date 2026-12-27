class_name CisternExhale extends CanvasLayer
# She breathes out. Air pours up out of the lake; stones, caps, spray and Marlow go with it, into white.

const LENGTH := 9.6
const PULL := 1.7	# the drawn breath before it
const RISE := 7.5

var player: Player
var time := 0.0
var _white := ColorRect.new()
var _things: Array[Dictionary] = []
var _spray: Array[GPUParticles3D] = []

func setup(who: Player) -> void:
	player = who
	layer = 5
	process_physics_priority = -2
	_white.color = Color(0.93, 0.97, 1.0, 0.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	var at := player.global_position
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("3c4448")
	stone.roughness = 0.5
	var pebble := SphereMesh.new()
	pebble.radial_segments = 7
	pebble.rings = 4
	pebble.material = stone
	for i in 90:
		var a := randf() * TAU
		var r := randf_range(1.6, 17.0)
		var m := MeshInstance3D.new()
		var cap := i % 6 == 0
		m.mesh = CisternRaft.cap_mesh(randf_range(0.18, 0.5)) if cap else pebble
		if cap:
			var skin := ShaderMaterial.new()
			skin.shader = load("res://levels/l3_cisterns/cap.gdshader")
			skin.set_shader_parameter("tint", randf())
			m.material_override = skin
		else:
			m.scale = Vector3(randf_range(0.08, 0.3), randf_range(0.05, 0.16), randf_range(0.08, 0.3))
		add_child(m)
		m.global_position = Vector3(at.x + cos(a) * r, maxf(at.y - 0.1, 22.8), at.z + sin(a) * r)
		_things.append({node = m, wait = PULL + 1.4 + r * 0.09 + randf() * 1.6, speed = 0.0, top = randf_range(5.0, 13.0), spin = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))})
	_spray.append(_jet(at, Vector3(14, 0.4, 12), 520, Vector2(0.012, 0.34), Color(0.22, 0.42, 0.5), 11.0))
	_spray.append(_jet(at, Vector3(18, 0.4, 16), 90, Vector2(2.6, 2.6), Color(0.09, 0.15, 0.18), 6.0))

func _jet(at: Vector3, box: Vector3, amount: int, size: Vector2, tone: Color, speed: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.direction = Vector3.UP
	m.spread = 9.0
	m.initial_velocity_min = speed * 0.6
	m.initial_velocity_max = speed * 1.5
	m.gravity = Vector3(0, 4.0, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.6
	m.turbulence_noise_scale = 4.0
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.disable_fog = true
	look.albedo_color = tone
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	if size.x > 1.0:
		look.albedo_texture = load("res://world/textures/noise/wisp.png")
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		look.proximity_fade_enabled = true
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.5
	look.distance_fade_max_distance = 2.5
	quad.material = look
	p.draw_pass_1 = quad
	if size.x < 1.0:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.amount = amount
	p.lifetime = 2.2
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-24, -2, -24), Vector3(48, 40, 48))
	add_child(p)
	p.global_position = Vector3(at.x, at.y, at.z + 5.0)
	return p

func _physics_process(delta: float) -> void:
	time += delta
	var blow := smoothstep(PULL + 1.2, PULL + 5.0, time)
	for p in _spray:
		if time > PULL + 1.0 and not p.emitting:
			p.emitting = true
	for t: Dictionary in _things:
		if time > t.wait:
			t.speed = move_toward(t.speed, t.top, delta * 5.0)
			var m: MeshInstance3D = t.node
			m.position += Vector3(sin(time + t.top) * 0.6, t.speed, cos(time * 0.8 + t.top) * 0.6) * delta
			m.rotation += t.spin * delta
	if is_instance_valid(player) and player.alive:
		if Coop.host and time > PULL + 1.0 and fmod(time, 0.35) < delta:
			Fx.shake(0.05 + 0.18 * blow, player.global_position, 30.0)
		if time > PULL + 2.6:
			var lift := smoothstep(PULL + 2.6, PULL + 6.0, time) * RISE
			var v := player.velocity
			player.motor.on_ground = false
			player.floor_snap_length = 0.0
			player.velocity = Vector3(v.x, maxf(v.y, move_toward(v.y, lift, 30.0 * delta)) + PlayerMotor.GRAVITY * delta, v.z)
	_white.color.a = smoothstep(LENGTH - 3.2, LENGTH - 0.3, time)
