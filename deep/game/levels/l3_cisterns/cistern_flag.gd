class_name CisternFlag extends TriggerVolume
# Sets a flag the first time the player stands here, after `delay` seconds.

@export var flag := &""
@export var delay := 0.0
## For what two must not begin apart: both are on their feet and within so many metres. 0 asks for nobody.
@export var together := 0.0

var _asking := false

func _entered(player: Player) -> void:
	if Game.flag(flag) or Coop.guest or _asking:
		return
	if together > 0.0 and not Coop.gathered(global_position, together):
		await _gather(player)
		if not is_inside_tree() or not has_player():
			return
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if is_inside_tree():
		Game.set_flag(flag)

## Until the other has come too, or whoever was here has gone away again.
func _gather(player: Player) -> void:
	_asking = true
	Coop.tale.ask_to_wait(player)
	while has_player() and not Coop.gathered(global_position, together):
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	_asking = false
