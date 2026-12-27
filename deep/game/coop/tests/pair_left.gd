extends "res://coop/tests/pair_begins.gd"
# The partner goes while both are in the Kettle, before the cable car. After a while the other takes it alone: the Workings may come up
# for two, but the first checkpoint on the way opens the solo ways.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_left.gd most=200 rooms=car

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	calm = true
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		for id: StringName in [&"l1_station", &"kettle", &"heights"]:
			Game.note_cleared(id, Vector2i.ZERO)
		Game.flags[String(KettleSlot.PAID)] = true
		Game.start_level(&"kettle", 3)
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	if not await _in(&"kettle"):
		return
	await _meet("in the Kettle")
	if not host:
		Coop.leave()
		return
	_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
	Coop.tale._alone = CoopTale.ALONE + 1.0
	var car := _level.find_child("CableCar", true, false) as HeightsCableCar
	_good(await _until(func() -> bool: return car.open, 8.0), "the car is open")
	_put(car.global_position + Vector3(0, 0.1, 0))
	if not _good(await _until(func() -> bool: return Game.level_id == &"l2_workings" and not Game.is_busy() and Game.checkpoint_id == "CheckCar", 60.0), "alone in the Workings: %s, %s" % [Game.level_id, Game.checkpoint_id]):
		return
	_good(_as_laid_out(), "the ways are those of the mode")
	_player = (Game.level as Level).player
	_player.invulnerable = true
	var up := Game.level.get_instance_id()
	_put((Game.level.get_node(^"Play/CheckOffice") as Node3D).global_position)
	_good(await _until(func() -> bool: return Coop.tale.is_layered() and Game.level and Game.level.get_instance_id() != up and not Game.is_busy(), 40.0), "at the next checkpoint it is laid out anew")
	_good(not Coop.paired and _as_laid_out(), "for one: paired %s" % Coop.paired)
	_good(Game.checkpoint_id == "Play/CheckOffice", "at that checkpoint: %s" % Game.checkpoint_id)

func _as_laid_out() -> bool:
	var two := Game.level.get_node_or_null(^"Play/PairCulvert") != null
	var one := Game.level.get_node_or_null(^"Play/CulvertGate") != null
	_say("laid out for two %s, for one %s, paired %s" % [two, one, Coop.paired])
	return two == Coop.paired and one != Coop.paired
