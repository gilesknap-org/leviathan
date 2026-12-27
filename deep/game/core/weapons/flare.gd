class_name Flare extends RigidBody3D
# A burning flare. Skitters keep out of `reach`; stalkers come to look at the hiss.

var burn_time := 20.0
var reach := 5.5
var incendiary := false
var thrower: Node3D
var lit := true

var _age := 0.0
var _tick := 0.0
var _landed := false
var _light := OmniLight3D.new()
var _sparks: GPUParticles3D
var _core := MeshInstance3D.new()
var _sound: Node

func _ready() -> void:
	add_to_group(&"flare")
	collision_layer = Layers.DEBRIS
	collision_mask = Layers.WORLD
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	mass = 0.3
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	angular_damp = 2.5
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 0.25
	bounce.friction = 0.9
	physics_material_override = bounce
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.03
	capsule.height = 0.24
	shape.shape = capsule
	add_child(shape)
	var body := MeshInstance3D.new()
	body.mesh = Build.tube(0.018, 0.018, 0.2)
	body.material_override = Build.paint("a03224", 0.0, 0.6)
	add_child(body)
	_core.mesh = Build.tube(0.012, 0.02, 0.05)
	_core.position.y = 0.12
	_core.material_override = Fx._glow(Color("ff7a4a"), 9.0)
	add_child(_core)
	_light.light_color = Color("ff6a3c")
	_light.omni_range = reach * 2.6
	_light.omni_attenuation = 1.3
	_light.shadow_enabled = true
	_light.position.y = 0.2
	add_child(_light)
	if DisplayServer.get_name() != "headless":
		_sparks = ParticleKit.build(&"embers")
		_sparks.one_shot = false
		_sparks.explosiveness = 0.0
		_sparks.lifetime = 0.7
		_sparks.amount = 24
		_sparks.scale = Vector3.ONE * 0.4
		_sparks.position.y = 0.14
		_sparks.emitting = true
		add_child(_sparks)
	_sound = Sfx.loop(&"flare_burn", self, -4.0)
	body_entered.connect(_on_touch)

func _on_touch(_other: Node) -> void:
	if not _landed:
		_landed = true
		Sfx.play(&"flare_land", global_position)
		Game.make_noise(global_position, 16.0, thrower)

func _physics_process(delta: float) -> void:
	_age += delta
	# Whoever threw it may have left the game since
	if not is_instance_valid(thrower):
		thrower = null
	var left := burn_time - _age
	var dying := clampf(left / 3.0, 0.0, 1.0)
	_light.light_energy = (3.4 + sin(_age * 31.0) * 0.35 + sin(_age * 17.3) * 0.4) * (0.25 + 0.75 * dying) if left > 0.0 else 0.0
	_tick -= delta
	if _tick <= 0.0 and lit:
		_tick = 0.8
		if _landed:
			Game.make_noise(global_position, 9.0, thrower)
			if incendiary:
				_scorch()
	if left <= 0.0 and lit:
		lit = false
		remove_from_group(&"flare")
		_core.hide()
		if _sparks:
			_sparks.emitting = false
		if is_instance_valid(_sound):
			_sound.queue_free()
	if left < -6.0:
		queue_free()

func _scorch() -> void:
	for e: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if e.targetable() and e.global_position.distance_to(global_position) < 1.8:
			var hit := Hit.make(7.0, &"fire", thrower, e.aim_point(), Vector3.UP)
			hit.effects = [&"ignite"]
			e.take_hit(hit)
