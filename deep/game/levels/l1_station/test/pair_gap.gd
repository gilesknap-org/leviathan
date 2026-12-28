extends "res://levels/heights/test/pair_day.gd"
# After every load one of two is there first. Nothing may happen in Station Nine until the level listens, and what an older game has
# lost in that time is made good.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_gap.gd delay=40 loss=2 most=500 rooms=breaker+spoiled+lift

## How long the guest takes longer, in seconds.
const SLOW := 7.0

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
		Game.start_level(&"l1_station")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l1_station", 120.0), "both are in Station Nine"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	await _until(func() -> bool: return not Story.in_cutscene, 60.0)
	if not host:
		# As with a slow disk, from now on
		Game.entering.connect(func(_id: StringName) -> void:
			await get_tree().create_timer(0.3).timeout
			OS.delay_msec(int(SLOW * 1000.0)))
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			zone.load_state(true)
		for id: String in ["l1_inside", "l1_armed", "l1_hub", "l1_sump", "l1_shop", "l1_tunnel"]:
			Game.set_flag(id)
	await _secs(1.0)
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("_" + part_)
	await _meet("end")

func _put(at: Vector3) -> void:
	_player.place(Transform3D(Basis.IDENTITY, at))

func _secs(time: float) -> void:
	await _ticks_until(func() -> bool: return false, time)

## Save here, and load it again. Returns once this machine is in the level, whether or not the other one is.
func _again_from(check: String) -> void:
	var before := _level.get_instance_id()
	await _meet("load " + check)
	if host:
		var mark := _find(check) as Checkpoint
		mark.used = false
		mark.activate()
		_good(Game.checkpoint_id == mark.save_key(), "saved at %s" % check)
		Game.retry()
	await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level.get_instance_id() != before and not Game.is_busy(), 90.0)
	retries += 1
	_take_over()
	_hands(false)

func _wait_for_both() -> void:
	_good(await _until(_both, 90.0), "both are there again")
	# Each knows of the other a moment before the host's word lets both go
	_good(await _until(func() -> bool: return not get_tree().paused and _level.hud.process_mode == Node.PROCESS_MODE_INHERIT, 2.0), "and it goes on")
	await _secs(1.5)

## The host stands at the last breaker long before the guest is there.
func _breaker() -> void:
	var said := Game.objective
	await _again_from("CheckCommon")
	var last := _find("BreakerDorms") as Switch
	_good(not Game.flag(&"l1_dorms"), "two are up, and the last is down")
	if host:
		_good(not Coop.tale.settled(), "the host is there first")
		var stands := Vector3(-37.9, 0.1, -26)
		_put(stands)
		var from := Time.get_ticks_msec()
		var clocks := WorldFx.current.time
		await _press(last.use_point(), func() -> bool: return Coop.tale.settled() or Time.get_ticks_msec() - from > 4000, last.hold_time)
		_good(not Coop.tale.settled() and not last.is_on and not Game.flag(&"l1_dorms"), "for %.1f s the breaker does nothing" % ((Time.get_ticks_msec() - from) / 1000.0))
		_good(WorldFx.current.time - clocks < 0.1 and _player.global_position.distance_to(stands) < 0.1, "nothing moves: %.2f s, %.2f m" % [WorldFx.current.time - clocks, _player.global_position.distance_to(stands)])
		var menu: Control = _level.hud.open_screen("res://ui/pause_menu.gd")
		await _secs(0.5)
		_good(menu != null and menu.is_inside_tree(), "but there is a menu")
		menu.queue_free()
		await _secs(0.5)
		_good(get_tree().paused, "and after it nothing moves either")
	await _wait_for_both()
	if host:
		_put(Vector3(-37.9, 0.1, -26))
		await _secs(0.5)
		_good(await _press(last.use_point(), func() -> bool: return bool(Game.flag(&"l1_dorms")), last.hold_time), "then it goes up: %s" % last.prompt(_player))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l1_breakers")), 10.0), "and counts")
	_say("before it said '%s', now '%s'" % [said, Game.objective])

## What an older game has saved: a breaker that is up and was never counted.
func _spoiled() -> void:
	if host:
		for id: String in ["l1_shop", "l1_tunnel", "l1_dorms"]:
			Game.flags[id] = true
		for id: String in ["l1_breakers", "l1_second"]:
			Game.flags.erase(id)
	await _again_from("CheckCommon")
	await _wait_for_both()
	_good(bool(Game.flag(&"l1_breakers")) and bool(Game.flag(&"l1_second")), "three are up, and counted after the load")
	_good(Game.objective.begins_with("Throw the main switch"), "it says '%s'" % Game.objective)

func _lift() -> void:
	if host:
		for id: String in ["l1_power", "l1_awake", "puzzle_boiler", "l1_shaft", "l1_gallery", "l1_lift"]:
			Game.flags[id] = true
		# As in such a save: the lever is up as well
		(_find("LiftSwitch") as Switch).is_on = true
	await _again_from("CheckLift")
	_good(await _until(func() -> bool: return _level.finished, 90.0), "the lift was called: the chapter ends")
	_good(await _until(func() -> bool: return is_instance_valid(_level.hud) and _level.hud._open is Summary, 90.0), "and both see how it went")
