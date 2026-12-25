extends Node3D
# All eight hundred metres of her, for the ending: asleep under the island, up, once round to look, and down.
# Her clips are the sculptor's (tools/setpieces/leviathan.py). This adds what tells the eye how large she is: gulls, water that
# takes four seconds to fall off her, breath, the ring she sends out over the sea, a lamp still turning on her back.

const MODEL := preload("res://models/setpieces/leviathan.glb")
const BIRD := preload("res://levels/topside/shaders/bird.gdshader")
## Only she is lit by the light that comes back off the sea.
const HERS := 1 << 14
const NOISE := "res://levels/%s.ogg"
## Where they fly in her space, how wide, how many.
const FLOCKS := [[Vector3(20, 84, -10), 80.0, 44], [Vector3(30, 74, -250), 66.0, 60], [Vector3(190, 24, -130), 50.0, 16], [Vector3(-10, 30, 150), 70.0, 30],
	[Vector3(222, 13, -118), 42.0, 14], [Vector3(248, 17, -6), 30.0, 9]]

var water: ShaderMaterial
var _clips: AnimationPlayer
var _bones: Skeleton3D
var _iris: StandardMaterial3D
var _spill: GPUParticles3D
var _foam: GPUParticles3D
var _spout: GPUParticles3D
var _gulls: Array[ShaderMaterial] = []
var _lamp: MeshInstance3D
var _glass := StandardMaterial3D.new()
var _clock := 0.0

func _ready() -> void:
	var rig := MODEL.instantiate()
	add_child(rig)
	_clips = rig.find_children("*", "AnimationPlayer", true, false)[0]
	_bones = rig.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		m.layers = 1 | HERS
		m.custom_aabb = AABB(Vector3(-400, -600, -800), Vector3(800, 900, 1500))
		var look := m.get_active_material(0) as StandardMaterial3D
		if look and look.emission_enabled:
			_iris = look
	if _iris:
		_iris.emission = Color(0.28, 0.80, 1.20)
		_iris.albedo_color = Color(0.55, 0.92, 1.15)
	_clips.get_animation(&"sleep").loop_mode = Animation.LOOP_LINEAR
	_clips.play(&"sleep")
	var sea_light := DirectionalLight3D.new()
	sea_light.light_color = Color("9db4d8")
	sea_light.light_energy = 0.8
	sea_light.light_cull_mask = HERS
	add_child(sea_light)
	sea_light.look_at(sea_light.global_position + Vector3(-0.8, -0.35, -0.35))
	var head := _on_bone(&"head")
	# The wet of her eye
	var spark := OmniLight3D.new()
	spark.light_color = Color("c8fff4")
	spark.light_energy = 6.0
	spark.light_specular = 3.0
	spark.omni_range = 46.0
	spark.light_cull_mask = HERS
	head.add_child(spark)
	spark.position = Vector3(74, -36, -316)
	_spill = _spray(4200, 4.2, Vector2(1.7, 15.0), 0.42)
	var fall: ParticleProcessMaterial = _spill.process_material
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(50, 20, 66)
	fall.initial_velocity_max = 3.0
	head.add_child(_spill)
	_spill.position = Vector3(0, -62, -318)
	_foam = _spray(2200, 4.4, Vector2(24, 17), 0.30)
	var up: ParticleProcessMaterial = _foam.process_material
	up.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	up.emission_ring_axis = Vector3.UP
	up.emission_ring_radius = 74.0
	up.emission_ring_inner_radius = 42.0
	up.emission_ring_height = 2.0
	up.direction = Vector3.UP
	up.spread = 35.0
	up.initial_velocity_min = 3.0
	up.initial_velocity_max = 22.0
	add_child(_foam)
	_spout = _spray(700, 5.5, Vector2(15, 15), 0.34)
	var out: ParticleProcessMaterial = _spout.process_material
	out.direction = Vector3(0, 1, 0.15)
	out.spread = 8.0
	out.initial_velocity_min = 26.0
	out.initial_velocity_max = 50.0
	out.gravity = Vector3(3.0, -5.0, 0.0)
	out.damping_min = 5.0
	out.damping_max = 9.0
	head.add_child(_spout)
	_spout.position = Vector3(0, 6, -225)
	_birds()
	_lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.9
	ball.height = 1.8
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball.material = _glass
	_lamp.mesh = ball
	_on_bone(&"back").add_child(_lamp)
	_lamp.position = Vector3(31.4, 41.2, -18)

func _process(delta: float) -> void:
	_clock += delta
	# One turn in five seconds, as it has always been
	var turn := pow(maxf(cos(_clock * TAU / 5.0), 0.0), 40.0)
	_glass.albedo_color = Color(1.0, 0.86, 0.62) * (1.0 + 26.0 * turn)
	_lamp.scale = Vector3.ONE * (0.6 + turn)

## One breath in her sleep, and the sea lifts with it.
func breathe() -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "position:y", position.y + 2.6, 3.2)
	t.tween_property(self, "position:y", position.y, 3.8)
	_ring(Vector3.ZERO, 0.4, 0.72, 7.0)
	_swell(1.0, 3.4, 4.5)
	_hear(0.2, "l3_cisterns/audio/breath_out", -9.0, 0.62)

