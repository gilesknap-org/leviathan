extends "res://levels/l4_fever/test/pair_fever.gd"
# Two games go through what the Engine asks of two (deep/docs/COOP_STORY.md, section 16).
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l5_engine/test/pair_engine.gd delay=40 loss=2 most=400 rooms=sight+feeds   or ring, bore, strokes, words, out; the last four in this order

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
		Game.start_level(&"l5_engine")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l5_engine", 150.0), "both are in there"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	await _until(func() -> bool: return not Story.in_cutscene, 30.0)
	await _secs(1.0)
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("_" + part_)
		await _meet("done " + part_)
	await _meet("end")

func _flags(ids: Array) -> void:
	if host:
		for id: StringName in ids:
			Game.set_flag(id)
	await _ticks_until(func() -> bool: return ids.all(func(id: StringName) -> bool: return bool(Game.flag(id))), 8.0)

func _quiet_fights() -> void:
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			if zone.name != &"BroodFight":
				zone.load_state(true)

# ---- the first sight ---------------------------------------------------

func _sight() -> void:
	var seen: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: seen.append(id))
	if host:
		_put(_land(Vector3(0, 25, 44)))
	else:
		_put(_player.global_position)
	await _secs(3.0)
	var gap := _player.global_position.distance_to(_pal().global_position)
	_good(gap < 12.0 or seen.is_empty(), "it waits for both: %.1f m, %s" % [gap, seen])
	await _meet("one looks out")
	if not host:
		_put(_land(Vector3(1.5, 25, 46)))
	_good(await _until(func() -> bool: return seen == [&"cs_heart"], 14.0), "both see it: %s" % [seen])
	_good(await _until(func() -> bool: return bool(Game.flag(&"l5_seen")) and not Story.in_cutscene, 40.0), "to its end")

# ---- the feeds, and what the levers let loose --------------------------

func _feeds() -> void:
	await _quiet_fights()
	var unnamed := _level.find_children("*", "Interactable", true, false).filter(func(n: Node) -> bool: return "@" in String(_level.get_path_to(n)))
	_good(unnamed.is_empty(), "everything to be touched has a name: %s" % [unnamed.map(func(n: Node) -> String: return String(_level.get_path_to(n)))])
	for n in 2:
		var feed := _find("Feed%d" % (n + 1)) as EngineFeed
		_put(_land(feed.global_position + feed.global_basis.z * (1.3 if host == (n == 0) else 3.4)))
		await _meet("at feed %d" % n)
		await _secs(0.8)
		if host and n == 0:
			feed.use(_player)
		elif not host and n == 1:
			Coop.people.use(feed)
		_good(await _ticks_until(func() -> bool: return bool(Game.flag("l5_feed_%d" % (n + 1))) and not feed.enabled, 8.0), "feed %d is shut here" % (n + 1))
		await _secs(4.5)
		var glow := _find("FeedGlow%d" % (n + 1)) as MeshInstance3D
		_good(glow.material_override == load("res://levels/l5_engine/materials/feed_off.tres"), "and dark here")
	var stamps := _find("Stamps") as EngineStamps
	await _meet("the stamps")
	if host:
		stamps.run()
	_good(await _ticks_until(func() -> bool: return stamps._left > 1.0 and stamps._heads[0].position.y < 2.0, 5.0), "the stamps are seen to fall here")

# ---- the last fight ----------------------------------------------------

func _ring() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3"])
	var fight := _find("BroodFight") as EncounterZone
	var brood: Brood = _level.get("brood")
	if host:
		_put(_land(Vector3(0, 1.6, 24)))
	else:
		_put(_land(Vector3(1.5, 25, 46)))
	await _secs(3.0)
	_good(not fight.running, "she sleeps until both are down there")
	await _meet("one is down")
	if not host:
		_put(_land(Vector3(3, 1.6, 24)))
	_good(await _until(func() -> bool: return fight.running and not Story.in_cutscene, 60.0), "then she wakes for both")
	await _secs(1.0)
	_good(brood.can_process() and brood.is_in_group(&"enemy"), "and can be hurt here")
	await _meet("awake")
	if host:
		brood.take_hit(Hit.make(99999.0, &"blast", _player, brood.global_position, Vector3.UP, 1.0))
	for i in 40:
		if Game.flag(&"l5_brood_dead"):
			break
		await _secs(1.0)
		if host and is_instance_valid(brood) and brood.alive:
			brood.take_hit(Hit.make(99999.0, &"blast", _player, brood.global_position, Vector3.UP, 1.0))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_brood_dead")), 5.0), "until she is dead")

