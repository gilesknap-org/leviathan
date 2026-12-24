class_name HeightsGulls extends Node3D
# Tin gulls on a wire loop. The cries are a record.

@export var count := 6
@export var radius := Vector2(9, 5)
@export var speed := 0.9
var _birds: Array[Node3D] = []
var _clock := 0.0
var _cry := 3.0

func _ready() -> void:
	for i in count:
		var b := HeightsParts.part(self, "gull")
		add_child(b)
		_birds.append(b)

func _process(delta: float) -> void:
	_clock += delta
	_cry -= delta
	if _cry <= 0.0:
		_cry = randf_range(7.0, 19.0)
		HeightsParts.play(_birds.pick_random(), "gulls", Vector3.ZERO, -4.0, 1.0, 90.0)
	for i in _birds.size():
		var a := TAU * i / _birds.size() + _clock * speed / radius.x * 2.0
		var at := Vector3(cos(a) * radius.x, sin(a * 2.0) * 0.5, sin(a) * radius.y)
		var ahead := Vector3(cos(a + 0.05) * radius.x, sin(a * 2.0 + 0.1) * 0.5, sin(a + 0.05) * radius.y)
		_birds[i].position = at
		_birds[i].rotation = Vector3(0, atan2(-(ahead.x - at.x), -(ahead.z - at.z)), sin(_clock * 2.1 + i * 1.3) * 0.22)