func rise() -> void:
	_clips.play(&"raise_head", 1.2)
	_foam.position = Vector3(0, 0, -285)
	_after(2.6, _foam.set.bind(&"emitting", true))
	_after(4.0, _spill.set.bind(&"emitting", true))
	_after(3.2, _ring.bind(Vector3(0, 0, -270), 0.02, 0.95, 13.0))
	_after(6.0, _swell.bind(1.25, 5.0, 9.0))
	_after(1.0, _startle)
	_hear(1.0, "topside/audio/gulls_up", -7.0, 1.0)
	_hear(4.2, "l5_engine/audio/flood", -7.0, 0.7)
	_hear(10.7, "l3_cisterns/audio/breath_out", 1.0, 0.8)
	_after(11.0, _blow.bind(1.8))
	create_tween().tween_property(_spill, "amount_ratio", 0.22, 9.0).set_delay(9.0)
	_after(13.5, _foam.set.bind(&"emitting", false))
	if _iris:
		create_tween().tween_property(_iris, "emission_energy_multiplier", 4.0, 3.0).set_delay(8.0)

func look_back() -> void:
	_clips.play(&"look_back", 0.4)
	_hear(5.2, "l4_fever/audio/breath_in", -9.0, 0.6)

func dive() -> void:
	_clips.play(&"dive", 0.4)
	_spill.emitting = false
	_foam.position = Vector3(0, 0, -300)
	_foam.amount_ratio = 1.0
	_after(2.2, _foam.set.bind(&"emitting", true))
	create_tween().tween_property(_foam, "position:z", 150.0, 9.0).set_delay(3.6).set_trans(Tween.TRANS_SINE)
	_after(14.4, _foam.set.bind(&"emitting", false))
	_after(3.6, _ring.bind(Vector3(0, 0, -260), 0.02, 0.6, 7.0))
	_after(11.4, _ring.bind(Vector3(0, 0, 130), 0.02, 1.0, 11.0))
	_after(5.0, _swell.bind(1.5, 6.0, 10.0))
	_after(8.0, _startle)
	_hear(1.4, "l5_engine/audio/rise", -6.0, 0.8)
	_hear(2.8, "l5_engine/audio/flood", -4.0, 0.62)
	_hear(2.4, "l5_engine/audio/goodbye", 0.0, 1.0, 16.0)
	_hear(8.2, "topside/audio/gulls_up", -9.0, 1.0)
	_hear(11.6, "l5_engine/audio/flood", -6.0, 0.8)
	_after(6.6, _lamp.hide)

func _after(seconds: float, what: Callable) -> void:
	create_tween().tween_callback(what).set_delay(seconds)

## Everything about her is heard from four hundred metres off: everywhere at once, and low.
func _hear(seconds: float, what: String, db: float, pitch: float, stay := 9.0) -> void:
	if not ResourceLoader.exists(NOISE % what):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(NOISE % what)
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = &"Sfx"
	add_child(p)
	_after(seconds, p.play)
	var gone := create_tween().set_parallel()
	gone.tween_property(p, "volume_db", -60.0, 3.0).set_delay(seconds + stay)

func _blow(seconds: float) -> void:
	_spout.emitting = true
	_after(seconds, _spout.set.bind(&"emitting", false))

func _startle() -> void:
	for g in _gulls:
		var t := create_tween()
		t.tween_method(func(v: float) -> void: g.set_shader_parameter(&"alarm", v), 0.0, 1.0, 2.0)
		t.tween_method(func(v: float) -> void: g.set_shader_parameter(&"alarm", v), 1.0, 0.0, 9.0)

## The ring the sea shader draws, from a place in her space.
func _ring(at: Vector3, from: float, to: float, seconds: float) -> void:
	var here := to_global(at)
	water.set_shader_parameter(&"wake_at", Vector2(here.x, here.z))
	create_tween().tween_method(func(v: float) -> void: water.set_shader_parameter(&"wake", v), from, to, seconds)

func _swell(height: float, up: float, down: float) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(func(v: float) -> void: water.set_shader_parameter(&"swell", v), 0.45, height, up)
	t.tween_method(func(v: float) -> void: water.set_shader_parameter(&"swell", v), height, 0.45, down)

## Something fixed to a bone, in which positions are those of her at rest.
func _on_bone(bone: StringName) -> Node3D:
	var held := BoneAttachment3D.new()
	_bones.add_child(held)
	held.bone_name = bone
	var frame := Node3D.new()
	held.add_child(frame)
	frame.transform = _bones.get_bone_global_rest(_bones.find_bone(bone)).affine_inverse()
	return frame

func _spray(amount: int, life: float, size: Vector2, thick: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.fixed_fps = 30
	p.visibility_aabb = AABB(Vector3(-400, -300, -400), Vector3(800, 600, 800))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var how := ParticleProcessMaterial.new()
	how.gravity = Vector3(0, -9.8, 0)
	how.scale_min = 0.5
	how.scale_max = 1.3
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, thick), Color(1, 1, 1, thick * 0.6), Color(1, 1, 1, 0)])
	how.color_ramp = fade
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.add_point(Vector2(0, 0.35))
	grow.curve.add_point(Vector2(1, 1))
	how.scale_curve = grow
	p.process_material = how
	var quad := QuadMesh.new()
	quad.size = size
	var mist := StandardMaterial3D.new()
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mist.billboard_keep_scale = true
	mist.vertex_color_use_as_albedo = true
	mist.albedo_color = Color(1.12, 0.80, 0.62)
	mist.proximity_fade_enabled = true
	mist.proximity_fade_distance = 9.0
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	mist.albedo_texture = soft
	quad.material = mist
	p.draw_pass_1 = quad
	return p

func _birds() -> void:
	var maker := TopsideBirds.new()
	var bird: ArrayMesh = maker.call("_bird")
	maker.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for f: Array in FLOCKS:
		var look := ShaderMaterial.new()
		look.shader = BIRD
		look.set_shader_parameter(&"spread", f[1])
		look.set_shader_parameter(&"speed", 11.0)
		_gulls.append(look)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = bird
		many.instance_count = f[2]
		for i in many.instance_count:
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, rng.randf_range(-16, 18), 0)))
			many.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 200, 400))
		add_child(node)
		node.position = f[0]
