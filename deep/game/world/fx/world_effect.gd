class_name WorldEffect extends Node3D
# Weather, drips, spores, steam and fog by kind. Built in code so every level shares one look.

@export var kind := "drip"
@export var amount := 1.0
@export var size := Vector3.ONE
@export var color := Color(0, 0, 0, 0)
@export var circuit := ""

var _parts: Array[GPUParticles3D] = []
var _follow := false
var _flash := 0.0
var _next_flash := 6.0
var _bolt: DirectionalLight3D

static func _dot(tint: Color, unshaded: bool, additive := false, stretch := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://world/textures/noise/dot.png")
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if stretch else BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	return m

static func _emitter(count: int, life: float, box: Vector3, quad: Vector2, mat: Material) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(count, 1)
	p.lifetime = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.gravity = Vector3.ZERO
	p.process_material = m
	var q := QuadMesh.new()
	q.size = quad
	q.material = mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(-box - Vector3.ONE * 3.0, box * 2.0 + Vector3.ONE * 6.0)
	return p

static func _fade(m: ParticleProcessMaterial, tint: Color, rise := 0.2, hold := 0.7) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, rise, hold, 1.0])
	var clear := Color(tint, 0.0)
	g.colors = PackedColorArray([clear, tint, tint, clear])
	var t := GradientTexture1D.new()
	t.gradient = g
	m.color_ramp = t

## Fine dust that only shows where light falls on it.
static func motes(count: int) -> GPUParticles3D:
	var p := _emitter(count, 9.0, Vector3(7, 3, 7), Vector2(0.018, 0.018), _dot(Color(0.75, 0.72, 0.66, 0.55), false))
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3(0.3, -0.2, 0.1)
	m.spread = 180.0
	m.initial_velocity_min = 0.01
	m.initial_velocity_max = 0.07
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.12
	m.turbulence_noise_scale = 3.0
	m.scale_min = 0.5
	m.scale_max = 1.6
	_fade(m, Color.WHITE)
	p.preprocess = 6.0
	return p

## A one-shot sift of dust from a ceiling.
static func dust_fall() -> GPUParticles3D:
	var p := _emitter(70, 2.6, Vector3(0.7, 0.02, 0.25), Vector2(0.05, 0.05), _dot(Color(0.62, 0.58, 0.52, 0.34), false))
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.65
	var m: ParticleProcessMaterial = p.process_material
	m.gravity = Vector3(0, -1.1, 0)
	m.damping_min = 0.3
	m.damping_max = 0.9
	m.initial_velocity_max = 0.12
	m.spread = 180.0
	m.scale_min = 0.25
	m.scale_max = 1.5
	_fade(m, Color.WHITE, 0.05, 0.5)
	return p

func _add(p: GPUParticles3D) -> GPUParticles3D:
	add_child(p)
	_parts.append(p)
	p.amount_ratio = Quality.get_value("particles")
	return p

func _ready() -> void:
	add_to_group(&"world_quality")
	if circuit:
		add_to_group("circuit_" + circuit)
		visible = false
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	match kind:
		"rain": _rain()
		"rain_column": _rain_column()
		"drip": _drip()
		"spores": _spores()
		"steam": _steam()
		"sparks": _sparks()
		"embers": _embers()
		"fog": _fog()
		"shaft": _shaft()
		"beam": _shaft(1.0)
		"haze": _haze()
		"waterfall": _waterfall()
	set_process(kind in ["rain"])

func power(on: bool, _delay := 0.0) -> void:
	visible = on

func quality_changed() -> void:
	for p in _parts:
		p.amount_ratio = Quality.get_value("particles")

func _tone(fallback: Color) -> Color:
	return color if color.a > 0.0 else fallback

func _rain_sheet(count: int, box: Vector3, speed: float, slant: Vector3, alpha: float) -> GPUParticles3D:
	var mat := _dot(Color(0.62, 0.74, 0.86, alpha), true, true, false)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 0.8
	mat.distance_fade_max_distance = 3.0
	var p := _emitter(count, box.y * 2.0 / speed, box, Vector2(0.006, 0.62), mat)
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var m: ParticleProcessMaterial = p.process_material
	m.emission_box_extents = Vector3(box.x, 0.5, box.z)
	m.emission_shape_offset = Vector3(0, box.y, 0)
	m.direction = (Vector3.DOWN + slant).normalized()
	m.spread = 1.5
	m.initial_velocity_min = speed * 0.9
	m.initial_velocity_max = speed * 1.1
	m.scale_min = 0.45
	m.scale_max = 1.0
	p.visibility_aabb = AABB(-box - Vector3.ONE * 2, box * 2.0 + Vector3.ONE * 4)
	return p

