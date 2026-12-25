class_name EngineLugTouch extends Interactable
# The irons hang close together: only the one looked at most directly answers, not the nearest.

var lug: EngineLug

func can_use(player: Player) -> bool:
	return super(player) and lug.chime.aimed(player) == lug.step
