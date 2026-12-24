extends CoopPlayer
# This process's player in the two-process test: the real co-op player, with a Pilot's hands on the stick.

func _init() -> void:
	super()
	motor.free()
	motor = ScriptedPlayer.Motor.new()
