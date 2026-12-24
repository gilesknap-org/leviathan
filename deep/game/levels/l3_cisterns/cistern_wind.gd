class_name CisternWind extends WindVolume
# The air that goes with the tide: `force` is the way it blows while the water rises; it turns when the water falls,
# and stands still for a few seconds at the top and bottom of every tide.

@export var motes := 1.0
@export var sound := true
var flow := 0.0
var _streaks: Array[GPUParticles3D] = []
var _hum: AudioStreamPlayer3D

func _ready() -> void:
	for sign_: float in [1.0, -1.0]:
		var p := GPUParticles3D.new()
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = size * 0.5
		m.direction = force.normalized() * sign_
		m.spread = 6.0
		m.initial_velocity_min = 4.0
		m.initial_velocity_max = 8.0
		m.gravity = Vector3.ZERO
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.8
		m.turbulence_noise_scale = 3.0
		m.scale_min = 0.5
		m.scale_max = 1.4
		p.process_material = m
		var quad := QuadMesh.new()
		quad.size = Vector2(0.012, 0.34)
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		look.albedo_color = Color(0.10, 0.22, 0.26)
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		look.distance_fade_min_distance = 0.4
		look.distance_fade_max_distance = 1.6
		quad.material = look
		p.draw_pass_1 = quad
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		p.amount = maxi(8, int(clampf(size.x * size.y * size.z * 0.05, 20.0, 160.0) * motes))
		p.lifetime = 1.6
		p.visibility_aabb = AABB(-size * 0.5 - Vector3.ONE * 4.0, size + Vector3.ONE * 8.0)
		p.emitting = false
		add_child(p)
		_streaks.append(p)
	if sound:
		_hum = CisternSound.loop("wind", self, -60.0, 14.0)

func _physics_process(delta: float) -> void:
	var fx := WorldFx.current
	flow = cos(fx.time * TAU / fx.tide_period) if fx and active else 0.0
	var next := smoothstep(0.42, 0.72, absf(flow))
	if (next > 0.35) != _on:
		_on = next > 0.35
		blowing.emit(_on)
	strength = move_toward(strength, next, delta)
	_streaks[0].emitting = strength > 0.3 and flow > 0.0
	_streaks[1].emitting = strength > 0.3 and flow < 0.0
	if _hum:
		_hum.volume_db = linear_to_db(maxf(strength, 0.001)) - 4.0
		_hum.pitch_scale = 1.0 if flow > 0.0 else 0.84
	if not is_instance_valid(_player):
		return
	Game.hearing_scale = lerpf(1.0, masks_noise, strength)
	if strength > 0.0:
		_player.motor.blow(force * strength * signf(flow), delta)
