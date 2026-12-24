class_name EngineLoader extends Node3D
# The pipe loader: a heavy carriage on rails. Once started it runs the length of the yard and back, three times, whoever is in the way.

@export var travel := 18.0
@export var speed := 7.5
@export var trips := 3

var _at := 0.0
var _way := 0.0
var _runs := 0
var _hazard: HazardVolume
var _body: AnimatableBody3D
var _hum: Node

func _ready() -> void:
	_body = AnimatableBody3D.new()
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	_body.sync_to_physics = false
	_body.add_to_group(&"nav_ignore")
	add_child(_body)
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 1.5, 2.6)
	box.shape = shape
	box.position.y = 0.95
	_body.add_child(box)
	var yellow := Build.paint("b8892a", 0.3, 0.55)
	var dark := Build.paint("33383a", 0.8, 0.5)
	Build.part(_body, Build.block(Vector3(3.0, 0.5, 2.6), 0.05), yellow, Vector3(0, 0.55, 0))
	Build.part(_body, Build.block(Vector3(1.0, 0.9, 2.2), 0.05), yellow, Vector3(-0.9, 1.2, 0))
	for x: float in [-0.1, 0.45, 1.0]:
		Build.part(_body, Build.tube(0.24, 0.24, 2.5, 16), dark, Vector3(x, 1.03, 0), Vector3(90, 0, 0))
	Build.part(_body, Build.tube(0.24, 0.24, 2.5, 16), dark, Vector3(0.2, 1.44, 0), Vector3(90, 0, 0))
	for x: float in [-1.3, 1.3]:
		for z: float in [-0.9, 0.9]:
			Build.part(_body, Build.tube(0.24, 0.24, 0.12, 14), dark, Vector3(x, 0.25, z), Vector3(0, 0, 90))
	for z: float in [-1.36, 1.36]:
		Build.part(_body, Build.block(Vector3(3.2, 0.36, 0.14), 0.03), Build.paint("a03224", 0.2, 0.6), Vector3(0, 0.5, z))
	_hazard = HazardVolume.new()
	_hazard.size = Vector3(3.3, 1.9, 4.2)
	_hazard.position.y = 1.0
	_hazard.damage = 260.0
	_hazard.active = false
	_body.add_child(_hazard)

func start() -> void:
	if _way != 0.0:
		return
	_runs = trips
	_way = 1.0
	_hum = Sfx.loop(&"foreman_saw", _body, -4.0)
	Sfx.play(&"foreman_alert", _body.global_position, -4.0, 1.5)

func _physics_process(delta: float) -> void:
	_hazard.active = _way != 0.0
	if _way == 0.0:
		return
	_at = clampf(_at + _way * speed * delta / travel, 0.0, 1.0)
	_body.position.z = -travel * _at
	Fx.rumble_at(_body.global_position, 0.15, 0.1, 0.05, 8.0)
	if (_at >= 1.0 and _way > 0.0) or (_at <= 0.0 and _way < 0.0):
		Sfx.play(&"blast_door", _body.global_position, -4.0, 1.3)
		Fx.shake(0.3, _body.global_position, 14.0)
		if _way < 0.0:
			_runs -= 1
		_way = -_way if _runs > 0 or _way > 0.0 else 0.0
		if _way == 0.0 and is_instance_valid(_hum):
			_hum.queue_free()
