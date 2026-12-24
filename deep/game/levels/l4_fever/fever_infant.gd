class_name FeverInfant extends Node3D
# One of the small ones: asleep, breathing. Looks up when somebody comes near, and sings two notes, once.

var _t := randf() * TAU
var _look := 0.0
var _sung := false

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = load("res://levels/l4_fever/props/infant.res")
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	add_to_group(&"nav_ignore")

func _process(delta: float) -> void:
	_t += delta
	var level := Game.level as Level
	var near := level and is_instance_valid(level.player) and level.player.global_position.distance_to(global_position) < 5.0
	_look = move_toward(_look, 1.0 if near else 0.0, delta * 0.8)
	scale = Vector3.ONE * (1.0 + 0.03 * sin(_t * 1.6))
	rotation.x = -0.22 * _look + 0.03 * sin(_t * 0.8)
	if near and _look > 0.9 and not _sung:
		_sung = true
		FeverSound.once("infant", self, -4.0, 6.0)