# ---- the bore ----------------------------------------------------------

func _bore() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead"])
	var p: PairPull = _level.get("pair_pull")
	if not _good(p != null, "it is laid out for two"):
		return
	var watch := _find("WoundWatch") as TriggerVolume
	var side := EngineBoreAxis.UP.cross(Vector3.UP).normalized()
	var by := watch.global_position + side * (0.5 if not host else -0.5)
	if host:
		_put(_land(by))
	await _secs(3.0)
	_good(not p.wanted and not Story.in_cutscene, "nothing begins with one of them")
	await _meet("one is there")
	if not host:
		_put(_land(by))
	_good(await _until(func() -> bool: return p.wanted and not Story.in_cutscene, 60.0), "both hear that it has to be done")
	await _secs(0.5)
	_good(p._ends.all(func(h: Handle) -> bool: return h.enabled), "two grips")
	# By their hands, as the truth hears of them
	var grip := func(slot: int, on: bool) -> void: p._hear(&"grip", slot, [PairPull.GRIPS[slot], on, Vector2.ZERO])
	await _meet("hands on")
	if host:
		grip.call(0, true)
		await _ticks_until(func() -> bool: return p.slipped[0], 8.0)
		_good(p.slipped[0] and p.pull.done > 0.1 and p.pull.done < EnginePull.CATCHES[0], "one alone tires: %.2f" % p.pull.done)
		grip.call(0, false)
		await _secs(3.0)
		_good(p.pull.done < 0.02, "and it slides back: %.2f" % p.pull.done)
		# In turns, and both at once where it bites
		var turn := 0
		var time := Coop.clock()
		while p.wanted and Coop.clock() - time < 90.0:
			if p.at_catch():
				if p.tired[0] < 0.4 and p.tired[1] < 0.4:
					grip.call(0, true)
					grip.call(1, true)
				else:
					var fresh := 0 if p.tired[0] < p.tired[1] else 1
					grip.call(fresh, true)
					grip.call(1 - fresh, false)
			else:
				if p.tired[turn] > 0.6:
					turn = 1 - turn
				grip.call(turn, true)
				if p.tired[turn] > 0.08:
					grip.call(1 - turn, false)
			await _secs(0.05)
		_good(not p.wanted, "in turns it comes, in %.0f s" % (Coop.clock() - time))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_pulled")), 100.0), "it is out for both")
	var bore: EngineBore = _level.get("bore")
	_good(await _ticks_until(func() -> bool: return bore._body.position.y > 9.0, 5.0), "and flies here: %.1f m" % bore._body.position.y)
	_good(await _until(func() -> bool: return (_level.get("rhythm") as EngineRhythm).active and not Story.in_cutscene, 60.0), "then the collar waits here")
	_good((_level.get("heart") as EngineHeart).life < 0.6, "and nothing beats")

# ---- nine seconds ------------------------------------------------------

func _strokes() -> void:
	var r: EngineRhythm = _level.get("rhythm")
	var at := r.global_position + r.global_basis.y * 0.6
	_put(_land((_find("WoundWatch") as Node3D).global_position + Vector3(0.6 if host else -0.6, 0, 0)))
	await _meet("at the collar")
	if host:
		r.strike(at, _player)
	_good(await _ticks_until(func() -> bool: return r.count == 1, 3.0), "one stroke is heard by both")
	await _ticks_until(func() -> bool: return r.clock > 8.9, 12.0)
	if host:
		r.strike(at, _player)
		await _secs(0.3)
		_good(r.count == 1, "the same hand does not count twice")
	else:
		await _secs(0.6)
		Coop.people.use(r._touch)
	_good(await _ticks_until(func() -> bool: return r.count == 2, 3.0), "the other one's does")
	await _ticks_until(func() -> bool: return r.clock > 8.8, 12.0)
	if host:
		r.strike(at, _player)
		await _secs(0.35)
		_good(r.count == 2, "one alone is not enough for the last")
	else:
		await _secs(0.6)
		Coop.people.use(r._touch)
	_good(await _ticks_until(func() -> bool: return r.count == 3 and not r.active, 4.0), "both in one breath are")
	var words: EngineWords = _level.get("words")
	_good(await _ticks_until(func() -> bool: return words.at == 0 and words.visible, 16.0), "and the cards are lit here")

