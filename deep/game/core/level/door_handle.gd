extends Interactable
# One side of a Door.

func _door() -> Door:
	return get_parent() as Door

func can_use(_player: Player) -> bool:
	return (not _door().automatic or _door().locked()) and not _door().just_opened()

func prompt(_player: Player) -> String:
	return _door().prompt_text()

func use(_player: Player) -> void:
	_door().toggle()