## Follows the camera. Height-field collision keeps it out of doorways and off dry floors. size: the area covered.
func _rain() -> void:
	_follow = true
	var near := _add(_rain_sheet(int(2600 * amount), Vector3(11, 8, 11), 17.0, Vector3(0.24, 0, 0.13), 0.42))
	(near.process_material as ParticleProcessMaterial).collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	# A splash only where a drop has struck something: never a dot hanging in the air
	var mat := _dot(Color(0.6, 0.72, 0.8, 0.34), true, true)
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.2
	mat.distance_fade_max_distance = 3.5
	var splash := _emitter(int(900 * amount), 0.16, Vector3(11, 8, 11), Vector2(0.05, 0.022), mat)
	splash.name = "Splash"
	add_child(splash)
	_parts.append(splash)
	var m: ParticleProcessMaterial = splash.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	m.scale_curve = _ramp([0.3, 1.0])
	_fade(m, Color.WHITE, 0.1, 0.3)
	near.sub_emitter = near.get_path_to(splash)
	var falling := near.process_material as ParticleProcessMaterial
	falling.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	falling.sub_emitter_amount_at_collision = 1
	var field := GPUParticlesCollisionHeightField3D.new()
	field.size = size
	field.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	field.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(field)
	field.top_level = true
	field.global_position = global_position
	_bolt = DirectionalLight3D.new()
	_bolt.light_color = Color(0.7, 0.8, 1.0)
	_bolt.light_energy = 0.0
	_bolt.visible = false
	_bolt.rotation_degrees = Vector3(-38, 200, 0)
	add_child(_bolt)

func _ramp(points: Array) -> CurveTexture:
	var c := Curve.new()
	for i in points.size():
		c.add_point(Vector2(float(i) / (points.size() - 1), points[i]))
	var t := CurveTexture.new()
	t.curve = c
	return t

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or not _follow:
		return
	var inside := not AABB(global_position - size * 0.5, size).has_point(cam.global_position)
	for p in _parts:
		p.visible = not inside
	if not inside:
		_parts[0].global_position = cam.global_position + Vector3(0, 2.5, 0) - cam.global_basis.z * Vector3(5, 0, 5)
		_parts[1].global_position = _parts[0].global_position
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = randf_range(9.0, 26.0)
		_flash = 1.0
	_flash = maxf(0.0, _flash - delta * 2.2)
	var f := _flash * _flash * (0.4 + 0.6 * LightFixture._noise(_flash * 26.0))
	_bolt.visible = f > 0.01 and not inside
	_bolt.light_energy = f * 1.6
	var fx := WorldFx.current
	if fx:
		fx.dusty(inside)
	if fx and fx.environment and fx.environment.environment.sky:
		(fx.environment.environment.sky.sky_material as ShaderMaterial).set_shader_parameter(&"flash", f)

## Rain or a leak falling down a hole. size: half width, fall height, half depth.
func _rain_column() -> void:
	var p := _add(_rain_sheet(int(260 * amount), Vector3(size.x, size.y * 0.5, size.z), 11.0, Vector3.ZERO, 0.30))
	p.position.y = -size.y * 0.5
	var s := _add(_emitter(int(90 * amount), 0.3, Vector3(size.x, 0.03, size.z), Vector2(0.06, 0.06), _dot(Color(0.6, 0.72, 0.8, 0.35), true, true)))
	s.position.y = -size.y + 0.04
	_fade(s.process_material, Color.WHITE, 0.1, 0.3)

func _drip() -> void:
	var p := _add(_emitter(maxi(1, int(3 * amount)), 1.1 * maxf(0.4, sqrt(size.y / 5.0)), Vector3(size.x * 0.4, 0.01, size.z * 0.4), Vector2(0.012, 0.10), _dot(Color(0.75, 0.85, 0.9, 0.55), true, true, true)))
	p.explosiveness = 0.0
	p.randomness = 1.0
	(p.process_material as ParticleProcessMaterial).gravity = Vector3(0, -9.8, 0)

func _spores() -> void:
	var tint := _tone(Color(0.35, 0.95, 0.75))
	var p := _add(_emitter(int(90 * amount), 11.0, size, Vector2(0.03, 0.03), _dot(tint, true, true)))
	var m: ParticleProcessMaterial = p.process_material
	m.initial_velocity_max = 0.08
	m.spread = 180.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.3
	m.scale_min = 0.4
	m.scale_max = 1.5
	_fade(m, Color(1, 1, 1, 0.8), 0.3, 0.6)
	p.preprocess = 9.0

