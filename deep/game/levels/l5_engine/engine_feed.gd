class_name EngineFeed extends Interactable
# A hand wheel on one of the three feed lines. Hold on while it turns.

@export var number := 1

var _wheel: Node3D
var _turn := 0.0
var _sound: Node

func _init() -> void:
	verb = "Shut the feed"
	hold_time = 2.6
	once = true
	extra_reach = 0.4

func _ready() -> void:
	super()
	_wheel = Build.joint(self, "Wheel")
	var red := Build.paint("9a2a1c", 0.3, 0.5)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.40
	torus.outer_radius = 0.47
	rim.mesh = torus
	rim.material_override = red
	rim.rotation_degrees.x = 90
	_wheel.add_child(rim)
	for i in 3:
		Build.part(_wheel, Build.tube(0.022, 0.022, 0.84, 8), red, Vector3.ZERO, Vector3(0, 0, i * 60.0))
	Build.part(_wheel, Build.tube(0.07, 0.07, 0.16, 12), Build.paint("55595c", 0.9, 0.4), Vector3.ZERO, Vector3(90, 0, 0))
	if Game.flag("l5_feed_%d" % number):
		enabled = false
		_dim(true)
	elif Coop.guest:
		Game.flag_changed.connect(_on_flag)

## The host's word: whoever turned it, it is shut here too.
func _on_flag(id: StringName, value: Variant) -> void:
	if value and id == StringName("l5_feed_%d" % number):
		enabled = false
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(_wheel, "rotation:z", _wheel.rotation.z - 5.0, 1.6)
		_dim(false)

func _process(delta: float) -> void:
	var player: Player = (Game.level as Level).player if Game.level else null
	if not enabled or not player:
		return
	var held := player.interact.progress if player.interact.target == self else 0.0
	if held > 0.0:
		_turn += delta * (0.6 + held) * 1.7
		_wheel.rotation.z = -_turn
		Settings.rumble(0.12, 0.25 + 0.1 * sin(_turn * 9.0), 0.06)
		if not is_instance_valid(_sound):
			_sound = Sfx.play(&"metal_groan", global_position, -4.0, 1.25)

func _use(_player: Player) -> void:
	enabled = false
	Sfx.play(&"steam", global_position, 4.0)
	Sfx.play(&"power_down", global_position, 2.0, 0.8)
	Fx.shake(0.4, global_position, 20.0)
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(_wheel, "rotation:z", _wheel.rotation.z - 5.0, 1.6)
	Game.set_flag("l5_feed_%d" % number)
	_dim(false)

func _dim(at_once: bool) -> void:
	var line := Game.level.find_child("FeedGlow%d" % number, true, false) as MeshInstance3D
	if not line:
		return
	var off: StandardMaterial3D = load("res://levels/l5_engine/materials/feed_off.tres")
	if at_once:
		line.material_override = off
		return
	var m: StandardMaterial3D = (load("res://levels/l5_engine/materials/feed.tres") as StandardMaterial3D).duplicate()
	line.material_override = m
	var t := create_tween()
	# It gutters before it goes.
	for bright: float in [0.8, 2.4]:
		t.tween_property(m, "emission_energy_multiplier", bright, 0.7).set_trans(Tween.TRANS_SINE)
	t.tween_property(m, "emission_energy_multiplier", 0.0, 1.2)
	t.tween_callback(func() -> void: line.material_override = off)
