extends "res://levels/topside/test/pair_top.gd"
# Levers that can be thrown back: thrown by the one and by the other, on and off, and both see them as they are.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_lever.gd delay=40 loss=2 most=300 rooms=l2_workings   or l5_engine

const LEVERS := {l2_workings = ["SwitchRig1", "SwitchRig2"], l5_engine = ["StampLever", "StampLeverTop"]}

func play(args: PackedStringArray) -> void:
	var chapter := StringName(args[2])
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
		Game.start_level(chapter)
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == chapter, 120.0), "both are in %s" % chapter):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	await _until(func() -> bool: return Coop.tale.begun() and not Story.in_cutscene, 60.0)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			zone.load_state(true)
	for id: String in LEVERS[String(chapter)]:
		await _throw_all(_level.get_node("Play/" + id) as Switch)
	await _meet("end")

func _throw_all(lever: Switch) -> void:
	# Whichever side of it has a floor to stand on
	var at := Vector3.ZERO
	for side: float in [1.1, -1.1]:
		at = _land(lever.to_global(Vector3(-0.4 if host else 0.4, 0, side)))
		if absf(at.y + 1.2 - lever.global_position.y) < 0.6:
			break
	_player.place(Transform3D(Basis.IDENTITY, at))
	await _secs(1.0)
	var plain := lever.verb
	for turn in 4:
		await _meet("%s %d" % [lever.name, turn])
		var on := turn % 2 == 0
		var by_host := turn in [0, 3]
		var who := "the host" if by_host else "the guest"
		if by_host == host:
			_good(await _press(lever.use_point(), func() -> bool: return lever.is_on == on, 0.0), "%s throws %s %s" % [who, lever.name, "on" if on else "back"])
		_good(await _ticks_until(func() -> bool: return lever.is_on == on, 4.0), "%s is %s here, thrown by %s" % [lever.name, "on" if on else "off", who])
		if lever.flag:
			_good((lever.verb == plain) != on and bool(Game.flag(lever.flag)) == on, "and says what it does next: %s" % lever.verb)
		await _compare("%s %d agreed" % [lever.name, turn])
