class_name CisternFlag extends TriggerVolume
# Sets a flag the first time the player stands here, after `delay` seconds.

@export var flag := &""
@export var delay := 0.0
## For what two must not begin apart: both are on their feet and within so many metres. 0 asks for nobody.
@export var together := 0.0
## For what nobody should set off in passing: somebody in here has looked along `ahead` for so many seconds. 0 asks for no look.
@export var gaze := 0.0
@export var ahead := Vector3.BACK
## Or somebody has simply stayed for so many seconds, wherever they look, no farther back than `brink` from the middle of this
## place, along `ahead`. 0 asks for the look alone.
@export var stay := 0.0
@export var brink := 0.0

var _asking := false

func _entered(player: Player) -> void:
	if Game.flag(flag) or Coop.guest or _asking:
		return
	if gaze > 0.0:
		_asking = true
		player = await _gazed()
		_asking = false
		if not player:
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

## Whoever has looked, or stayed, for long enough, or nobody when all have gone away again.
func _gazed() -> Player:
	var since := 0.0
	var stayed := 0.0
	while is_inside_tree() and has_player():
		var who: Player = null
		var there: Player = null
		for p in Coop.players():
			if not p.alive or not overlaps_body(p):
				continue
			if -Basis(Vector3.UP, p.view.yaw).z.dot(ahead) > 0.6:
				who = p
			if (p.global_position - global_position).dot(ahead) > -brink:
				there = p
		since = since + 0.1 if who else 0.0
		stayed = stayed + 0.1 if there else 0.0
		if since >= gaze:
			return who
		if stay > 0.0 and stayed >= stay:
			return there
		await get_tree().create_timer(0.1, false).timeout
	return null
