class_name CisternFlag extends TriggerVolume
# Sets a flag the first time the player stands here, after `delay` seconds.

@export var flag := &""
@export var delay := 0.0

func _entered(_player: Player) -> void:
	if Game.flag(flag):
		return
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if is_inside_tree():
		Game.set_flag(flag)
