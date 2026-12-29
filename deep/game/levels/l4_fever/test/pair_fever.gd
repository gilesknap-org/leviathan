extends "res://levels/l3_cisterns/test/pair_tide.gd"
# Two games go through what the Fever asks of two (deep/docs/COOP_STORY.md, section 14): the nerve, the two nodes, the ride, the
# wardens, the chase, and what blows on its own.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l4_fever/test/pair_fever.gd delay=40 loss=2 most=300 rooms=nerve   or apart, waiter, slow, back, early, held, siege, rings, garden, canal, ride, wardens, shot, midway, chase, winds, joined by +

var _port := 0
## Scenes are left to run.
var _watching := false

func play(args: PackedStringArray) -> void:
	_port = int(args[1])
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
		Game.start_level(&"l4_fever")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l4_fever", 120.0 if DisplayServer.get_name() == "headless" else 400.0), "both are down there"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	# Not in the moment before it either: the opening ends by putting both where the level begins
	await _until(func() -> bool: return Coop.tale.begun() and not Story.in_cutscene, 60.0)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			zone.load_state(true)
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("_" + part_)
		await _meet("done " + part_)
	await _meet("end")

func _land(at: Vector3) -> Vector3:
	var hit := _level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 6.0, Layers.WORLD))
	return hit.position + Vector3.UP * 0.05 if hit else at

# ---- the nerve ---------------------------------------------------------

## Four taps, `gap` apart, each by whoever `whose` says for its side. Both count from the same moment.
func _answer(p: RhythmPuzzle, turn: String, gap: float, sides: Array) -> void:
	var theirs: float = await _swap("tap " + turn, Coop.clock())
	var from := maxf(theirs, Coop.clock()) + 0.8
	for i in sides.size():
		await _ticks_until(func() -> bool: return Coop.clock() >= from + i * gap, 9.0)
		if sides[i] == (0 if host else 1):
			p._sides[sides[i]].press()

func _nerve() -> void:
	var p := _level.find_children("*", "RhythmPuzzle", true, false)[0] as RhythmPuzzle
	if not _good(p.pair and p._sides.size() == 2, "there are two skins"):
		return
	var mine := p._sides[0 if host else 1]
	_put(p.to_global(mine.position * Vector3(1, 0, 1) + Vector3(0, 0.05, 0.95)))
	await _meet("in with it")
	await _secs(1.0)
	_good(p.in_turn() and not p._drum.enabled, "and nothing in the middle")
	_good(p._sides[0].global_position.distance_to(p._sides[1].global_position) > 7.0, "too far apart for one")
	# By hand, whichever side: the skin can be reached
	var heard := [0]
	mine.pressed.connect(func(_k: KeyPiece) -> void: heard[0] += 1)
	_good(await _press(mine.use_point(), func() -> bool: return heard[0] > 0, 0.0), "a hand reaches it")
	await _secs(3.0)
	# Do both hear it call at the same moment?
	# Two calls each: one machine may have begun to listen just after a call that the other still heard
	var began: Array[float] = []
	for i in 2:
		await _ticks_until(func() -> bool: return not p._pattering and not p.answering, 9.0)
		await _ticks_until(func() -> bool: return p._pattering, 9.0)
		began.append(Coop.clock())
	var other: Array = await _swap("called", began)
	var gap := INF
	for a: float in began:
		for b: float in other:
			gap = minf(gap, absf(a - b))
	_good(gap < 0.25, "both hear it at once: %.3f s apart" % gap)
	# One alone, from one side only
	var was := p.spacing
	await _answer(p, "alone", was * 1.4, [0, 0, 0, 0])
	await _secs(2.0)
	_good(p.spacing == was, "one side alone does not calm it")
	# From both, but begun on the wrong one
	await _answer(p, "wrong", was * 1.4, [1 - p.first, p.first, 1 - p.first, p.first])
	await _secs(2.0)
	_good(p.spacing == was, "nor the wrong side first")
	for turn in 9:
		if p.is_solved:
			break
		var before := p.spacing
		var f := p.first
		await _answer(p, "turn %d" % turn, before * 1.38, [f, 1 - f, f, 1 - f])
		await _ticks_until(func() -> bool: return p.spacing > before or p.is_solved, 5.0)
		_good(p.spacing > before, "answered in turn it comes along: %.2f to %.2f" % [before, p.spacing])
		await _secs(0.4)
		var there: Variant = await _swap("then %d" % turn, [p.spacing, p.first])
		_good(there is Array and absf(there[0] - p.spacing) < 0.002 and there[1] == p.first, "both have it alike: %s" % [there])
	_good(await _ticks_until(func() -> bool: return p.is_solved, 5.0), "and it is well")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l4_nursery")), 8.0), "the place heals")
	await _secs(2.0)
	_good(p._drum.enabled and p._drum.visible, "and there is one skin for whoever likes")

