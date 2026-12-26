extends "res://levels/l1_station/test/pair_walk.gd"
# What goes wrong inside each of Station Nine's rooms for two: everybody dies there, the game is left and loaded again, or one
# of them goes and does not come back.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_breaks.gd delay=40 loss=2 most=300 rooms=17-17+calm+die
#   rooms=18-18+late: the valve room with the tunnel's fight neither won nor running
#   rooms=<step>-<same step>+die|load|leave    1 jetty, 17 tunnel, 18 valves, 25 pipes, 27 shaft

var how := ""
var port := 0
## Alone from here on.
var apart := false

func play(args: PackedStringArray) -> void:
	port = int(args[1])
	for w in args[2].split("+"):
		if w in ["die", "load", "leave", "late"]:
			how = w
	await super(args)

func _meet(what: String) -> void:
	if not apart:
		await super(what)

func _whole_step(i: int) -> void:
	if not how:
		await super(i)
		return
	var began := clock
	if how == "late":
		# The fight before this room was run away from, and the game loaded since.
		var fight := _find("TunnelFight") as EncounterZone
		# The guest first has to have heard that it was won, or that comes in afterwards.
		await _ticks_until(func() -> bool: return fight.done, 20.0)
		await _meet("won once")
		fight.done = false
		how = ""
		await super(i)
		return
	await _half_way(i)
	_say("half way: %s" % [_room_state(i)])
	match how:
		"die":
			await _meet("fall")
			var hit := Hit.make(100000.0, &"test", null, _player.global_position, Vector3.UP)
			_player.invulnerable = false
			_player._die(hit)
			await _never_or_dead(20.0)
			_player.invulnerable = calm
			return
		"load":
			await _meet("go home")
			dead = true
			return
		"leave":
			await _meet("part")
			apart = true
			if not host:
				_say("goes")
				Coop.leave()
				_stepped.emit()
				return
			_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the other has gone")
			var from := clock
			_good(not _open_for_one(i), "not open to one at once")
			_good(await _ticks_until(func() -> bool: return _open_for_one(i), 45.0), "open to one after %.0f s" % (clock - from))
			await _alone(i)
	_say("%s over in %.0f s" % [STEPS[i][0], clock - began])
	_stepped.emit()

func _never_or_dead(longest: float) -> void:
	var from := Time.get_ticks_msec()
	while not dead and Time.get_ticks_msec() - from < longest * 1000.0:
		await get_tree().process_frame
	_good(dead, "both down, and the game goes back")

## After the fall, or with the game loaded afresh, the room is as it was at the start, and can be done.
func _again() -> bool:
	if apart:
		# At the next checkpoint the level is laid out for one.
		_good(await _until(func() -> bool: return not Game.is_busy() and is_instance_valid(Game.level) and Game.level != null and not Coop.paired, 60.0), "the game carries on for one")
		_level = Game.level
		await get_tree().create_timer(1.0).timeout
		_good(_level.find_children("Pair*", "Node3D", true, false).is_empty() and _level.find_children("Desk", "SteamDesk", true, false).is_empty(), "nothing is left of what two had")
		_good(_kept_for_one(at_step), "and what was done is done")
		return false
	if how == "load":
		for sig: Dictionary in _stepped.get_connections():
			_stepped.disconnect(sig.callable)
		var at: StringName = Game.checkpoint_id
		await get_tree().create_timer(0.5).timeout
		Coop.leave()
		if host:
			await get_tree().create_timer(1.5).timeout
			if not _good(Coop.open_game(port) == "", "the host opens the game again"):
				return false
			await _until(func() -> bool: return Coop.link.other != 0, 60.0)
			_good(SaveFile.exists(), "there is a save of the two of them")
			Game.continue_game()
		else:
			await get_tree().create_timer(3.0).timeout
			if not _good(await _join(port), "the guest is let in again"):
				return false
		_good(await _until(func() -> bool: return Game.is_busy(), 30.0), "it loads")
		_say("loading from %s" % at)
	var ok: bool = await super()
	if not ok:
		return false
	await get_tree().create_timer(1.0).timeout
	var i := at_step
	_say("the room again: %s" % [_room_state(i)])
	_good(not _open_for_one(i), "it is not solved")
	how = ""
	return true

