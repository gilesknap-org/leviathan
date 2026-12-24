class_name Spinner extends Node3D
# Turns its child "Model" (or, without one, itself) for ever: fans, shafts, reels. On a circuit it waits for the power, then runs up to speed.

@export var axis := Vector3.UP
## Radians per second.
@export var speed := 3.0
@export var circuit := ""

var _now := 0.0
@onready var _model: Node3D = get_node_or_null("Model") if has_node("Model") else self

func _process(delta: float) -> void:
	var on := not circuit or (WorldFx.current != null and WorldFx.current.has_power(circuit))
	_now = move_toward(_now, speed if on else 0.0, absf(speed) * delta / 6.0)
	if _model and _now:
		_model.rotate_object_local(axis, _now * delta)