## Slower than the first call by more than double: from two sides that is still an answer. Much too slow is not, and it says so.
func _slow() -> void:
	var p := _level.find_children("*", "RhythmPuzzle", true, false)[0] as RhythmPuzzle
	_put(p.to_global(p._sides[0 if host else 1].position * Vector3(1, 0, 1) + Vector3(0, 0.05, 0.95)))
	await _meet("in")
	await _secs(1.0)
	var was := p.spacing
	var f := p.first
	await _answer(p, "far too slow", 1.0, [f, 1 - f, f, 1 - f])
	var low := [9.0]
	await _ticks_until(func() -> bool:
		low[0] = minf(low[0], p._your_beads[0].position.y)
		return false, 2.6)
	_good(p.spacing == was, "far too slow it does not come along")
	_good(low[0] < 1.4, "and the beads sink away: %.2f" % low[0])
	await _meet("sunk")
	f = p.first
	await _answer(p, "slow", 0.6, [f, 1 - f, f, 1 - f])
	_good(await _ticks_until(func() -> bool: return p.spacing > was, 5.0), "0.6 s from side to side: it comes along, %.2f" % p.spacing)

# ---- one after the other -----------------------------------------------

## The first goes on past the wardens while the other is still at the rope.
func _apart() -> void:
	var blocked := func() -> bool: return _player.test_move(Transform3D(Basis.IDENTITY, Vector3(0, 9.9, 60)), Vector3(0, 0, -7))
	_put(Vector3(-1, 9.6, 100) if host else Vector3(0, 9.6, 80))
	await _meet("apart")
	if not host:
		_put(Vector3(0, 9.6, 74))
		await _secs(1.0)
		_put(Vector3(0, 9.7, 60))
	await _secs(1.0)
	_good(not Game.flag(&"warden_truce"), "nobody has met them")
	_good(blocked.call(), "and nobody gets past them alone")
	await _meet("tried")
	if host:
		_put(Vector3(-1, 9.6, 80))
		await _secs(0.5)
		_put(Vector3(0, 9.6, 74))
	_good(await _until(func() -> bool: return bool(Game.flag(&"warden_truce")) and not Story.in_cutscene, 90.0), "the other comes, and they meet")
	await _secs(3.5)
	_good(not blocked.call(), "then the way on is open")

## Whoever waits in the court leaves the game: the other, far off, is not fetched into the meeting, and still has it on the way.
func _waiter() -> void:
	_put(Vector3(-13, 25.1, 126) if host else Vector3(0, 9.6, 80))
	await _meet("waiter")
	if not host:
		_put(Vector3(0, 9.6, 74))
		await _secs(2.0)
	await _go_and_come(func() -> void:
		await _secs(3.0)
		_good(not Game.flag(&"warden_truce") and not Story.in_cutscene and _player.global_position.y > 20.0, "nobody meets them from afar")
		_put(Vector3(0, 9.6, 74))
		_good(await _until(func() -> bool: return bool(Game.flag(&"warden_truce")), 60.0), "alone in the court, one meets them"))

