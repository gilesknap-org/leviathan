extends "res://coop/tests/pair_begins.gd"
# Two are in the Workings and go back up to Station Nine by its real doors: the food hoist, the lift outside the Kettle, and both down
# again. Only one of them once came through there, so nothing that takes two was ever done. They fall there, one goes and comes back, one
# is left alone for long, and the story stands where it stood throughout.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_back.gd delay=40 loss=2 most=600 rooms=up+pieces+climb+copy+death+rejoin+alone+kill+down+again
#   rooms=half+down  Station Nine started again and left half-way before that
#   rooms=car  by the cable car instead: its cabin up, down again, up, and by the staff stairs to the Heights

const STORY := &"l2_workings"
const THERE := &"l1_station"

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
		for id: StringName in [THERE, &"kettle", &"heights"]:
			Game.note_cleared(id, Vector2i.ZERO)
		# One got away down in the tunnel
		Game.level_states[String(THERE)] = {dead = [], items = {"Play/TunnelFight": {left = [["skitter", 5.0, -5.5, -29.0, 0.0]]}}}
		Game.start_level(STORY, 4)
	elif not _good(await _join(port), "the guest is let in"):
		return
	_skip_scenes()
	if not await _in(STORY):
		return
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("act_" + part_, port)
	await _meet("end")

func _secs(time: float) -> void:
	await _ticks_until(func() -> bool: return false, time)

func _side_by_side(where: String) -> void:
	await _secs(1.0)
	_good(_pal().global_position.distance_to(_player.global_position) < 4.0, "%s, both at one place: %.1f m apart" % [where, _pal().global_position.distance_to(_player.global_position)])
	await _meet("seen " + where)

## Whoever was left alive there still is, once, for both.
func _one_left() -> void:
	var there := func() -> Array: return _level.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.alive and not e.is_queued_for_deletion() and e.hostile_to_player())
	_good(await _until(func() -> bool: return there.call().size() == 1, 5.0), "one is left there: %s" % [there.call()])
	_good(Coop.foes.count() == 1, "and known to both: %d" % Coop.foes.count())

func act_up(_port: int) -> void:
	await _by(_level.find_child("KettleHoist", true, false) as Interactable, &"kettle")
	if not await _in(&"kettle"):
		return
	_good((_level as Kettle).visit == 3, "it is the visit from the Workings: %d" % (_level as Kettle).visit)
	await _side_by_side("by the hoist")
	await _by(_level.get_node(^"ToStation") as Interactable, THERE)
	if not await _in(THERE):
		return
	await _side_by_side("by the lift")
	_good(_player.global_position.distance_to((_level.get_node(^"Play/LiftSwitch") as Node3D).global_position) < 6.0, "where they came in: %s" % _here())
	_good(Coop.cleared(), "this one knows that it is only a visit")
	await _one_left()
	_good(Game.objective == Game.looking.objective and Game.objective != "", "and what the story wants: %s" % Game.objective)

func act_car(_port: int) -> void:
	for turn in 2:
		retries += 1      # the same places again: what was noted there the first time does not count
		await _by(_level.get_node(^"BackToKettle") as Interactable, &"kettle")
		if not await _in(&"kettle"):
			return
		_good((_level as Kettle).visit == 3, "the cabin goes up to the Kettle: visit %d" % (_level as Kettle).visit)
		await _side_by_side("by the car")
		_good(_player.global_position.distance_to(Vector3(-8.4, 0, 6.7)) < 2.5, "in the hall behind the door: %s" % _here())
		if turn == 0:
			retries += 1
			await _by(_level.get_node(^"BackToWorkings") as Interactable, STORY)
			if not await _in(STORY):
				return
			_good(Game.looking.is_empty() and Game.checkpoint_id == "CheckCar", "and down into the story: %s" % Game.checkpoint_id)
			await _side_by_side("in the cabin")
	retries += 1
	await _by(_level.get_node(^"BackToHeights") as Interactable, &"heights")
	if await _in(&"heights"):
		_good(str(Game.looking.get("level")) == STORY, "the story still stands in the Workings")

