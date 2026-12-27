extends "res://levels/l3_cisterns/test/pair_tide.gd"
# The Choir for two (pair_choir.gd): the threads hold, a knock parts them and draws what hunts there, the boards tell where it is.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l3_cisterns/test/pair_listen.gd delay=40 loss=2 most=600 rooms=choir   or alone

func _spared() -> Array:
	return [&"Stand", &"Nave", &"LoftFight"]

func _at_board(post: int) -> Vector3:
	return PairChoir.POSTS[post] + Vector3(0, -1.3, 1.1)

func _pipe(piece: PairChoir, id: String) -> Handle:
	return piece._handles.filter(func(h: Handle) -> bool: return h.name == id)[0]

func _calm_air(piece: PairChoir) -> void:
	# The turn of the tide: the air stands still
	if host:
		WorldFx.current.time = WorldFx.current.tide_period * 0.25 - 4.0
	await _ticks_until(func() -> bool: return not piece.windy, 30.0)

func _knocks(piece: PairChoir, id: String, done: Callable, longest: float) -> bool:
	return await _grip(_pipe(piece, id), done, longest)

func _side(piece: PairChoir, i: int, at: Vector3) -> float:
	return piece._curtains[i].to_local(at).z

func _choir() -> void:
	var piece := _find("PairChoir") as PairChoir
	if not _good(piece != null and piece._handles.size() == 10 and piece._mouths.all(func(m: Array) -> bool: return m.size() == 3), "two boards of five pipes, and each comes out somewhere"):
		return
	var map := piece.get_world_3d().navigation_map
	if host:
		_send(piece, map)
	# Every pipe on the board can be told from the next by whoever stands before it
	for post in 2:
		if (post == 0) == host:
			_put(_at_board(post))
			await _secs(0.7)
			var lost := []
			for p: Array in PairChoir.PIPES:
				var h := _pipe(piece, p[0] + str(post))
				if not await _ticks_until(func() -> bool:
					_look(h.use_point())
					return _player.interact.target == h, 1.5):
					lost.append(h.name)
			_good(lost.is_empty(), "each pipe of board %d can be taken hold of from %s; not %s" % [post, _here(), lost])
	await _meet("choir 1")
	# The threads hold whoever comes without a knock
	if not host:
		for i in 2:
			var c := piece._curtains[i]
			_put(c.to_global(Vector3(0, 1.2, 2.2)))
			await _secs(0.8)
			for across: float in [0.0, -1.6, 1.6]:
				await _straight_for(c.to_global(Vector3(across, 1.0, -3.0)), 2.0)
				_put(_player.global_position + c.global_basis.z * 0.8 + Vector3.UP * 0.2)
			_good(_side(piece, i, _player.global_position) > 0.0, "the threads hold at %d: %.2f" % [i, _side(piece, i, _player.global_position)])
	await _meet("choir 2")
	# What walks there goes to where it knocks, and both boards tell it
	await _calm_air(piece)
	if host:
		var thing := piece._things(0)[0]
		var low: Vector3 = PairChoir.PIPES[0][1]
		_put(_at_board(0))
		await _secs(0.5)
		_send(piece, map)
		var near := [99.0]
		var told := [0]
		await _knocks(piece, "Low0", func() -> bool:
			near[0] = minf(near[0], thing.global_position.distance_to(low))
			told[0] = maxi(told[0], piece.near & 3)
			return near[0] < 3.0 and told[0] >= 2, 14.0)
		await _secs(1.0)
		_bot._key("use", false)
		_good(near[0] < 3.0, "it goes to the knock: %.1f m from it, %s" % [near[0], Enemy.State.keys()[thing.state]])
		_good(told[0] >= 2, "and the board tells it: %d" % told[0])
		_good(not thing.is_hunting(), "without finding anybody out")
		_note("lured")
	else:
		var seen := [0.0]
		_put(Vector3(35.0, 11.3, -33.5))
		await _ticks_until(func() -> bool:
			seen[0] = maxf(seen[0], (piece._mouths[0][1] as PairChoir.PipeMouth)._bristle)
			return _noted("lured"), 40.0)
		_good(seen[0] > 0.5, "the other board shows it on this side as well: %.2f" % seen[0])
	await _meet("choir 3")
	# Through, one after the other
	for turn in 2:
		var knocker := host if turn == 0 else not host
		var i := 1 if turn == 0 else 0
		var pipe: String = ["LowThreads", "HighThreads"][i] + str(turn)
		var c := piece._curtains[i]
		if knocker:
			_put(_at_board(turn))
			await _secs(0.5)
			await _until(func() -> bool: return _noted("before %d" % turn), 20.0)
			_good(await _knocks(piece, pipe, func() -> bool: return _noted("through %d" % turn), 25.0), "%s is knocked until they are through: %s" % [pipe, _button(_pipe(piece, pipe))])
			_bot._key("use", false)
			if turn == 0:
				var took := [0.0]
				await _ticks_until(func() -> bool:
					took[0] += 1.0 / 60.0
					return not c._shape.disabled, 6.0)
				_good(took[0] < _way(map, _player.global_position, c.global_position) / 9.0, "let go, they come down in %.1f s, and from the board it is %.0f m" % [took[0], _way(map, _player.global_position, c.global_position)])
		else:
			_put(c.to_global(Vector3(0, 1.2, 1.7)))
			await _secs(0.6)
			_note("before %d" % turn)
			_good(await _ticks_until(func() -> bool: return c._shape.disabled, 12.0), "the threads part")
			await _straight_for(c.to_global(Vector3(0, 1.4, -3.4)), 3.0)
			_good(_side(piece, i, _player.global_position) < -1.0, "through: %.1f" % _side(piece, i, _player.global_position))
			_note("through %d" % turn)
			_put(Vector3(33.5, 11.3, -33.5))
		await _meet("choir 4 %d" % turn)
	_good(await _ticks_until(func() -> bool: return piece.been and piece.one and piece._curtains.all(func(k: PairThreads.KnitCurtain) -> bool: return k._shape.disabled), 6.0), "both have been in the loft: the threads stay up on this side")
	if host:
		_good(piece._things(0)[0].patrol.name == &"NaveWalk", "and it walks its old round: %s" % piece._things(0)[0].patrol.name)
		_good(piece.save_state() == true, "which is kept")