## The guest leaves and comes back; the host does something meanwhile.
func _go_and_come(meanwhile: Callable) -> void:
	var where := Game.level_id
	await _meet("going")
	if not host:
		await _secs(0.5)
		Coop.leave()
		await _secs(1.5)
		_good(await _join(_port), "the guest is let in again")
	else:
		await _until(func() -> bool: return Coop.link.other == 0, 20.0)
		await meanwhile.call()
	_good(await _until(func() -> bool: return _both() and Game.level_id == where and (not Coop.tale.has_method(&"begun") or Coop.tale.call(&"begun")), 90.0), "both are there again")
	_take_over()
	_hands(false)

## One goes, the other carries on alone, and the first comes back.
func _back() -> void:
	await _go_and_come(func() -> void: Coop.tale.go_alone())
	var n := _find("GardenNode") as FeverNode
	_good(Coop.paired, "it is a game for two again")
	_good(n.sinew != null, "with a ring for whoever is here")
	await _meet("back")

## The last cure is done while the guest is still on the way in.
func _early() -> void:
	if host:
		Game.set_flag(&"l4_garden")
		Game.set_flag(&"l4_nursery")
	await _go_and_come(func() -> void:
		await _until(func() -> bool: return Coop.tale._wants_in >= 0 or Coop.tale.settled(), 60.0)
		_good(not Coop.tale.settled(), "in time")
		Game.set_flag(&"l4_canal"))
	var things := _level.find_children("Siege*", "Pickup", true, false)
	_good(things.size() > 0 and await _ticks_until(func() -> bool: return things.all(func(t: Pickup) -> bool: return is_instance_valid(t) and t.visible), 12.0), "what the siege is fought with is there")
	_good((_level.get("healed") as Array)[2] > 0.0, "and the canal heals here")

## Somebody rides through the great valve late: it stays open for both.
func _held() -> void:
	var valve := _find("GreatValve") as FeverValve
	_good(await _ticks_until(func() -> bool: return valve.passable(), 14.0), "it opens on the beat")
	await _meet("open")
	var from := Time.get_ticks_msec()
	var least := [1.0]
	await _ticks_until(func() -> bool:
		if host and Time.get_ticks_msec() - from > 1000:
			valve.hold_open()
		least[0] = minf(least[0], valve.open)
		return false, 7.5)
	_good(least[0] > 0.55, "and does not shut on them: %.2f" % least[0])
	await _meet("through")
	_good(await _ticks_until(func() -> bool: return not valve.want, 6.0), "then it shuts")

## The last cure, with one of them in the hall and the other far off.
func _siege() -> void:
	if host:
		_level.find_child("Hold", true, false).done = false
		Game.set_flag(&"l4_garden")
		Game.set_flag(&"l4_nursery")
	_put(_land(Vector3(3, 0.4, 20)) if host else _land(Vector3(29, -5, -48.5)))
	await _secs(5.0)
	await _meet("one in the hall")
	if host:
		Game.set_flag(&"l4_canal")
	await _secs(5.0)
	_good(not Game.flag(&"l4_lamps"), "it waits for the other")
	await _meet("waited")
	if not host:
		_put(_land(Vector3(5, 0.4, 20)))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l4_lamps")), 6.0), "both there: it begins")
	var things := _level.find_children("Siege*", "Pickup", true, false)
	_good(things.all(func(t: Pickup) -> bool: return t.visible), "with what it is fought with")
	await _secs(4.0)
	_good(Game.objective.begins_with("Defend"), "and it says so: %s" % Game.objective)