## All that takes two there, though none of it was ever done by two.
func act_pieces(_port: int) -> void:
	var jetty := _level.get_node(^"Play/PairJetty") as PairJetty
	var shaft := _level.get_node(^"Play/PairShaft") as PairShaft
	var tunnel := _level.get_node(^"Play/PairTunnel") as PairTunnel
	var valves := _level.get_node(^"Play/PairValves") as PairValves
	_good(await _until(func() -> bool: return jetty.release.on and jetty.span.is_open(), 8.0), "the jetty's span is down")
	_good(await _until(func() -> bool: return shaft.latches.all(func(l: Latch) -> bool: return l.on) and shaft.cradle.is_open(), 8.0), "the cradle is up")
	_good(await _until(func() -> bool: return tunnel.shutters.all(func(s: LiveShutter) -> bool: return s.is_open()), 8.0), "the shutters in the tunnel are up")
	_good(not is_instance_valid(tunnel.hatch), "the hatch is open")
	_good(await _until(func() -> bool: return valves.valves.done and valves.door.is_open(), 8.0), "the valve room is open")
	await _secs(2.0)
	_good(not Game.in_combat(), "and no fight has begun")

## From the landing below up to the overlook, by the ladder: in the layout for two the stair there has fallen.
func act_climb(_port: int) -> void:
	var way := (_level.get_node(^"Play/PairShaft") as PairShaft).way_up
	_good(await _until(func() -> bool: return way.down and is_instance_valid(way.ladder), 12.0), "the ladder is down")
	await _secs(1.0)
	_put(Vector3(ShaftLadder.X, PairShaft.HI.y + 0.1, PairShaft.HI.z - (0.8 if host else 2.2)))
	await _secs(0.5)
	await _meet("at the ladder")
	if not host:
		await _secs(2.5)
	_good(await _ticks_until(func() -> bool:
		_look(Vector3(ShaftLadder.X, _player.view.aim_origin().y, PairShaft.LIP + 6.0))
		_bot._key("forward", true)
		return _player.is_on_floor() and _player.global_position.y > -0.5 and _player.global_position.z > PairShaft.LIP + 0.5, 15.0), "up on the overlook: %s" % _here())
	_bot.release_all()
	await _meet("up there")

func act_copy(_port: int) -> void:
	if host:
		_good(SaveFile.read().level == String(STORY), "the save stands in the story: %s" % SaveFile.read().level)
		return
	_good(await _until(func() -> bool: return Coop.tale.can_carry_on(), 5.0), "the guest could carry on alone")
	_good(Coop.tale._copy.get("level", "") == String(STORY), "from the story: %s" % Coop.tale._copy.get("level", ""))

func act_death(_port: int) -> void:
	var level := _level.get_instance_id()
	_player.invulnerable = false
	await _meet("mortal")
	# From good health one blow does not kill
	_player.health = 20.0
	# With next to nothing left, and the host has heard of it
	var l := Game.loadout
	l.injectors = 0
	l.loaded[&"rivet_gun"] = 3
	l.reserve[&"rivets"] = 0
	l.changed.emit()
	await _secs(1.5)
	if host:
		var theirs := Coop.people.theirs
		_good(theirs.health == 20.0 and theirs.injectors == 0 and int(theirs.reserve.get(&"rivets", 0)) == 0, "the host knows how little they have: %s" % theirs.to_dict())
	await _meet("weak")
	_player.take_hit(Hit.make(500.0, &"claw", _player, _player.global_position, Vector3.FORWARD))
	_good(await _until(func() -> bool: return not is_instance_id_valid(level), 20.0), "both down: it begins again")
	if not await _in(THERE):
		return
	var least := Game.retry_floor()
	l = Game.loadout
	var rivets := int(l.loaded.get(&"rivet_gun", 0)) + int(l.reserve.get(&"rivets", 0))
	_good(_player.health >= least.health and l.injectors >= int(least.injectors) and rivets >= int(least.rivets),
		"with what everyone has after a death: %d health, %d injectors, %d rivets" % [_player.health, l.injectors, rivets])
	await _side_by_side("back at the door")
	_good(Coop.cleared(), "and still a visit")
	await _one_left()

