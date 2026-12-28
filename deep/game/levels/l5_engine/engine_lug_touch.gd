class_name EngineLugTouch extends Interactable
# The irons hang close together: only the one looked at most directly answers, not the nearest.

var lug: EngineLug

func can_use(player: Player) -> bool:
	# Which one the partner looks at, their own machine knows best: here their eyes are a little behind their hand
	return super(player) and (player is CoopPartner or lug.chime.aimed(player) == lug.step)