## The bore heals behind them, and parts again for whoever wants to go back.
func _rings() -> void:
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			zone.done = true
		Game.set_flag(&"l4_gate")
		Game.set_flag(&"l4_bore")
	# Right after a load a lost packet is sent again after a second, and one lost twice after three; what was said later waits behind it
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l4_bore")), 12.0), "the way down is open")
	var rig: FeverRig = _level.get("rig")
	var side := Vector3(0.6 if host else -0.6, 0.4, 0)
	for id: String in ["Closing0", "Closing2"]:
		var v := _find(id) as FeverValve
		var ring := rig.distance(v.global_position)
		var far: float = _level.get("CLOSING")[id]
		await _meet("before " + id)
		_put(rig.at(far + 5.0) + side)
		_good(await _ticks_until(func() -> bool: return v.open <= 0.0, 9.0), "%s heals shut behind both" % id)
		await _meet("shut " + id)
		if host:
			_put(rig.at(ring + 3.0) + side)          # one is enough, and the other hears of it
		_good(await _ticks_until(v.passable, 6.0), "and parts for the one who comes back")
		await _meet("parted " + id)
		if host:
			_put(rig.at(ring - 8.0) + side)
		await _secs(4.0)
		_good(v.passable(), "it stays open while one is behind it")
		await _meet("behind " + id)
		if host:
			_put(rig.at(far + 5.0) + side)
		_good(await _ticks_until(func() -> bool: return v.open <= 0.0, 9.0), "and shuts once both are past it again")

# ---- the nodes ---------------------------------------------------------

func _garden() -> void:
	await _node("GardenNode", &"l4_garden")

func _canal() -> void:
	await _node("CanalNode", &"l4_canal")

func _node(id: String, flag: StringName) -> void:
	var n := _find(id) as FeverNode
	var s := n.sinew
	if not _good(s != null, "it is laid out for two"):
		return
	var ring := s._ring
	var way := ((n.global_position - ring.global_position) * Vector3(1, 0, 1)).normalized()
	_good((ring.global_position - n._use.global_position).length() > 5.2, "ring and node are too far apart for one: %.1f m" % ring.global_position.distance_to(n._use.global_position))
	var by := ring.global_position - Vector3.UP * NodeSinew.HIGH
	if host:
		_put(_land(by + way * 0.95))
	else:
		_put(_land(n.global_position - way * 2.1 + Vector3.UP * 0.4))
	await _meet("at " + id)
	await _secs(0.6)
	_good(not ring.enabled and not n.is_open, "nothing to hold while its feeders live")
	await _meet("seen shut " + id)
	if host:
		for f: FeverFeeder in n._mine():
			f.smash()
	_good(await _ticks_until(func() -> bool: return n.is_open and s.spread > 0.9, 6.0), "it opens for both")
	# While it shows itself it is only to be looked at
	if not host:
		_good(not await _press_long(n._use.global_position, func() -> bool: return bool(Game.flag(flag)), 4.0), "nobody burns it before somebody holds the ring")
		_bot._key("use", false)
	_good(await _ticks_until(func() -> bool: return s.spread < 0.05, 14.0), "and folds up again")
	if not host:
		_look(n._use.global_position)
		await _secs(0.4)
		_look(n._use.global_position)
		await _tick()
		_good(n._use.prompt(_player).begins_with("Pull the ring"), "it says why: %s" % n._use.prompt(_player))
		_good(not await _press_long(n._use.global_position, func() -> bool: return bool(Game.flag(flag)), 4.0), "shut it does not burn")
		_bot._key("use", false)
	await _meet("shut " + id)
	if host:
		_good(await _grip(ring, func() -> bool: return bool(Game.flag(flag)), 14.0), "one holds it open until it is burnt")
		_bot._key("use", false)
	else:
		_good(await _ticks_until(func() -> bool: return s.spread > 0.9, 8.0), "the other sees it open")
		_good(await _press_long(n._use.global_position, func() -> bool: return bool(Game.flag(flag)), 9.0), "and burns it: %s" % n._use.prompt(_player))
		_bot._key("use", false)
	await _secs(2.0)
	_good(n._burn > 0.2 and not n._use.enabled and not ring.enabled, "burnt out here")

# ---- the ride ----------------------------------------------------------

