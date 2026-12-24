class_name WindVolume extends TriggerVolume
# Moving air: pushes the player along `force` while it blows, and covers their noise.

@export var force := Vector3(0, 0, -6)
@export var active := true
## Seconds blowing and still. Both 0 blows all the time.
@export var blow_time := 0.0
@export var still_time := 0.0
## Enemy hearing while it blows and the player is inside.
@export_range(0.0, 1.0) var masks_noise := 0.4

signal blowing(on: bool)

var strength := 0.0
var _clock := 0.0
var _on := false
var _player: Player

func _entered(player: Player) -> void:
	if Coop.mine(player):
		_player = player

func _left(player: Player) -> void:
	if player != _player:
		return
	_player = null
	Game.hearing_scale = 1.0

func _physics_process(delta: float) -> void:
	_clock += delta
	var on := active
	if active and blow_time + still_time > 0.0:
		on = fmod(_clock, blow_time + still_time) < blow_time
	if on != _on:
		_on = on
		blowing.emit(on)
	strength = move_toward(strength, 1.0 if on else 0.0, delta * 0.8)
	if not is_instance_valid(_player):
		return
	Game.hearing_scale = lerpf(1.0, masks_noise, strength)
	if strength > 0.0:
		_player.motor.blow(force * strength, delta)