func act_rejoin(port: int) -> void:
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		_good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "and is back")
	else:
		Coop.leave()
		await get_tree().create_timer(2.0).timeout
		_good(await _join(port), "the guest is let in again")
	if await _in(THERE):
		await _side_by_side("come in anew")
		_good(Coop.cleared(), "still a visit")
		await _one_left()
		await act_copy(port)

## Longer alone than it takes for the solo ways to open at the next checkpoint. That must not take the host away.
func act_alone(port: int) -> void:
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		Coop.tale._alone = CoopTale.ALONE + 1.0
		Game.checkpoint_reached.emit()
		await get_tree().create_timer(1.5).timeout
		_good(not Game.is_busy() and Game.level_id == THERE and Coop.paired, "the host is still there: %s" % Game.level_id)
		_note("stayed")
		_good(await _until(func() -> bool: return Coop.link.other != 0, 90.0), "the guest is back")
	else:
		Coop.leave()
		await _until(func() -> bool: return _noted("stayed"), 30.0)
		_good(await _join(port), "the guest is let in again")
	await _in(THERE)

## The one who had been left is killed on the visit, by the guest.
func act_kill(_port: int) -> void:
	await _one_left()
	await _meet("both see it")
	if not host:
		var foe: Enemy = _level.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.alive)[0]
		_put(foe.global_position + Vector3(0, 0.2, 2.5))
		await _secs(0.5)
		# The host believes no more than a rivet gun can do, from where they are
		for i in 40:
			if not is_instance_valid(foe) or not foe.alive:
				break
			foe.take_hit(Hit.make(40.0, &"rivet", _player, foe.global_position + Vector3.UP * 0.3, Vector3.FORWARD))
			await _secs(0.2)
	_good(await _until(func() -> bool: return Coop.foes.count() == 0, 8.0), "nobody is left there: %d" % Coop.foes.count())

## Station Nine started again from Chapters and left half-way, then the Workings: the way up is open, and it is as it was when it was
## cleared. To be played first, or by itself with `down` after it: rooms=half+down
func act_half(_port: int) -> void:
	if host:
		Game.replay_level(THERE)
	if not await _in(THERE):
		return
	_good(not Coop.cleared() and Game.looking.is_empty(), "Station Nine begins again, in earnest")
	var check := _level.get_node(^"Play/CheckGallery") as Checkpoint
	if host:
		check.activate()
		var save := SaveFile.read()
		_good(save.level == String(THERE) and save.checkpoint == "Play/CheckGallery", "they get as far as the gallery, and it is saved: %s" % save.checkpoint)
	await _meet("half-way")
	if host:
		Game.replay_level(STORY)
	if not await _in(STORY):
		return
	await act_up(0)

## What the guest took there goes down with them.
func act_down(_port: int) -> void:
	var lever := _level.get_node(^"Play/LiftSwitch") as Interactable
	_put(Vector3(2.6 if host else 1.6, -23.9, -101.0))
	await _secs(1.5)
	await _meet("at the lever")
	if not host:
		_good(lever.can_use(_player), "the lever can be used: %s" % lever.prompt(_player))
		Coop.people.use(lever)
	if not await _in(&"kettle"):
		return
	await _side_by_side("outside the Kettle")
	_good(Coop.cleared() and Game.towards_story() == String(STORY), "still a visit")
	await _by(_level.find_child("Hoist", true, false) as Interactable, STORY)
	if not await _in(STORY):
		return
	await _side_by_side("back in the story")
	_good(not Coop.cleared(), "the visit is over for this one")
	_good(_player.global_position.distance_to((_level.get_node(^"Play/KettleHoist") as Node3D).global_position) < 14.0, "by the hoist: %s" % _here())
	await act_copy(0)

## Up once more: who was killed on the visit stays dead.
func act_again(_port: int) -> void:
	await _by(_level.find_child("KettleHoist", true, false) as Interactable, &"kettle")
	if not await _in(&"kettle"):
		return
	await _by(_level.get_node(^"ToStation") as Interactable, THERE)
	if not await _in(THERE):
		return
	await _secs(2.0)
	_good(Coop.foes.count() == 0 and not Game.in_combat(), "still nobody there: %d" % Coop.foes.count())
	_good(_level.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.alive and e.hostile_to_player()).is_empty(), "nor anybody unknown")
