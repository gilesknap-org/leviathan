class_name ElevatorPlatform extends AnimatableBody3D
# A platform that travels between its start and `travel`. Add meshes and shapes as children, or
# leave it empty for a plain deck of `size`.

signal departed(to_end: bool)
signal arrived(at_end: bool)

@export var size := Vector3(3, 0.2, 3)
@export var travel := Vector3(0, 6, 0)
@export var speed := 2.4
## Shuttle by itself, waiting this long at each end. 0 waits to be called.
@export var shuttle_wait := 0.0
@export var needs_flag := &""
## Sets off when the player steps on.
@export var on_board := false

var at_end := false
var moving := false

var _from := Vector3.ZERO
var _t := 0.0
var _wait := 0.0
var _sound: Node

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	sync_to_physics = false
	collision_layer = Layers.WORLD
	collision_mask = 0

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"nav_ignore")
	_from = position
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		add_child(shape)
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		Build.part(self, Build.block(size, 0.03), Build.paint("4a5055", 0.75, 0.5))
		for x: float in [-0.5, 0.5]:
			Build.part(self, Build.block(Vector3(0.1, size.y * 1.3, size.z), 0.02), Build.paint("a8641c", 0.3, 0.6), Vector3(size.x * x, 0, 0))
	if on_board:
		var pad := TriggerVolume.new()
		pad.size = Vector3(size.x * 0.7, 1.6, size.z * 0.7)
		pad.position.y = 1.0
		add_child(pad)
		pad.player_entered.connect(func(_p: Player) -> void: go())

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if (at_end != moving) else null

func load_state(_value: Variant) -> void:
	at_end = true
	_t = 1.0
	position = _from + travel

## Travel to the other end.
func go() -> void:
	if moving or (needs_flag and not Game.flag(needs_flag)):
		return
	moving = true
	_sound = Sfx.loop(&"elevator_loop", self)
	Sfx.play(&"elevator_start", global_position)
	departed.emit(not at_end)

## Send it to a given end if it is not already there.
func call_to(end: bool) -> void:
	if at_end != end:
		go()

func _physics_process(delta: float) -> void:
	if not moving:
		if shuttle_wait > 0.0:
			_wait += delta
			if _wait > shuttle_wait:
				_wait = 0.0
				go()
		return
	var goal := 0.0 if at_end else 1.0
	_t = move_toward(_t, goal, speed * delta / maxf(travel.length(), 0.01))
	# Soft at both ends without losing the average speed by much.
	var eased := _t + sin(_t * TAU) / -TAU * 0.6
	position = _from + travel * eased
	if _t == goal:
		moving = false
		at_end = not at_end
		if is_instance_valid(_sound):
			_sound.queue_free()
		Sfx.play(&"elevator_stop", global_position)
		Fx.shake(0.18, global_position, 6.0)
		arrived.emit(at_end)