func _steam() -> void:
	var mat := _dot(_tone(Color(0.62, 0.64, 0.62, 0.16)), false)
	mat.albedo_texture = load("res://world/textures/noise/wisp.png")
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.6
	var p := _add(_emitter(int(26 * amount), 2.4, Vector3(0.05, 0.05, 0.05), Vector2(0.9, 0.9), mat))
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.FORWARD
	m.spread = 12.0
	m.initial_velocity_min = 1.2 * size.x
	m.initial_velocity_max = 2.2 * size.x
	m.damping_min = 0.8
	m.damping_max = 1.4
	m.gravity = Vector3(0, 0.6, 0)
	m.angle_max = 360.0
	m.scale_curve = _ramp([0.15, 0.8, 1.4])
	_fade(m, Color.WHITE, 0.1, 0.35)
	p.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))

func _sparks() -> void:
	var p := _add(_emitter(int(24 * amount), 0.7, Vector3.ONE * 0.03, Vector2(0.012, 0.09), _dot(Color(1.0, 0.62, 0.25) * 3.0, true, true, true)))
	p.explosiveness = 0.92
	p.randomness = 0.8
	p.lifetime = 2.8
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3(0, -0.3, -1)
	m.spread = 50.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 3.6
	m.gravity = Vector3(0, -7, 0)
	_fade(m, Color.WHITE, 0.01, 0.12)

func _embers() -> void:
	var p := _add(_emitter(int(50 * amount), 6.0, size, Vector2(0.025, 0.025), _dot(_tone(Color(1.0, 0.45, 0.12)) * 2.0, true, true)))
	var m: ParticleProcessMaterial = p.process_material
	m.gravity = Vector3(0, 0.12, 0)
	m.initial_velocity_max = 0.2
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.5
	_fade(m, Color.WHITE)
	p.preprocess = 5.0

func _fog() -> void:
	var f := FogVolume.new()
	f.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	f.size = size * 2.0
	var m := FogMaterial.new()
	m.density = 0.12 * amount
	m.albedo = _tone(Color(0.7, 0.75, 0.75))
	m.edge_fade = 0.7
	m.height_falloff = 0.3
	f.material = m
	add_child(f)

## A visible cone of light. size: radius at top, length, radius at foot. Aim it with the node's rotation (down by default).
## tail: 1 lets the light die away before its far end, for a beam that meets nothing.
func _shaft(tail := 0.0) -> void:
	var c := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.x
	mesh.bottom_radius = size.z
	mesh.height = size.y
	mesh.cap_top = false
	mesh.cap_bottom = false
	mesh.radial_segments = 28
	var m := ShaderMaterial.new()
	m.shader = load("res://world/shaders/shaft.gdshader")
	m.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	m.set_shader_parameter("color", _tone(Color(0.6, 0.75, 0.9)))
	m.set_shader_parameter("energy", 0.22 * amount)
	m.set_shader_parameter("tail", tail)
	mesh.material = m
	c.mesh = mesh
	c.position.y = -size.y * 0.5
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)

func _haze() -> void:
	var c := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size.x, size.y)
	var m := ShaderMaterial.new()
	m.shader = load("res://world/shaders/haze.gdshader")
	m.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	m.set_shader_parameter("strength", 0.012 * amount)
	q.material = m
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)

func _waterfall() -> void:
	var fall := size.y
	var mat := _dot(_tone(Color(0.62, 0.72, 0.75, 0.22)), false, false, true)
	mat.albedo_texture = load("res://world/textures/noise/wisp.png")
	var p := _add(_emitter(int(110 * amount), sqrt(fall * 2.0 / 9.8), Vector3(size.x, 0.05, size.z), Vector2(0.22, 1.1), mat))
	(p.process_material as ParticleProcessMaterial).gravity = Vector3(0, -9.8, 0)
	p.visibility_aabb = AABB(Vector3(-size.x - 1, -fall - 1, -size.z - 1), Vector3(size.x * 2 + 2, fall + 2, size.z * 2 + 2))
	var mist := _dot(Color(0.6, 0.68, 0.7, 0.10), false)
	mist.albedo_texture = load("res://world/textures/noise/wisp.png")
	var s := _add(_emitter(int(24 * amount), 1.8, Vector3(size.x * 1.3, 0.1, size.z * 1.6), Vector2(1.5, 1.5), mist))
	s.position.y = -fall
	var m: ParticleProcessMaterial = s.process_material
	m.initial_velocity_max = 0.6
	m.angle_max = 360.0
	_fade(m, Color.WHITE)
