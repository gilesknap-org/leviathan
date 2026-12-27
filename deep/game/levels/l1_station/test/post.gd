extends "res://levels/l1_station/test/walk_stage.gd"
# Whoever visits the first listening post on the way down is still in the shaft: from the landing into every corner of it, with
# keys, and out again. The gallery begins behind the next stair, and only then may the bearing lead on to the lift.

func play(_args: PackedStringArray) -> void:
	await super(PackedStringArray(["from=28", "to=28", "calm=1"]))

func _step(_s: Array) -> void:
	var room := _find("Puzzle_post_1") as PuzzleRoom
	for door: Door in _level.find_children("*", "Door", true, false):
		if door.global_position.distance_to(room.global_position) < 2.0:
			door.open()
	Game.flags.erase(&"l1_gallery")
	Game.set_flag(&"puzzle_boiler")
	Game.set_flag(&"l1_shaft")
	_hands(false)
	var bad := 0
	var least := INF
	for at: Vector3 in [Vector3(0, 0, 0.5), Vector3(0, 0, -1.5), Vector3(0, 0, -3), Vector3(-1.7, 0, -1.5), Vector3(-1.7, 0, -5.6), Vector3(0, 0, -5.6), Vector3(-2.6, 0, -4),
			Vector3(-1.7, 0, -1.5), Vector3(1.7, 0, -1.5), Vector3(1.7, 0, -5.6), Vector3(0, 0, -5.6), Vector3(2.6, 0, -4), Vector3(1.7, 0, -1.5), Vector3(0, 0, -1.5), Vector3(0, 0, 1.5)]:
		var goal := room.to_global(at)
		var time := 0.0
		while time < 3.0 and Vector2(goal.x - _player.global_position.x, goal.z - _player.global_position.z).length() > 0.2:
			_look(Vector3(goal.x, _player.global_position.y + 1.5, goal.z))
			_bot._key("forward", true)
			await _tick()
			time += 1.0 / 60.0
		_bot.release_all()
		least = minf(least, _player.global_position.x)
		var there := bool(Game.flag(&"l1_gallery"))
		bad += int(there)
		print("POST %s  on the way to %s, at %s: zone %s%s" % ["BAD" if there else "ok ", at, _here(), _level.zone.name if _level.zone else &"none", ", and the gallery counts as seen" if there else ""])
	print("POST %s: %d bad, the farthest in was x %.2f" % ["FAILED" if bad else "PASSED", bad, least])