# ---- what is said ------------------------------------------------------

func _words() -> void:
	var words: EngineWords = _level.get("words")
	var chime := words.chime
	_put(_land(chime.global_position + chime.global_basis.z * 1.3 + chime.global_basis.x * (0.35 if host else -0.35) + Vector3.UP))
	await _meet("at the irons")
	# As a blow of the spanner: the guest's goes to the host
	var ring := func(note: StringName) -> void:
		var bar := chime._bars[EngineVoice.NOTES.find(note)] as EngineLug
		bar.take_hit(Hit.make(1.0, &"spanner", _player, bar.global_position, Vector3.FORWARD))
	var heard := [0]
	chime.struck.connect(func(_n: StringName) -> void: heard[0] += 1)
	# All by one hand is not heard
	if host:
		for note in Phrases.notes(EngineWords.ORDER[0]):
			ring.call(note)
			await _secs(0.4)
	await _ticks_until(func() -> bool: return heard[0] >= 3, 6.0)
	await _secs(1.0)
	_good(heard[0] == 3 and words.at == 0 and not words.busy, "one voice alone does not say it: %d heard" % heard[0])
	for i in EngineWords.ORDER.size():
		_good(await _ticks_until(func() -> bool: return words.at == i and not words.busy, 25.0), "it is time for %s" % EngineWords.ORDER[i])
		await _meet("word %d" % i)
		var notes := Phrases.notes(EngineWords.ORDER[i])
		for k in notes.size():
			var before: int = heard[0]
			await _meet("note %d %d" % [i, k])
			# The guest begins every other word
			if ((k + i) % 2 == 0) == host:
				ring.call(notes[k])
			await _ticks_until(func() -> bool: return heard[0] > before, 4.0)
			await _secs(0.3)
		_good(await _ticks_until(func() -> bool: return words.busy or words.at != i, 4.0), "said by both")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_answered")), 40.0), "she answers")
	var escape: EngineEscape = _level.get("escape")
	_good(await _ticks_until(func() -> bool: return escape.running, 12.0), "and it is time to run, here")

# ---- the way out -------------------------------------------------------

func _out() -> void:
	var escape: EngineEscape = _level.get("escape")
	if not escape.running:
		await _quiet_fights()
		if host:
			Game.set_flag(&"l5_brood_dead")
			Game.set_flag(&"l5_answered")
			_level.call("_say", &"run", 0.0)
		_good(await _ticks_until(func() -> bool: return escape.running, 8.0), "it is time to run, here")
	# One far up, the other still low: the water waits for the lower one
	_put(escape._path[-1] + Vector3.UP * 0.5 if host else escape._path[1] + Vector3.UP * 0.5)
	await _meet("apart")
	await _secs(8.0)
	var low := minf(_player.global_position.y, _pal().global_position.y)
	_good(escape.sea < low + 1.6, "the water waits for the lower one: %.1f under %.1f" % [escape.sea, low])
	var theirs: float = await _swap("sea", escape.sea)
	_good(absf(theirs - escape.sea) < 4.0, "and stands alike: %.1f and %.1f" % [escape.sea, theirs])
	# Up the last draught, each by their own machine
	var lift := _find("LastDraught") as EngineLift
	_put(lift.global_position + Vector3(0.8 if host else -0.8, 2.0, 0))
	await _secs(2.0)
	_good(_player.global_position.y > lift.global_position.y + 8.0, "it carries whoever is here: %.0f m up" % (_player.global_position.y - lift.global_position.y))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_out")), 6.0), "out")
	_good(await _ticks_until(func() -> bool: return not escape.running, 10.0), "and nothing to run from here")
	var rope := _find("RopeUse") as Interactable
	if host:
		_put(_land(rope.global_position + Vector3(1.2, 0, 0)))
	await _secs(1.0)
	if host:
		_good(not rope.everyone_here(), "the rope waits for both")
	await _meet("one is at the rope")
	if not host:
		_put(_land(rope.global_position + Vector3(1.2, 0, 1.0)))
	await _secs(1.0)
	var seen: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: seen.append(id))
	await _meet("both are at the rope")
	if host:
		rope.use(_player)
	_good(await _until(func() -> bool: return seen == [&"cs_ending"], 60.0), "both see the end: %s" % [seen])
	_good(await _until(func() -> bool: return _level.get_children().any(func(n: Node) -> bool: return n is EngineTally), 90.0), "and what it came to")