func _ride() -> void:
	var canal := _find("Canal") as FeverCanal
	var dock := canal.at("spring", canal.dock_at)[0]
	_put(_land(Vector3(49, -2.9, 9)))
	await _meet("at the dock")
	var raft := func() -> FeverClot:
		for c in canal.rafts:
			if c.global_position.distance_to(dock) < 2.5:
				return c
		return null
	_good(await _ticks_until(func() -> bool: return raft.call() != null, 40.0), "a clot comes to the dock")
	await _meet("a clot")
	# Counted by name, for only the host knows its branch
	var c: FeverClot
	if host:
		await _ticks_until(func() -> bool: return raft.call() != null and (raft.call() as FeverClot)._speed < 0.1, 40.0)
		c = raft.call()
	var name_: Variant = await _swap("which", String(c.name) if host else "")
	if not host:
		c = canal.get_node(String(name_))
	var on := func(aside: Vector3) -> void: _put(c.global_position + aside + Vector3.UP * 0.75)
	if host:
		on.call(Vector3.ZERO)
		await _secs(5.0)
		_good(c.global_position.distance_to(dock) < 2.5, "it does not leave without the other: %.1f m" % c.global_position.distance_to(dock))
	await _meet("one is on it")
	if not host:
		on.call(Vector3(0, 0, 0.8))
	await _secs(1.0)
	if host:
		_good(c.riders.size() == 2, "both are on it: %d" % c.riders.size())
	_good(await _ticks_until(func() -> bool: return c.global_position.distance_to(dock) > 6.0, 10.0), "and off it goes")
	_good(_player.global_position.distance_to(c.global_position) < 3.0, "with whoever is here: %.1f m" % _player.global_position.distance_to(c.global_position))
	var went: Array[String] = []
	if host:
		canal.entered.connect(func(b: String) -> void: went.append(b))
	# Leaning: first one alone, then both the same way
	var lean := func(how: float, time: float) -> float:
		var from := c.side
		for i in int(time / 0.25):
			var dir: Vector3 = canal.at(c.branch, c.along)[1] if host else Vector3.ZERO
			if host:
				_put(c.global_position + dir.cross(Vector3.UP) * how + Vector3.UP * 0.55)
			await _secs(0.25)
		return c.side - from
	if host:
		c.side = 0.0
		var one: float = await lean.call(1.3, 1.0)
		_good(one > 0.3, "one leaning brings it over: %.2f" % one)
		on.call(Vector3(0, 0, -0.5))             # not left at the rim, for a wall to brush them off
	await _meet("leant")
	_good(await _ticks_until(func() -> bool: return c.global_position.distance_to(canal.basin) < 9.0 or _player.global_position.distance_to(c.global_position) > 4.0, 75.0), "it goes all the way down")
	_good(_player.global_position.distance_to(c.global_position) < 4.0, "and nobody has been lost: %.1f m, %s" % [_player.global_position.distance_to(c.global_position), went])

# ---- the wardens -------------------------------------------------------

