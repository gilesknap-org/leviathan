extends "res://levels/l1_station/test/pair_walk.gd"
# What must never happen to two in Station Nine, one room at a time. In two processes, like pair_walk.gd:
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_mends.gd delay=40 loss=2 most=300 rooms=33-33+calm
#   18  the valve room: read with the nose to the wall, and a door that shuts on nobody; then solved
#   27  the shaft: the sense leads to the latches still held, after a reload too, and only then on; whoever is below stays below
#   33  one thing lying between two is taken once; and the lift goes with both or not at all

func _all_steps(to: int) -> void:
	# It goes back to the save by itself, several times
	if at_step == 27:
		await _latches()
		at_step += 1
	await super(to)

func _whole_step(i: int) -> void:
	match i:
		18:
			await _doorway()
		33:
			await _one_pickup()
			await _lift()
	await super(i)

func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await _tick()

func _put(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()

# ---- the valve room ----------------------------------------------------

## The host stands in every spot about the glass door while the guest is deep in one half and then in the other.
func _doorway() -> void:
	var room: PairValves = _level.get_node(^"Play/PairValves")
	_hands(false)
	for south: bool in [true, false]:
		if not host:
			_put(Vector3(-13, -3.95, -46.0) if south else Vector3(-17.5, -3.95, -50.0))
		await _meet("doorway %s" % south)
		await _wait(1.0)
		if host:
			var bad := 0
			var shut := 0
			for x: float in [-11.6, -11.2, -10.6, -10.0, -9.4, -8.9]:
				for z: float in [-1.0, -0.8, -0.65, -0.3, 0.0, 0.3, 0.75, 0.9, 1.1]:
					# Inside the wall there is nowhere to stand
					if absf(z) < 0.62 and absf(x + 10.0) > 0.42:
						continue
					_put(Vector3(x, -3.95, PairValves.WALL + z))
					var least := INF
					for k in 80:
						await _tick()
						var pane := room.door.body.global_position
						var off := (_player.global_position - pane).abs() - room.door.size * 0.5
						if room.door.t < 1.0:
							least = minf(least, maxf(off.x, off.z))
					shut += int(room.door.t <= 0.0)
					# The body is 0.34 m round
					if least < 0.33 or absf(_player.global_position.z - PairValves.WALL - z) > 0.12 or absf(_player.global_position.x - x) > 0.12:
						bad += 1
						_say("   from %+.2f %+.2f moved to %s, the pane %.2f m off, open %.2f" % [x, z, _here(), least, room.door.t])
			_good(bad == 0 and shut > 0, "the glass door shuts on nobody, the other %s of it: shut %d times, %d bad" % ["south" if south else "north", shut, bad])
			_put(Vector3(-13.6, -3.95, -50.4))
		await _meet("doorway over %s" % south)
	# And whoever stands at the wall where the pane goes when it opens is put aside, not shut in behind it
	if host:
		_put(Vector3(-11.8, -3.95, PairValves.WALL + 0.62))
	else:
		_put(Vector3(-13.6, -3.95, -50.4))
	_good(await _ticks_until(func() -> bool: return room.valves.sealed, 6.0), "shut, with one nose to the wall beside the door")
	await _meet("doorway aside")
	if not host:
		_put(Vector3(-10, -3.95, -56))
	else:
		_good(await _ticks_until(func() -> bool: return room.door.is_open(), 6.0), "it opens when the other goes")
		await _wait(0.5)
		var pane := (_player.global_position - room.door.body.global_position).abs() - room.door.size * 0.5
		_good(maxf(pane.x, pane.z) > 0.3 and _player.global_position.z > PairValves.WALL + 0.6, "and has gone past whoever stood there: %s, %.2f m off" % [_here(), maxf(pane.x, pane.z)])
		var was := _player.global_position
		_bot._key("back", true)
		_look(Vector3(_player.global_position.x, -2.3, PairValves.WALL))
		await _wait(0.6)
		_bot.release_all()
		_good(_player.global_position.distance_to(was) > 0.8, "who can walk away: %.1f m" % _player.global_position.distance_to(was))
	await _meet("doorway aside over")
	_put(Vector3(-10.0 + (0.6 if host else -0.6), -3.95, -50.2))
	await _wait(1.5)
	await _meet("doorway done")

# ---- the shaft ---------------------------------------------------------

func _pointed() -> Array:
	return get_tree().get_nodes_in_group(&"objective").filter(func(m: ObjectiveMarker) -> bool: return m.active and _level.is_ancestor_of(m)) \
			.map(func(m: ObjectiveMarker) -> String: return String(m.name))

func _points_to(want: Array, what: String) -> void:
	await _wait(1.0)
	var on := _pointed()
	on.sort()
	_good(on == want, "%s the sense leads to %s" % [what, on])

func _shaft() -> PairShaft:
	return _level.get_node(^"Play/PairShaft")

## Both down, and back at the last save.
func _back(what: String) -> void:
	await _meet("back " + what)
	_player.invulnerable = false
	_player._die(Hit.make(100000.0, &"test", null, _player.global_position, Vector3.UP))
	var from := Time.get_ticks_msec()
	while not dead and Time.get_ticks_msec() - from < 30000:
		await get_tree().process_frame
	_good(dead, "both down %s" % what)
	for i in 10:
		await get_tree().physics_frame
	if not _good(await _until(_both, 60.0), "both are back in the level"):
		return
	retries += 1
	dead = false
	_take_over()
	for i in 90:
		await get_tree().physics_frame
	_good(_player.controlled and not get_tree().paused, "they have their hands, and the world goes on")
	await _meet("back again")

func _save(what: String) -> void:
	await _wait(0.5)
	if host:
		_good(Game.save(), "saved %s" % what)
	await _meet("saved " + what)

func _deck_is_up(when: String) -> void:
	var y := _shaft().cradle.body.global_position.y + 0.15
	_good(_shaft().cradle.is_open() and absf(y - PairShaft.HI.y) < 0.05, "%s the cradle is up, its deck at %.2f" % [when, y])

func _latches() -> void:
	_hands(false)
	if host:
		# Come here at one jump, they have not walked through the doors before
		for flag: StringName in [&"l1_inside", &"l1_armed", &"l1_hub", &"l1_sump"]:
			Game.set_flag(flag)
	_put(Vector3(-0.8 if host else 0.8, 0.05, -65.0))
	await _wait(1.0)
	_good(bool(Game.flag(&"l1_shaft")) and not Game.flag(PairShaft.SOLVED), "somebody is in the shaft, and the cradle is down")
	await _points_to(["MarkLatch1", "MarkLatch2", "MarkLatch3"], "at the lip")
	await _save("at the lip")
	await _back("at the lip")
	_good(bool(Game.flag(&"l1_shaft")), "that is in the save")
	await _points_to(["MarkLatch1", "MarkLatch2", "MarkLatch3"], "loaded again,")
	if host:
		_shaft().latches[1].take(true, false)
	await _points_to(["MarkLatch1", "MarkLatch3"], "with one thrown")
	await _save("with one thrown")
	await _back("with one thrown")
	await _points_to(["MarkLatch1", "MarkLatch3"], "loaded again with one thrown,")
	_good(not _shaft().cradle.wanted, "the cradle is still down")
	if host:
		_shaft().latches[0].take(true, false)
		_shaft().latches[2].take(true, false)
	await _points_to(["MarkGallery"], "with all thrown")
	_good(bool(Game.flag(PairShaft.SOLVED)), "and that is known")
	var jetty: PairJetty = _level.get_node(^"Play/PairJetty")
	if host:
		jetty.release.take(true, false)
	_good(await _ticks_until(func() -> bool: return _shaft().cradle.is_open() and jetty.span.is_open(), 10.0), "the cradle comes up, and the jetty's span is down")
	await _save("with all thrown")
	await _back("with all thrown")
	_deck_is_up("loaded again,")
	jetty = _level.get_node(^"Play/PairJetty")
	_good(jetty.span.is_open() and jetty.span.body.position.distance_to(jetty.span.travel) < 0.05, "and the jetty's span is down: %s of %s" % [jetty.span.body.position, jetty.span.travel])
	await _points_to(["MarkGallery"], "loaded again with all thrown,")
	_good(not _shaft().way_up.down, "no ladder while both are above")
	# As one player saves it on the landing, or two did before the cradle had a flag: nothing thrown, and past all that.
	if host:
		for l in _shaft().latches:
			l.on = false
		_shaft().cradle.take([false, 0.0], true)
		Game.flags.erase(PairShaft.SOLVED)
		Game.checkpoint_id = (_find("CheckGallery") as Checkpoint).save_key()
	await _save("below by one player")
	await _back("below by one player")
	_good(_player.global_position.y < -3.0, "they are on the landing: %s" % _here())
	_deck_is_up("from an old save below,")
	_good(await _ticks_until(func() -> bool: return is_instance_valid(_shaft().way_up.ladder), 6.0), "and the ladder comes down")
	await _save("with the ladder down")
	await _back("with the ladder down")
	_good(await _ticks_until(func() -> bool: return is_instance_valid(_shaft().way_up.ladder), 1.0), "loaded again, the ladder is down at once")
	_good(_shaft().latches.all(func(l: Latch) -> bool: return l.on), "nobody has to go back up for a latch")
	await _points_to(["MarkGallery"], "from an old save below,")
	# As the host saves it after going on alone: the flag is there, the cradle is not.
	if host:
		for l in _shaft().latches:
			l.on = false
		_shaft().cradle.take([false, 0.0], true)
	await _save("saved alone after it")
	await _back("saved alone after it")
	_deck_is_up("from a save made alone after it,")
	await _compare("the shaft")

# ---- the lift ----------------------------------------------------------

func _one_pickup() -> void:
	_hands(false)
	var mid := Vector3(-1.5, -24, -99.5)
	_put(mid + Vector3(-0.6 if host else 0.6, 0.05, 0))
	Game.loadout.reserve[&"rivets"] = 0
	await _wait(1.0)
	await _meet("a pickup each side")
	var amber := Game.loadout.amber
	await _swap("amber before", amber)
	if host:
		Pickup.drop(_level, mid + Vector3.UP * 0.3, &"amber", 5)
	await _wait(1.5)
	_good(Game.loadout.amber == amber + 5, "five pieces of amber between two are five: %d and then %d" % [amber, Game.loadout.amber])
	await _meet("amber taken")
	if host:
		Pickup.drop(_level, mid + Vector3.UP * 0.3, &"rivets", 8)
	await _wait(1.5)
	var mine: int = Game.loadout.reserve.get(&"rivets", 0)
	var theirs: int = await _swap("rivets", mine)
	_good(mine + theirs == 8, "eight rivets between two are eight: %d here, %d there" % [mine, theirs])
	var got := Game.loadout.amber
	if host:
		# Both reach for it with the button in one tick
		var p := Pickup.new()
		p.kind = "amber"
		p.amount = 3
		p.dropped = true
		_level.add_child(p)
		p.global_position = mid + Vector3(8, 0, 0)
		p.take(_player)
		p.take(_pal())
	await _wait(1.0)
	_good(Game.loadout.amber == got + 3, "and asked for twice it pays once: %d and then %d" % [got, Game.loadout.amber])
	await _meet("rivets taken")

## Each of them tries it with the other upstairs, and with the other down beside it.
func _lift() -> void:
	var lever: Switch = _find("LiftSwitch")
	var flag := &"l1_lift"
	for tries: bool in [true, false]:
		var mine := tries == host
		_hands(false)
		_put(Vector3(1.9, -23.95, -101.4) if mine else Vector3(-26, -13.9, -80))
		await _wait(1.0)
		await _meet("one upstairs %s" % tries)
		if mine:
			await _pull(lever, "with %s upstairs" % Coop.partner_name())
		await _meet("tried upstairs %s" % tries)
		if not mine:
			_put(Vector3(0.6, -23.95, -100.6))
			await _wait(1.0)
			_player.invulnerable = false
			_player._die(Hit.make(100000.0, &"test", null, _player.global_position, Vector3.UP))
			# Nobody helps for as long as this takes
			helping = true
			await _wait(0.5)
			_good((_player as CoopPlayer).down, "down beside the lift")
		else:
			helping = true
		await _meet("one down %s" % tries)
		if mine:
			await _pull(lever, "with %s down beside it" % Coop.partner_name())
		await _meet("tried down %s" % tries)
		helping = false
		if not _good(await _ticks_until(func() -> bool: return not (_player as CoopPlayer).down and is_instance_valid(_pal()) and not _pal().down, 40.0), "helped up"):
			stuck += 1
		_player.invulnerable = calm
		await _meet("both up %s" % tries)
		_good(not Game.flag(flag) and not _level.finished, "the lift has not gone")
	await _wait(1.0)
	_good(lever.prompt(_player) == "Hold {interact} Take the lift down", "with both there it says '%s'" % lever.prompt(_player))
	await _meet("now the lift")

## Look at the lever and hold the button for much longer than it asks.
func _pull(lever: Switch, how: String) -> void:
	var said := {}
	var time := 0.0
	var seen := 0.0
	while time < 6.0 and seen < 2.5:
		_look(lever.use_point())
		var on: bool = _player.interact.target == lever
		_bot._key("use", on)
		seen += 1.0 / 60.0 if on else 0.0
		if on:
			said[_player.interact._text] = true
		await _tick()
		time += 1.0 / 60.0
	_bot._key("use", false)
	_good(seen >= 2.5 and not Game.flag(&"l1_lift"), "%s, held for %.1f s, the lever does nothing" % [how, seen])
	_good(said.keys().any(func(t: String) -> bool: return t.contains("Wait for " + Coop.partner_name())), "and says %s" % [said.keys()])
