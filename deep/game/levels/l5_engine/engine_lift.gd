class_name EngineLift extends Area3D
# Her breath, rising. Carries the player up at a steady speed and sets them down to one side at the top.

## Radius and height; the node stands at the foot.
@export var radius := 4.0
@export var height := 20.0
@export var speed := 11.0
## Push at the top, metres per second.
@export var toss := Vector3.ZERO
## Draws the player towards the middle on the way, this fast.
@export var gather := 2.5
## How hard it takes hold of somebody who runs in: without that they are out on the far side before they have risen a storey, and it is a long way down.
const GRIP := 34.0
@export var needs_flag := &""
@export var streaks := 160

signal caught(who: Player)

var _player: Player
var _dust: GPUParticles3D

func _init() -> void:
	collision_layer = 0
	collision_mask = Layers.PLAYER

func _ready() -> void:
	var shape := CollisionShape3D.new()
	var pipe := CylinderShape3D.new()
	pipe.radius = radius
	pipe.height = height
	shape.shape = pipe
	shape.position.y = height * 0.5
	add_child(shape)
	body_entered.connect(func(b: Node3D) -> void:
		if b is Player:
			# Each machine carries its own
			if Coop.mine(b):
				_player = b
			if live():
				caught.emit(b))
	body_exited.connect(func(b: Node3D) -> void:
		if b == _player:
			_player = null)
	_dust = EngineAir.rising(radius, height, speed * 1.5, streaks)
	add_child(_dust)
	_dust.emitting = live()

func live() -> bool:
	return not needs_flag or bool(Game.flag(needs_flag))

func _physics_process(delta: float) -> void:
	_dust.emitting = live()
	if not is_instance_valid(_player) or not live() or not _player.alive or Story.in_cutscene:
		return
	var here := _player.global_position - global_position
	var left := height - here.y
	_player.motor.blow(Vector3.UP * 34.0, delta)
	var v := _player.velocity
	v.y = move_toward(v.y, minf(speed, maxf(left, 0.0) * 3.0 + 4.0), 46.0 * delta)
	var in_ := Vector3(-here.x, 0, -here.z)
	if left > 3.0 or toss == Vector3.ZERO:
		var to_middle := in_.limit_length(1.0) * gather
		v.x = move_toward(v.x, to_middle.x, GRIP * delta)
		v.z = move_toward(v.z, to_middle.z, GRIP * delta)
	else:
		v.x = move_toward(v.x, toss.x, 30.0 * delta)
		v.z = move_toward(v.z, toss.z, 30.0 * delta)
		v.y = maxf(v.y, toss.y)
	_player.velocity = v