## What walks the galleries, at their far end and with nobody on its mind.
func _send(piece: PairChoir, map: RID) -> void:
	var thing := piece._things(0)[0]
	thing.global_position = NavigationServer3D.map_get_closest_point(map, Vector3(28.4, 8.0, -16)) + Vector3.UP * 0.1
	thing.senses.target = null
	thing.senses.awareness = 0.0
	thing._set_fighting(false)
	thing._to(Enemy.State.IDLE)

func _way(map: RID, from: Vector3, to: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	var long := 0.0
	for i in range(1, path.size()):
		long += path[i].distance_to(path[i - 1])
	return long

func _straight_for(to: Vector3, longest: float) -> void:
	var time := 0.0
	while time < longest and Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z).length() > 0.5:
		_look(Vector3(to.x, _player.view.aim_origin().y, to.z))
		_bot._key("forward", time > 0.2)
		await _tick()
		time += 1.0 / 60.0
	_bot._key("forward", false)

## The other has gone: after half a minute the way is one player's.
func _alone() -> void:
	var piece := _find("PairChoir") as PairChoir
	await _meet("alone 1")
	if not host:
		_note("end")
		await _secs(1.0)
		Coop.leave()
		await _until(func() -> bool: return _noted("end"), 90.0)
		return
	await _until(func() -> bool: return not Coop.together(), 30.0)
	_good(piece._curtains.all(func(k: PairThreads.KnitCurtain) -> bool: return not k._shape.disabled), "at first the threads hang")
	_good(await _until(func() -> bool: return piece.one and piece._curtains.all(func(k: PairThreads.KnitCurtain) -> bool: return k._shape.disabled), CoopTale.ALONE + 15.0), "left alone, they are up")
