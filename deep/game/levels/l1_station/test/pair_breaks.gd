extends "res://levels/l1_station/test/pair_walk.gd"
# What goes wrong inside each of Station Nine's rooms for two: everybody dies there, the game is left and loaded again, or one
# of them goes and does not come back.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_breaks.gd delay=40 loss=2 most=300 rooms=17-17+calm+die
#   rooms=18-18+late: the valve room with the tunnel's fight neither won nor running
#   rooms=<step>-<same step>+cable: the network goes for longer than either waits; +crash: the guest's game is killed. Both
#   times Moss joins again, into the room as it is, and they do it together.
#   rooms=<step>-<same step>+hear: both stand about until Tully has said what there is to say here, once, to both
#   rooms=25-25+calm+ask[+mute]: the guest asks for every hint of the steam pipes, and both read them; 28-28 at the listening post
#   rooms=<step>-<same step>+die|load|leave|fall|cable|crash    1 jetty, 17 tunnel, 18 valves, 25 pipes, 27 shaft

var how := ""
var mute := false
var port := 0
## Alone from here on.
var apart := false
## And has died alone since.
var fell := false

func play(args: PackedStringArray) -> void:
	port = int(args[1])
	mute = "mute" in args[2]
	for w in args[2].split("+"):
		if w in ["die", "load", "leave", "fall", "late", "cable", "crash", "hear", "ask"]:
			how = w
	if args[0] != "again":
		await super(args)
		return
	# The guest's second life.
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	calm = "calm" in args[2]
	Settings.volatile = true
	at_step = int(args[2].get_slice("-", 0))
	_skip_scenes()
	if await _back_in():
		await _all_steps(at_step)

## Somebody was gone, and is back: from here on both know the same again, and go on with the room as it is.
func _back_in() -> bool:
	if not host and not _good(await _join(port), "the guest is let in again"):
		return false
	if not _good(await _until(_both, 90.0), "both are in the level again"):
		return false
	how = ""
	retries = 1
	dead = false
	_take_over()
	await get_tree().create_timer(1.0).timeout
	_say("the room now: %s" % [_room_state(at_step)])
	_good(_player.global_position.distance_to(_pal().global_position) < 6.0, "beside each other: %s, %s" % [_player.global_position.snapped(Vector3.ONE * 0.1), _pal().global_position.snapped(Vector3.ONE * 0.1)])
	if host and at_step == 25:
		# The two begin that room with the tap shut.
		var desk := ((_find("Puzzle_boiler") as PuzzleRoom).get_child(0) as BoilerPuzzle).desk
		if desk.tap:
			desk.act(&"tap", 0, null)
	await _meet("in again")
	# Everything in the level goes over first, and the enemies after it: with packets lost that has taken more than 3 s.
	await _compare("in again", 12)
	return true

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
	if how == "ask":
		how = ""
		await _ask_all(i)
		await _meet("asked")
		_stepped.emit()
		return
	if how == "hear":
		how = ""
		await _hear(i)
		await _meet("heard")
		_stepped.emit()
		return
	if how == "back":
		# Still laid out for two until the next checkpoint, so the room has to open to whoever comes back to it alone.
		_hands(false)
		_player.global_position = BACK[i]
		if _good(await _ticks_until(func() -> bool: return _open_for_one(i), 45.0), "it opens to one who comes back"):
			_say("open after %.0f s" % (clock - began))
			await _alone(i)
		_stepped.emit()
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
		"cable", "crash":
			await _meet("cut off")
			if how == "crash" and not host:
				_say("crashes")
				print("DONE")
				OS.kill(OS.get_process_id())
				return
			if how == "cable" and host:
				FileAccess.open(folder.path_join("cable_out"), FileAccess.WRITE).store_string("x")
			var since := Time.get_ticks_msec()
			_good(await _until(func() -> bool: return Coop.link.other == 0, CoopLink.SILENCE + 6.0), "the other is counted out")
			_say("after %.1f s" % ((Time.get_ticks_msec() - since) / 1000.0))
			dead = true
			return
		"leave", "fall":
			await _meet("part")
			apart = true
			if not host:
				_say("goes")
				Coop.leave()
				_stepped.emit()
				return
			_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the other has gone")
			if how == "fall":
				# Nobody can help any more: as in a game for one.
				fell = true
				_player.invulnerable = false
				_player._die(Hit.make(100000.0, &"test", null, _player.global_position, Vector3.UP))
				if _good(await _until(func() -> bool: return _level.hud._open is DeathScreen, 10.0), "who dies alone is asked what now"):
					(_level.hud._open as DeathScreen)._again()
				_good(await _until(func() -> bool: return dead, 20.0), "and goes back")
				return
			var from := clock
			_good(not _open_for_one(i), "not open to one at once")
			_good(await _ticks_until(func() -> bool: return _open_for_one(i), 45.0), "open to one after %.0f s" % (clock - from))
			await _alone(i)
	_say("%s over in %.0f s" % [STEPS[i][0], clock - began])
	_stepped.emit()

## In the room, for whoever comes back alone.
const BACK := {1: Vector3(2, 0.2, 74), 17: Vector3(-1.5, -4, -24.6), 18: Vector3(-13, -3.9, -46.2), 25: Vector3(46.2, -3.7, -82), 27: Vector3(-0.6, 0.1, -65)}

