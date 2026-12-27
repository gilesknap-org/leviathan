class_name WorkingsLift extends AnimatableBody3D
# The platform in the gantry. Three stops: the yard, the lift floor, and the bottom of the shaft below it.

signal arrived(stop: int)

const STOPS: Array[float] = [0.0, -36.0, -62.0]
const HALF := 2.75

@export var speed := 3.4

var stop := 0
var moving := false
var _pace := 0.0
var _sound: Node

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	sync_to_physics = false
	collision_layer = Layers.WORLD
	collision_mask = 0
	add_to_group(&"persistent")
	add_to_group(&"nav_ignore")

func _ready() -> void:
	_box(Vector3(HALF * 2.0, 0.3, HALF * 2.0), Vector3(0, -0.15, 0))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.08, 1.1, HALF * 2.0), Vector3(s * (HALF - 0.05), 0.55, 0))
		for z: float in [-1.0, 1.0]:
			_box(Vector3(1.4, 1.1, 0.08), Vector3(s * 2.05, 0.55, z * (HALF - 0.05)))

func _box(size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return stop if stop > 0 else null

func load_state(value: Variant) -> void:
	stop = int(value)
	# Looking round, one arrives in the yard, or at the lift floor after a fall there
	if Game.looking:
		stop = 1 if Game.checkpoint_id.ends_with("CheckFloor") else 0
	position.y = STOPS[stop]

## For the guest, who is shown where it is all the time. Nothing means the top.
func show_state(value: Variant) -> void:
	stop = int(value) if value != null else 0

func go(to: int) -> void:
	if moving or to == stop:
		return
	stop = to
	moving = true
	_pace = 0.0
	_sound = Sfx.loop(&"lift_loop", self)
	Sfx.play(&"power_up", global_position)

## Back up to the yard, for somebody who stepped off as it left.
func recall() -> void:
	stop = 0
	_pace = 0.0

func carries(who: Node3D) -> bool:
	var on := who.global_position - global_position
	return maxf(absf(on.x), absf(on.z)) < HALF + 0.3 and on.y > -1.0

func _physics_process(delta: float) -> void:
	if not moving:
		return
	var left := absf(STOPS[stop] - position.y)
	_pace = minf(minf(_pace + delta * 0.9, speed), sqrt(left * 2.2) + 0.12)
	position.y = move_toward(position.y, STOPS[stop], _pace * delta)
	if left < 0.01:
		moving = false
		position.y = STOPS[stop]
		if is_instance_valid(_sound):
			_sound.queue_free()
		Sfx.play(&"lift_stop", global_position)
		Fx.shake(0.25, global_position, 12.0)
		arrived.emit(stop)
