extends Level
# The example level standing in for whichever real one was asked for.

func _enter_tree() -> void:
	level_id = Game.level_id if Game.level_id else &"l1_station"
	super()
