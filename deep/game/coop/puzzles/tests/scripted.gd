class_name ScriptedPlayer extends Player
# A second player on one machine, moved by a Pilot instead of the keyboard. The real movement code runs unchanged.

class Motor extends PlayerMotor:
	var stick := Vector2.ZERO
	var down := {}
	var fresh := {}
	func input_vector() -> Vector2:
		return stick
	func pressed(action: StringName) -> bool:
		return fresh.has(action)
	func held(action: StringName) -> bool:
		return down.has(action)

func _init() -> void:
	super()
	motor.free()
	motor = Motor.new()
	controlled = false

func _ready() -> void:
	super()
	view.camera.current = false
	controlled = false
