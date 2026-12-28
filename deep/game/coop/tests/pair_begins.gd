extends "res://levels/heights/test/pair_day.gd"
# Two begin with a chapter after Station Nine, picked from Chapters or by an old save, and never had the Line there: both have it.
# From the first moment on the guest could carry on alone, also after coming in anew. And the food hoist takes both or nobody.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_begins.gd delay=40 loss=2 most=500 rooms=line+copy+again+hoist

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	calm = true
	var port := int(args[1])
	if host:
		if not _good(Coop.open_game(port) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.flags.erase(String(CoopTools.HAVE_LINE))
		Game.level_states["coop"] = Game.loadout.to_dict().merged({injectors = 2}, true)
		Game.start_level(&"l2_workings")
	elif not _good(await _join(port), "the guest is let in"):
		return
	if not await _in(&"l2_workings"):
		return
	_skip_scenes()
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("act_" + part_, port)
	await _meet("end")

func _in(id: StringName) -> bool:
	# Not only there: the host is held until the guest has all it was told
	if not _good(await _until(func() -> bool: return _both() and Coop.tale.begun() and Game.level_id == id and not Story.in_cutscene, 120.0), "both are in %s: %s" % [id, Game.level_id]):
		return false
	_take_over()
	_hands(false)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			zone.load_state(true)
	return true

func _put(at: Vector3) -> void:
	_player.place(Transform3D(Basis.IDENTITY, at))

func act_line(_port: int) -> void:
	_good(await _until(func() -> bool: return LineTool.of(_player) != null and is_instance_valid(CoopLine.current), 5.0), "the Line is there for this one")
	_good(bool(Game.flag(CoopTools.HAVE_LINE)), "and noted as given")

## Before anybody has come to a checkpoint.
func act_copy(_port: int) -> void:
	if host:
		return
	_good(await _until(func() -> bool: return Coop.tale.can_carry_on(), 5.0), "the guest could carry on alone")
	var copy: Dictionary = Coop.tale._copy
	if copy:
		_good(copy.level == "l2_workings", "from this chapter: %s" % copy.level)
		_good(int(copy.loadout.injectors) == 2 and int(copy.level_states.coop.injectors) == 1, "with their own things: %s injectors, and %s for the other" % [copy.loadout.injectors, copy.level_states.coop.injectors])
		_good(copy.level_states.has("l2_workings"), "and the level as it is")

## The guest goes and comes back, and nothing is saved in between.
func act_again(port: int) -> void:
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		_good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "and is back")
	else:
		Coop.leave()
		_good(Coop.tale._copy.is_empty(), "nothing is kept of the game that was left")
		await get_tree().create_timer(2.0).timeout
		_good(await _join(port), "the guest is let in again")
	if await _in(&"l2_workings"):
		await _meet("back")
		await act_copy(port)

func act_hoist(_port: int) -> void:
	var hoist := _level.find_child("KettleHoist", true, false) as Interactable
	await _by(hoist, &"kettle")
	if await _in(&"kettle"):
		await _by(_level.find_child("Hoist", true, false) as Interactable, &"l2_workings")
		await _in(&"l2_workings")

## The guest is far off, and the host at the hoist; then both are there.
func _by(hoist: Interactable, to: StringName) -> void:
	var here := Game.level_id
	var out := -hoist.global_basis.z.slide(Vector3.UP).normalized()
	var floor_ := hoist.use_point() + out * 1.2
	floor_.y = hoist.global_position.y + 0.1
	var away := _player.global_position + Vector3.UP * 0.1
	if away.distance_to(floor_) < 7.0:
		away = floor_ + out * 9.0
	_put(floor_ if host else away)
	await _ticks_until(func() -> bool: return _pal().global_position.distance_to(floor_) > 5.0 if host else false, 2.0)
	await _meet("apart in " + here)
	if host:
		_good(_pal().global_position.distance_to(floor_) > 5.0, "the other is %.0f m off" % _pal().global_position.distance_to(floor_))
		_good(hoist.prompt(_player) == "Wait for Moss", "the hoist says: %s" % hoist.prompt(_player))
		hoist.use(_player)
		await _ticks_until(func() -> bool: return Game.is_busy(), 1.5)
		_good(not Game.is_busy() and Game.level_id == here and _player.controlled, "and does not go")
	await _meet("tried in " + here)
	if Game.level_id != here:
		return
	if not host:
		_put(floor_ + out * 1.2)
		_good(await _ticks_until(func() -> bool: return _pal().global_position.distance_to(_player.global_position) < 3.0, 3.0), "both are there")
	await _ticks_until(func() -> bool: return false, 1.0)
	await _meet("together in " + here)
	if not host:
		_good(hoist.prompt(_player) != "Wait for Marlow", "now it can be used: %s" % hoist.prompt(_player))
		Coop.people.use(hoist)
	if not _good(await _until(func() -> bool: return Game.level_id == to, 20.0), "both go to %s" % to):
		_say("   in a fight %s, away %s, here %s, there %s, the hoist says %s" % [Game.in_combat(), Game.looking, _player.global_position, _pal().global_position, hoist.prompt(_player)])