func _wardens() -> void:
	_put(Vector3(-1, 9.55, 81) if host else Vector3(1.5, 9.55, 84))
	await _meet("before the court")
	_good(_heads().max() < 0.7, "they lie asleep: heads at %s m" % [_heads()])
	if not host:
		_put(Vector3(0, 9.6, 74))                # whoever is first: here it is the guest
	await _ticks_until(func() -> bool: return Story.in_cutscene, 30.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_good(_heads().min() > 1.2 and _level.find_children("Kin*", "Warden", true, false).all(func(w: Warden) -> bool: return w.model.position.y == 0.0), "and are on their feet as the scene begins: heads at %s m" % [_heads()])
	_good(await _until(func() -> bool: return bool(Game.flag(&"warden_truce")) and not Story.in_cutscene, 90.0), "both see the meeting through")
	await _secs(1.0)
	var gap := _player.global_position.distance_to(_pal().global_position)
	_good(gap > 0.9 and gap < 6.0, "and stand together after it: %.1f m" % gap)
	var them := _level.find_children("Kin*", "Warden", true, false)
	_good(them.size() == 4 and them.all(func(w: Warden) -> bool: return w.alive), "all four are there: %d" % them.size())
	await _secs(2.0)
	var with := them.filter(func(w: Warden) -> bool: return w in _player.get_collision_exceptions())
	_good(with.size() >= 2, "those who come along let one by: %d" % with.size())
	# One goes ahead: a warden comes with whoever is near
	_put(Vector3(-1.5, 9.6, 50) if host else Vector3(1.5, 9.6, 48))
	await _secs(9.0)
	var near := them.filter(func(w: Warden) -> bool: return w.global_position.distance_to(_player.global_position) < 11.0)
	_good(near.size() >= 1, "and they come along: %d near" % near.size())

## A shot from afar wakes two of them. A guest who comes back finds those up and the others lying.
func _shot() -> void:
	_put(Vector3(-13, 25.1, 126) if host else Vector3(-11, 25.1, 126))
	await _go_and_come(func() -> void:
		for id: String in ["A", "B"]:
			var w := _find("Kin" + id) as Warden
			w.take_hit(Hit.make(1.0, &"rivet", null, w.global_position + Vector3.UP * 0.4, Vector3.FORWARD)))
	await _secs(2.0)
	for id: String in ["A", "B", "C", "D"]:
		var w := _find("Kin" + id) as Warden
		_good((w.model.position.y == 0.0) == (id in ["A", "B"]) and w.model._frozen == (id in ["C", "D"]), "%s %s: %.3f m" % [id, "is up" if id in ["A", "B"] else "lies asleep", w.model.position.y])
	await _meet("seen them")

## The guest comes back while they bow, and sees them bow, and walk afterwards.
func _midway() -> void:
	_watching = true
	_put(Vector3(-13, 25.1, 126) if host else Vector3(-11, 25.1, 126))
	await _meet("midway")
	var bowed := folder.path_join("bowed")
	var a := _find("KinA") as Warden
	if host:
		await _until(func() -> bool: return Coop.link.other == 0, 20.0)
		_put(Vector3(0, 9.6, 74))
		_good(await _until(func() -> bool: return Story.in_cutscene and a.model.held() == &"bow", 60.0), "the nearest bows")
		FileAccess.open(bowed, FileAccess.WRITE).store_8(1)
	else:
		await _secs(0.5)
		Coop.leave()
		await _until(func() -> bool: return FileAccess.file_exists(bowed), 90.0)
		_good(await _join(_port), "the guest is let in again")
	_good(await _until(func() -> bool: return _both() and Game.level_id == &"l4_fever" and Coop.tale.begun(), 90.0), "both are there again")
	_level = Game.level
	a = _find("KinA")
	_good(not Game.flag(&"warden_truce"), "it is still going on")
	_good(await _until(func() -> bool: return a.model.held() == &"bow" and a.model.player.assigned_animation == &"bow", 3.0), "it bows here too")
	_watching = false
	_good(await _until(func() -> bool: return bool(Game.flag(&"warden_truce")) and not Story.in_cutscene, 90.0), "it ends")
	_take_over()
	_hands(false)
	_put(Vector3(-1.5, 9.6, 50) if host else Vector3(1.5, 9.6, 48))
	var walked := {}
	await _ticks_until(func() -> bool:
		for id: String in ["A", "B"]:
			if (_find("Kin" + id) as Warden).model.player.current_animation in ["walk", "run"]:
				walked[id] = true
		return false, 9.0)
	_good(walked.size() == 2, "both walk on legs that move: %s" % [walked.keys()])
	for id: String in ["A", "B", "C", "D"]:
		var w := _find("Kin" + id) as Warden
		var off: float = w.model._followers.map(func(b: Array) -> float: return Vector2(b[0].global_position.x - w.global_position.x, b[0].global_position.z - w.global_position.z).length()).max()
		_good(not w.model.held() and not w.model._frozen and off < 2.0, "%s is out of its bow, and its hitboxes are with it: %.1f m" % [id, off])

func _skip_scenes() -> void:
	var held := false
	while is_inside_tree():
		var want := Story.in_cutscene and not _watching
		if held != want:
			held = want
			_press_key(KEY_E, held)
		await get_tree().process_frame

func _heads() -> Array:
	return _level.find_children("Kin*", "Warden", true, false).map(func(w: Warden) -> float: return snappedf(w.model.bone_position("head").y - w.global_position.y, 0.01))

# ---- the chase ---------------------------------------------------------

func _chase() -> void:
	var rig := _find("Rig") as FeverRig
	if host:
		for id: StringName in [&"warden_truce", &"l4_hub", &"l4_garden", &"l4_canal", &"l4_nursery", &"l4_healed", &"l4_lamps", &"l4_gate"]:
			Game.set_flag(id)
	await _secs(2.0)
	_put(rig.at(6.0) + Vector3(-1.0 if host else 1.0, 0.4, 0))
	await _meet("at its mouth")
	_put(rig.at(16.0) + Vector3(-1.0 if host else 1.0, 0.4, 0))
	_good(await _ticks_until(func() -> bool: return rig.running and rig.visible, 5.0), "it runs here")
	# The guest goes ahead, and the host stays behind
	for i in 8:
		if not host:
			_put(rig.at(16.0 + i * 6.0) + Vector3(0, 0.4, 0))
		await _secs(1.0)
	var theirs: float = await _swap("rig", rig.along)
	_good(absf(theirs - rig.along) < 6.0, "both have it in the same place: %.1f and %.1f" % [rig.along, theirs])
	_good(rig.along > 58.0 + 10.0, "and it keeps ahead of the first of them: %.1f" % rig.along)
	var ring := _find("Closing0") as FeverValve
	if not host:
		_put(rig.at(80.0) + Vector3(0, 0.4, 0))
	await _secs(2.0)
	_good(ring.want, "nothing shuts between them")
	await _meet("one is through")
	if host:
		_put(rig.at(78.0) + Vector3(0, 0.4, 0))
	_good(await _ticks_until(func() -> bool: return not ring.want, 5.0), "it shuts behind them both")
	# To the end: it goes through on both
	_put(rig.at(168.0) + Vector3(0, 0.4, 0))
	_good(await _ticks_until(func() -> bool: return rig.gone, 40.0), "and it breaks through here: %.1f" % rig.along)
	await _secs(1.0)
	_good(not (_find("LastRing") as FeverValve).want, "and the last ring shuts")

# ---- what blows --------------------------------------------------------

func _winds() -> void:
	_put(_land(Vector3(3, 0.4, 20) if host else Vector3(5, 0.4, 20)))
	await _meet("in the hall")
	var jet := _find("BoreJet0") as FeverSteam
	await _ticks_until(func() -> bool: return not jet.active, 6.0)
	_good(await _ticks_until(func() -> bool: return jet.active, 6.0), "the torn line blows here")
	var when := Coop.clock()
	var theirs: float = await _swap("blows", when)
	var off := absf(fposmod(when - theirs + 2.6, 5.2) - 2.6)
	_good(off < 0.3, "at the same time: %.2f s apart" % off)
	_good(await _ticks_until(func() -> bool: return not jet.active, 6.0), "and rests")
	var air := _level.find_children("*", "FeverBreath", true, false)[0] as FeverBreath
	await _secs(1.0)
	_good(air._player == _player, "the air of this machine carries whoever is here")
	if not host:
		_put(Vector3(0, 9.55, 60))
	await _meet("one has gone")
	await _secs(1.0)
	_good(air._player == (_player if host else null), "and nobody else")
	var flow: float = await _swap("flow", FeverBreath.flow)
	_good(absf(flow - FeverBreath.flow) < 0.4, "both breathe alike: %.2f and %.2f" % [flow, FeverBreath.flow])
