class_name FeverSteam extends HazardVolume
# A torn line that blows and rests. -Z is the way it blows. Hurts what stands in it, friend or not.

@export var blow := 2.6
@export var rest := 3.0
@export var offset := 0.0
@export var tint := Color("d8e0ee")
var _clock := 0.0
var _jet: GPUParticles3D
var _hiss: Node

func _ready() -> void:
	kind = &"fire"
	damage = 55.0
	super()
	_clock = offset
	add_to_group(&"coop_local")
	if DisplayServer.get_name() != "headless":
		var m: StandardMaterial3D = WorldEffect._dot(Color(tint, 0.30), false)
		_jet = WorldEffect._emitter(70, 0.9, Vector3(0.12, 0.12, 0.1), Vector2(1.1, 1.1), m)
		var p: ParticleProcessMaterial = _jet.process_material
		p.direction = Vector3(0, 0.05, -1)
		p.spread = 9.0
		p.initial_velocity_min = size.z * 0.95
		p.initial_velocity_max = size.z * 1.25
		p.damping_min = 1.5
		p.damping_max = 3.0
		p.scale_min = 0.5
		p.scale_max = 1.5
		WorldEffect._fade(p, Color(1, 1, 1, 1), 0.12, 0.35)
		_jet.position.z = size.z * 0.5
		_jet.emitting = false
		add_child(_jet)
	active = false

func _physics_process(delta: float) -> void:
	# With two, by the clock they share: it blows for both at once. Whom it burns is the host's to say
	_clock = Coop.clock() + offset if Coop.active else _clock + delta
	var t := fmod(_clock, blow + rest)
	var on := t < blow
	if _jet:
		_jet.emitting = on or t > blow + rest - 0.45         # a cough of warning
	if on != active:
		active = on
		# Between two blows nobody need keep clear of it
		if on:
			add_to_group(&"hazard")
		else:
			remove_from_group(&"hazard")
		if on:
			Sfx.play(&"steam", global_position, 2.0)
	if not Coop.guest:
		super(delta)