## So far, as people get: something turned, something thrown, one of them in the thick of it.
func _half_way(i: int) -> void:
	_hands(false)
	match i:
		1:
			var room: PairJetty = _level.get_node(^"Play/PairJetty")
			if host:
				room.taken.take(true, false)
			await _until(func() -> bool: return LineTool.of(_player) != null, 5.0)
			_player.global_position = Vector3(1.2 if host else 2.7, 0.2, 72.0)
		17:
			var room: PairTunnel = _level.get_node(^"Play/PairTunnel")
			_player.global_position = Vector3(-1.5, -4, -24.6) if host else Vector3(-3.0, -4, -25.6)
			await _meet("half there")
			if host:
				_good(await _clip(LineTool.of(_player), CoopLine.current), "clipped on")
				await _plug(room.sockets[0])
			await _meet("half plugged")
			if not host:
				await _wade([Vector3(5.6, -5.9, -29.6), Vector3(8.0, -6.5, -34.6)])
				_note("half waded")
			else:
				await _mind_slack("half waded")
		18:
			var room: PairValves = _level.get_node(^"Play/PairValves")
			_player.global_position = Vector3(-13, -3.9, -46.2) if host else Vector3(-13.6, -3.9, -50.4)
			_good(await _until(func() -> bool: return room.valves.sealed, 10.0), "shut in")
			if host:
				room.valves.act(&"turn", 0, 0)
				room.valves.water = 0.6
		25:
			var room: PuzzleRoom = _find("Puzzle_boiler")
			var p: BoilerPuzzle = room.get_child(0)
			await _until(func() -> bool: return Coop.together() and not Story.in_cutscene, 20.0)
			_player.global_position = room.to_global(Vector3(3.75, 0.1, -1.25) if host else Vector3(0, 0.1, -7.6))
			if host:
				p.desk.act(&"tap", 0, null)
				for k in 5:
					var move := p.next_move()
					p.piece(move[0].name).try_value(move[1])
				_good(await _press_long(p.desk._handle.use_point(), func() -> bool: return p.desk.steam, 5.0), "steam")
				_bot._key("use", true)
		27:
			var room: PairShaft = _level.get_node(^"Play/PairShaft")
			_player.global_position = Vector3(-0.6 if host else 0.8, 0.1, -65.0)
			if host:
				room.latches[0].take(true, false)
	for k in 90:
		await get_tree().physics_frame
	await _meet("half")
	_bot.release_all()

func _room_state(i: int) -> Variant:
	match i:
		1: return [(_level.get_node(^"Play/PairJetty") as PairJetty).release.on, Game.flag(CoopTools.HAVE_LINE)]
		17:
			var room: PairTunnel = _level.get_node(^"Play/PairTunnel")
			return [room.release.on, room.shutters.map(func(s: LiveShutter) -> float: return snappedf(s.t, 0.1)), room.sockets.map(func(s: PowerSocket) -> int: return s.user)]
		18:
			var v := (_level.get_node(^"Play/PairValves") as PairValves).valves
			return [v.done, v.sealed, v.open_, snappedf(v.water, 0.1), v.deal]
		25:
			var p: BoilerPuzzle = (_find("Puzzle_boiler") as PuzzleRoom).get_child(0)
			return [p.is_solved, p.desk.state(), p.next_move().size()]
		27: return (_level.get_node(^"Play/PairShaft") as PairShaft).latches.map(func(l: Latch) -> bool: return l.on)
	return null

func _open_for_one(i: int) -> bool:
	match i:
		1: return (_level.get_node(^"Play/PairJetty") as PairJetty).span.is_open()
		17: return (_level.get_node(^"Play/PairTunnel") as PairTunnel).release.on
		18: return (_level.get_node(^"Play/PairValves") as PairValves).valves.done
		25: return ((_find("Puzzle_boiler") as PuzzleRoom).get_child(0) as BoilerPuzzle).desk.whole()
		27: return (_level.get_node(^"Play/PairShaft") as PairShaft).cradle.is_open()
	return false

## The host goes on without the other: through the room, on foot.
func _alone(i: int) -> void:
	_hands(true)
	match i:
		1:
			await _leap(Vector3(2, 0, 71.6), Vector3(2, 0, 65), "the step")
			await _walk(Vector3(2, 0, 57), "the shore half")
		17:
			await _clear(Vector3(-2.6, -5.9, -48.7), _find("TunnelFight"), "tunnel")
			await _walk(Vector3(-10, -4, -50), "the valve room")
		18:
			var breaker: Breaker = _find("BreakerTunnel")
			await _walk(Vector3(-14, -4, -46.4), "the breaker", 0.6)
			_hands(false)
			_good(await _press(breaker.use_point(), func() -> bool: return breaker.is_on, breaker.hold_time), "the breaker is thrown by one")
		25:
			_player.global_position = (_find("Puzzle_boiler") as Node3D).to_global(Vector3(0, 0.1, 1.2))
			_hands(true)
			await _puzzle(_find("Puzzle_boiler"), "boiler")
		27:
			await _straight_to(Vector3(-2.4, 0, -65.2))
			await _straight_to(Vector3(-2.4, -4, -70.6))
			await _straight_to(Vector3(-4.2, -4, -73.0))
			await _straight_to(Vector3(-6.4, -4, -73.0))
			await _straight_to(Vector3(-9.2, -4, -72.8))
			_good(_player.global_position.y < -3.5 and _player.global_position.x < -8.0, "down on the first landing: %s, %.0f health" % [_here(), _player.health])
	_good(stuck == 0, "alone, and through")

func _kept_for_one(i: int) -> bool:
	match i:
		17: return bool(Game.flag(PairTunnel.SOLVED))
		18: return bool(Game.flag(PairValves.SOLVED))
		25: return bool(Game.flag(&"puzzle_boiler")) and not (_level.find_child("DoorShaft", true, false) as Door).locked()
	return true