## Where they stand in each room, and the line that belongs there.
const SPEECH := {1: [Vector3(4.6, 0.2, 80), Vector3(4.6, 0.2, 81.4), &"d1_span"], 17: [Vector3(-1.5, -4, -24.6), Vector3(-3, -4, -25.6), &"d1_tunnel_two"],
	18: [Vector3(-13, -3.9, -46.2), Vector3(-13.6, -3.9, -50.4), &"d1_valves_two"], 27: [Vector3(-0.6, 0.1, -65), Vector3(0.8, 0.1, -65), &"d1_shaft_two"]}

## The guest asks at the lamp of a quiet puzzle until there is nothing left but the offer. Both can read every word; with
## +mute the guest has subtitles switched off.
func _ask_all(i: int) -> void:
	var p := (_find(steps[i][3]) as PuzzleRoom).get_child(0) as QuietPuzzle
	var lamp: PuzzleLamp = p.find_child("YellowLamp", true, false)
	if mute and not host:
		Settings.values.subtitles = false
	var ids: Array[StringName] = []
	Story.line_started.connect(func(id: StringName) -> void:
		if id.begins_with("pz_"):
			ids.append(id))
	_hands(false)
	_bot.set_physics_process(false)
	_bot.release_all()
	_player.global_position = p.to_global((Vector3(1.0, 0.05, -5.0) if host else Vector3(-2.0, 0.05, -5.0)) if p is BoilerPuzzle else Vector3(0.6, 0.05, -2.0) if host else Vector3(-1.5, 0.05, -3.2))
	await _meet("at the lamp")
	for k in 4:
		if not host:
			_good(await _press(lamp.use_point(), func() -> bool: return ids.size() > k, 0.0), "the guest asks, %d" % (k + 1))
		_good(await _until(func() -> bool: return ids.size() > k, 20.0), "hint %d gets here" % (k + 1))
		var pages: Array[String] = []
		await _until(func() -> bool:
			var page := Story._captions._text.text.replace("\n", " ")
			if Story._captions._back.modulate.a > 0.5 and page not in pages:
				pages.append(page)
			return not Story._speaking, 20.0)
		var text: String = p.say(String(ids[k]).trim_prefix("pz_%s_" % p.puzzle_id).trim_prefix("pz_any_"))
		_good(" ".join(pages) == text and text, "%s reads '%s'" % [ids[k], " ".join(pages)])
		await get_tree().create_timer(0.5).timeout
		await _meet("read %d" % k)
	_good(ids[3] == &"pz_any_offer" and ids.size() == 4, "four of them: %s" % [ids])

func _hear(i: int) -> void:
	var said: Array[StringName] = []
	Story.line_started.connect(func(id: StringName) -> void:
		said.append(id)
		_say("says %s; after %.0f s of calm" % [id, Game.calm_for()]))
	_hands(false)
	_bot.set_physics_process(false)
	_bot.release_all()
	_player.global_position = SPEECH[i][0 if host else 1]
	var line: StringName = SPEECH[i][2]
	_good(await _until(func() -> bool: return line in said, 90.0), "both hear %s" % line)
	if i == 1:
		await _meet("first line")
		if host:
			(_level.get_node(^"Play/PairJetty") as PairJetty).taken.take(true, false)
		_good(await _until(func() -> bool: return &"d1_line" in said, 40.0), "and then d1_line")
	await get_tree().create_timer(12.0).timeout
	_good(said.count(line) == 1, "once: %s" % [said])

func _never_or_dead(longest: float) -> void:
	var from := Time.get_ticks_msec()
	while not dead and Time.get_ticks_msec() - from < longest * 1000.0:
		await get_tree().process_frame
	_good(dead, "both down, and the game goes back")

## After the fall, or with the game loaded afresh, the room is as it was at the start, and can be done.
func _again() -> bool:
	if fell:
		_good(await _until(func() -> bool: return not Game.is_busy() and is_instance_valid(Game.level), 60.0), "the level is there again")
		_level = Game.level
		dead = false
		_take_over()
		await get_tree().create_timer(1.0).timeout
		_good(_player.alive and _player.health > 0.0 and _player.controlled, "on their feet again: %s" % _state())
		fell = false
		how = "back"
		return true
	if apart:
		# At the next checkpoint the level is laid out for one.
		_good(await _until(func() -> bool: return not Game.is_busy() and is_instance_valid(Game.level) and Game.level != null and not Coop.paired, 60.0), "the game carries on for one")
		_level = Game.level
		await get_tree().create_timer(1.0).timeout
		_good(_level.find_children("Pair*", "Node3D", true, false).is_empty() and _level.find_children("Desk", "SteamDesk", true, false).is_empty(), "nothing is left of what two had")
		_good(_kept_for_one(at_step), "and what was done is done")
		return false
	if how in ["cable", "crash"]:
		for sig: Dictionary in _stepped.get_connections():
			_stepped.disconnect(sig.callable)
		dead = false
		_bot.release_all()
		if host:
			_good(_player.alive and _player.controlled, "the host plays on")
			if how == "crash":
				FileAccess.open(folder.path_join("want_second"), FileAccess.WRITE).store_string("x")
			else:
				await _until(func() -> bool: return _noted("lost"), 30.0)
				DirAccess.remove_absolute(folder.path_join("cable_out"))
			# Whoever is plugged in lets go.
			await _tap_key(KEY_SPACE)
		else:
			_good(await _until(func() -> bool: return Game.level.hud._open is CoopLostScreen, 8.0), "the guest is told")
			_bot.free()
			Game.to_title()
			await _until(func() -> bool: return Game.level == null and not Game.is_busy(), 20.0)
			_note("lost")
			await get_tree().create_timer(1.0).timeout
		return await _back_in()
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
