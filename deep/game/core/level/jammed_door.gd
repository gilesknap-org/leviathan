class_name JammedDoor extends Door
# Stuck in its frame until somebody with the right tool levers it. After that it is a door like any other.

## The weapon that will do for a lever.
@export var tool := &"spanner"
## Set when it gives.
@export var free_flag := &""
## Set when somebody has got past it: whoever has that has no more trouble with the door.
@export var past_flag := &""
@export var jammed_text := "Jammed"
@export var lever_text := "lever it open"
@export var lever_time := 1.3
## Set when it is tried with nothing to lever it.
@export var tried_flag := &""
@export var tried_objective := ""

func jammed() -> bool:
	return not is_open and not Game.flag(free_flag) and not (past_flag and Game.flag(past_flag))

func has_tool() -> bool:
	return Game.loadout.has_weapon(tool)

func locked() -> bool:
	return jammed() or super()

func prompt_text() -> String:
	if jammed():
		return "Hold {interact} to " + lever_text if has_tool() else jammed_text
	return super()

func toggle() -> void:
	if not jammed():
		super()
	elif has_tool():
		Game.set_flag(free_flag)
		Sfx.play(&"metal_groan", global_position + Vector3.UP)
		Sfx.play(&"spanner_hit_metal", global_position + Vector3.UP, 2.0)
		Settings.rumble(0.5, 0.9, 0.35)
		open()
	else:
		Sfx.play(&"door_locked", global_position + Vector3.UP)
		refused.emit()
		if tried_objective and not Game.flag(tried_flag):
			if tried_flag:
				Game.set_flag(tried_flag)
			Game.set_objective(tried_objective)

func _show_lock() -> void:
	super()
	for handle in _handles:
		handle.hold_time = lever_time if jammed() and has_tool() else 0.0

func load_state(value: Variant) -> void:
	# Opened once is loose for good, whatever the save knew of flags.
	if value and free_flag:
		Game.set_flag(free_flag)
	super(value)
