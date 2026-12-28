extends "res://levels/l4_fever/test/pair_fever.gd"
# Two games go through what the Engine asks of two (deep/docs/COOP_STORY.md, section 16).
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l5_engine/test/pair_engine.gd delay=40 loss=2 most=400 rooms=sight+feeds   or first, late_stroke, sun, gone, oneway, fight, leave, come, rise, iron, last_word, ring, bore, strokes, words, out; the last four in this order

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
		Game.start_level(&"l5_engine")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l5_engine", 150.0), "both are in there"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	# Not in the moment before it either: the opening ends by putting both where the level begins
	await _until(func() -> bool: return Coop.tale.begun() and not Story.in_cutscene, 60.0)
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
	# What is taken away before it was ever drawn makes the renderer without pictures complain
	await _secs(1.0)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			if zone.name != &"BroodFight":
				zone.load_state(true)

# ---- the valves --------------------------------------------------------

## They open on the beat for both, stay open for whoever stands in one, and shut again.
func _leaves() -> void:
	await _quiet_fights()
	for id: String in ["SideLeaf", "Valve"]:
		var leaf := _find(id) as EngineLeaf
		if not _good(leaf != null, "%s is there" % id):
			continue
		var by := leaf.global_position + leaf.global_basis.z * (3.4 if host else 4.2)
		_player.global_position = by
		await _meet("at " + id)
		_good(await _ticks_until(func() -> bool:
			_player.velocity = Vector3.ZERO
			_player.global_position = by
			return leaf.open > 0.9 and leaf._shape.disabled, 20.0), "%s opens on the beat" % id)
		_good(await _ticks_until(func() -> bool:
			_player.velocity = Vector3.ZERO
			_player.global_position = by
			return leaf.open < 0.1 and not leaf._shape.disabled, 9.0), "and shuts behind it")
		await _ticks_until(func() -> bool:
			_player.velocity = Vector3.ZERO
			_player.global_position = by
			return leaf.open > 0.9, 20.0)
		# The guest stands in it, and it waits on both machines
		var place := leaf.global_position if not host else by
		await _ticks_until(func() -> bool:
			_player.velocity = Vector3.ZERO
			_player.global_position = place
			return false, 5.0)
		_good(leaf.open > 0.9, "it does not shut on the guest: %.2f" % leaf.open)
		await _meet("done with " + id)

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

## The guest is there first: they are the one who is told to wait, and it is saved as seen, wherever the host stood by then.
func _first() -> void:
	await _quiet_fights()
	var told: Array[String] = []
	Game.toast.connect(func(text: String, _icon: StringName) -> void: told.append(text))
	var seen: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: seen.append(id))
	_put(_land(Vector3(0, 25, 80)) if host else _land(Vector3(0, 25, 50)))
	await _secs(4.0)
	var asked := func() -> bool: return told.any(func(t: String) -> bool: return t.begins_with("Wait for"))
	if host:
		await _until(func() -> bool: return _pal().global_position.z < 52.0, 20.0)
	await _meet("the host sees who is there")
	if not host:
		await _until(asked, 6.0)                 # by way of the host
	await _meet("whoever is there has been told")
	_good(asked.call() != host, "only whoever is there is told to wait: %s, the other one at %s, seen %s" % [told, _pal().global_position, seen])
	await _meet("one is there")
	if host:
		for z in range(79, 54, -1):
			if Story.in_cutscene or Game.flag(&"l5_seen"):
				break
			_put(_land(Vector3(0, 25, z)))
			await _secs(0.3)
	_good(await _until(func() -> bool: return bool(Game.flag(&"l5_seen")) and not Story.in_cutscene, 60.0), "both see it")
	await _secs(2.0)
	if host:
		_good(bool(SaveFile.read().flags.get("l5_seen", false)), "and it is saved as seen")
	await _begin_again()
	await _secs(8.0)
	_good(seen.count(&"cs_heart") == 1, "it comes once: %s" % [seen])

## From the last save, both of them.
func _begin_again() -> void:
	var old := _level.get_instance_id()
	await _meet("begin again")
	if host:
		Game.retry()
	await _until(func() -> bool: return not is_instance_id_valid(old), 30.0)
	_good(await _until(func() -> bool: return _both() and Coop.tale.begun(), 90.0), "both are there again")
	_take_over()
	_hands(false)

# ---- the feeds, and what the levers let loose --------------------------

func _feeds() -> void:
	await _quiet_fights()
	var unnamed := _level.find_children("*", "Interactable", true, false).filter(func(n: Node) -> bool: return CoopWorld.node_at(CoopWorld.path_of(n)) != n)
	_good(unnamed.is_empty(), "everything to be touched can be named to the other: %s" % [unnamed.map(func(n: Node) -> String: return String(_level.get_path_to(n)))])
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

## The guest stands down there alone and then leaves the game: she does not wake for a host who is upstairs.
func _leave() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3"])
	_put(_land(Vector3(0, 25, 44)) if host else _land(Vector3(3, 1.6, 24)))
	await _secs(2.5)
	var place := Game.checkpoint_id
	await _go_and_come(func() -> void:
		await _secs(4.0)
		_good(not (_find("BroodFight") as EncounterZone).running and not Story.in_cutscene and Game.checkpoint_id == place, "nothing happens to somebody who is not there"))
	await _meet("leave")

## The guest comes back in the middle of the strokes, and again in the middle of the words.
func _come() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead", &"l5_pulled"])
	var r: EngineRhythm = _level.get("rhythm")
	if host:
		_put(_land((_find("WoundWatch") as Node3D).global_position))
		for stage: StringName in [&"pulled", &"still", &"rhythm"]:
			_level.call("_say", stage)
		await _secs(0.5)
		r.strike(r.global_position + r.global_basis.y * 0.6, _player)
	_good(await _ticks_until(func() -> bool: return r.count == 1, 20.0), "one stroke")
	await _asks("If you did not strike first, strike when all nine lamps are lit", "for two at the collar")
	# What the host is asked at the moment the other is gone: when the goodbye is lost, they are back in the same frame
	var alone: Array[String] = []
	Coop.partner_left.connect(func() -> void: alone.append(Game.objective))
	await _go_and_come(func() -> void:
		_good(alone.size() == 1 and alone[0] == "Strike again when all nine lamps are lit", "alone at the collar it says: %s" % [alone]))
	await _asks("If you did not strike first, strike when all nine lamps are lit", "for two again at the collar")
	r = _level.get("rhythm")
	var bore: EngineBore = _level.get("bore")
	_good(await _ticks_until(func() -> bool: return r.active and (not bore._body.is_visible_in_tree() or bore._body.position.y > 5.0), 6.0), "the bore is out and the collar waits, here too")
	var count: int = await _swap("strokes", r.count)
	_good(count == r.count, "as many strokes: %d and %d" % [r.count, count])
	var words: EngineWords = _level.get("words")
	var hit := func(note: StringName, who: int) -> void:
		words.chime.strike(EngineVoice.NOTES.find(note), false, _player if who == 0 else _pal())
	if host:
		r.active = false
		_level.call("_chimes")
		await _secs(1.0)
		var hello := Phrases.notes(EngineWords.ORDER[0])
		for k in hello.size():
			hit.call(hello[k], k % 2)
			await _secs(0.4)
		_good(await _ticks_until(func() -> bool: return words.busy, 3.0), "HELLO is said")
	await _go_and_come(func() -> void:
		_good(alone.size() == 2 and alone[1] == "Play the words on the chimes", "alone at the chimes it says: %s" % [alone])
		await _ticks_until(func() -> bool: return words.at == 1 and not words.busy, 20.0)
		words.chime.strike(EngineVoice.NOTES.find(Phrases.notes(EngineWords.ORDER[1])[0]), false, _player))
	await _asks("Play the words on the chimes, taking turns after each note", "for two again at the chimes")
	words = _level.get("words")
	# The host rings the next one when it can, which may be after the other is back
	await _ticks_until(func() -> bool: return words.at == 1 and words.now()[1].size() == 1, 20.0)
	await _secs(1.0)
	var theirs: Array = await _swap("words", words.now())
	_good(theirs == words.now() and words.at == 1 and words.now()[1].size() == 1, "both are at the same word, after the same note, by the same hand: %s and %s" % [words.now(), theirs])
	_good(words.is_visible_in_tree() and words.chime.enabled, "with the cards and the irons here")

func _asks(goal: String, when: String) -> void:
	_good(await _until(func() -> bool: return Game.objective == goal, 4.0), "%s it says: %s" % [when, Game.objective])

## The guest turns from one iron to the next and presses at once: it is that one that rings, every time.
func _iron() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead", &"l5_pulled"])
	if host:
		_level.call("_say", &"words")
	var chime: EngineChime = (_level.get("words") as EngineWords).chime
	_good(await _ticks_until(func() -> bool: return chime.enabled, 6.0), "the irons can be rung")
	_put(_land(chime.global_position + chime.global_basis.z * 1.1 + chime.global_basis.x * (2.6 if host else 0.0) + Vector3.UP))
	var rung: Array[StringName] = []
	chime.struck.connect(func(note: StringName) -> void: rung.append(note))
	await _meet("before the irons")
	await _secs(1.0)
	var row := range(chime._bars.size())
	row.sort_custom(func(a: int, b: int) -> bool: return chime._bars[a].position.x < chime._bars[b].position.x)
	var wanted: Array[StringName] = []
	for i in range(1, row.size()):
		wanted.append(EngineVoice.NOTES[row[i]])
		if not host:
			for k in 40:
				_look(chime._bars[row[i - 1]].global_position)
				await _tick()
			# All at once, as with a flick of the mouse
			var to: Vector3 = chime._bars[row[i]].global_position - _player.view.aim_origin()
			_player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
			Coop.people.use((chime._bars[row[i]] as EngineLug).touch)
		await _ticks_until(func() -> bool: return rung.size() >= i, 2.0)
		await _meet("iron %d" % i)
	_good(rung == wanted, "each iron pressed is the one that rings: %s of %s" % [rung, wanted])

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
		var again := false
		var time := Coop.clock()
		var told := 0.0
		while p.wanted and Coop.clock() - time < 90.0:
			if Coop.clock() - told > 4.0:
				told = Coop.clock()
				_say("   out %.2f, tired %.2f %.2f, slipped %s, held %s, bites %.1f" % [p.pull.done, p.tired[0], p.tired[1], p.slipped, p._held, p._bite])
			if not again and p.pull.done > 0.66:
				# By hand, from where one stood to begin with: the grip has gone up with the clamp
				again = true
				grip.call(0, false)
				grip.call(1, false)
				var bar := (_level.get("bore") as EngineBore)._bar
				_good(p._ends[0].position.length() > 1.4 and absf(p._ends[0].position.dot(EngineBoreAxis.UP) - bar.position.y) < 0.15, "the grips have gone with it: %.2f and %.2f m" % [p._ends[0].position.dot(EngineBoreAxis.UP), bar.position.y])
				_good(await _grip(p._ends[0], func() -> bool: return p._held.get("Grip0", {}).has(0), 4.0), "and can be taken there")
				_bot._key("use", false)
				await _ticks_until(func() -> bool: return not p._held.get("Grip0", {}).has(0), 2.0)
			if p.at_catch():
				# Once both have hold of it they hang on until it gives
				if p.tired[0] < 0.4 and p.tired[1] < 0.4 or p.tired[0] < 0.95 and p.tired[1] < 0.95 and p._bite > 0.0:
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
	_good(await _ticks_until(func() -> bool: return (_level.get("heart") as EngineHeart).life < 0.1, 5.0), "and nothing beats")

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

## A second stroke that comes too late changes nothing about whose turn it is, and their next one counts.
func _late_stroke() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead", &"l5_pulled"])
	var r: EngineRhythm = _level.get("rhythm")
	var at := r.global_position + r.global_basis.y * 0.6
	if host:
		_level.call("_say", &"rhythm")
		await _secs(0.5)
		r.strike(at, _player)
		await _ticks_until(func() -> bool: return r.clock > 11.6, 14.0)
		r.strike(at, _pal())
		_good(r.count == 1 and r.clock < 1.0, "too late: the nine are counted again from there")
		await _ticks_until(func() -> bool: return r.clock > 9.0, 14.0)
		r.strike(at, _player)
		_good(r.count == 1, "it is still not the first one's turn")
		await _secs(0.2)
		r.strike(at, _pal())
	_good(await _ticks_until(func() -> bool: return r.count == 2, 40.0), "but the other one's")

# ---- what is said ------------------------------------------------------

## Before GO it is saved, and both may still look about. Coming back to it, only GO is left to say.
func _last_word() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead", &"l5_pulled"])
	var words: EngineWords = _level.get("words")
	if host:
		_level.call("_say", &"words")
		await _secs(0.5)
		Coop.tell(words, &"turn", 3)
	# As in pair_fever._rings: a packet lost right after a load is long in coming, and all else waits behind it
	_good(await _ticks_until(func() -> bool: return words.at == 3 and bool(Game.flag(&"l5_last_word")), 12.0), "only GO is left")
	_good(await _ticks_until(func() -> bool: return Game.objective == _level.get("LAST_WORD"), 6.0), "and it says that this is the last of it: %s" % Game.objective)
	if host:
		_good(await _ticks_until(func() -> bool: return "DrillDeck" in Game.checkpoint_id, 8.0), "it is saved")
	var leaf := _find("SideLeaf") as EngineLeaf
	_good(await _ticks_until(func() -> bool: return leaf.open > 0.9, 4.0), "the side vein rests open")
	await _meet("saved")
	if host:
		Game.retry()
	var old := words.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(old), 30.0)
	_good(await _until(func() -> bool: return _both() and is_instance_valid(Game.level) and not Game.is_busy(), 90.0), "and come back to it")
	_take_over()
	_hands(false)
	await _secs(2.0)
	words = _level.get("words")
	_good(words.at == 3 and words.is_visible_in_tree() and words.chime.enabled, "GO is still to be said: %d" % words.at)
	_good((_level.get("bore") as EngineBore)._body.position.y > 9.0 and not WorldFx.current.beating, "the bore is out and nothing beats")
	_good(await _ticks_until(func() -> bool: return (_find("SideLeaf") as EngineLeaf).open > 0.9, 4.0), "the side vein is open still")
	_good(not Game.flag(&"l5_answered"), "and nothing has begun by itself")

func _words() -> void:
	var words: EngineWords = _level.get("words")
	var chime := words.chime
	_put(_land(chime.global_position + chime.global_basis.z * 1.3 + chime.global_basis.x * (0.35 if host else -0.35) + Vector3.UP))
	await _meet("at the irons")
	# As a blow of the spanner: the guest's goes to the host
	var ring := func(note: StringName) -> void:
		var bar := chime._bars[EngineVoice.NOTES.find(note)] as EngineLug
		bar.take_hit(Hit.make(1.0, &"melee", _player, bar.global_position, Vector3.FORWARD))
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
			_good(await _ticks_until(func() -> bool: return heard[0] > before, 4.0), "note %d of it is heard: %s by %d" % [k, words.now(), chime.by])
			await _secs(0.3)
		_good(await _ticks_until(func() -> bool: return words.busy or words.at != i, 4.0), "said by both")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_answered")), 40.0), "she answers")
	var escape: EngineEscape = _level.get("escape")
	_good(await _until(func() -> bool: return escape.running, 30.0), "and it is time to run, here")

# ---- the way out -------------------------------------------------------

## The first one up waits, may go back for the other, and nobody is lifted out of their climb.
func _rise() -> void:
	await _quiet_fights()
	if host:
		Game.set_flag(&"l5_brood_dead")
		Game.set_flag(&"l5_answered")
		_level.call("_say", &"run", 0.0)
	var escape: EngineEscape = _level.get("escape")
	_good(await _until(func() -> bool: return escape.running, 8.0), "it is time to run")
	var ledge := _land(Vector3(-66, 87, -132))
	_put(ledge)
	await _meet("on the ledge")
	var lift := _find("LastDraught") as EngineLift
	if host:
		_put(lift.global_position + Vector3(0.8, 2.0, 0))
	await _secs(3.0)
	if host:
		_good(_player.global_position.y > lift.global_position.y + 8.0, "one is carried up: %.0f m" % _player.global_position.y)
	else:
		_good(_player.global_position.distance_to(ledge) < 4.0, "the other one is still where they were: %s" % _here())
	_good(not Game.flag(&"l5_out") and escape.running, "and it is not over")
	await _meet("one is up")
	if host:
		_put(lift.global_position + Vector3(14.0, -6.0, 0))  # down the shaft again, and over to the ledge
		await _secs(0.3)
		_put(ledge + Vector3(1.0, 0, 0))
		await _secs(1.5)
		_good(_player.global_position.distance_to(ledge) < 5.0, "whoever goes back for the other is not put beside the rope: %s" % _here())
	await _meet("together again")
	_put(lift.global_position + Vector3(0.8 if host else -0.8, 2.0, 0))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_out")), 10.0), "both up: out")

## Whoever is up first saves nothing up there while the other is still below.
func _sun() -> void:
	await _on_the_ledge()
	var lift := _find("LastDraught") as EngineLift
	var shore := (_find("SunOut") as Node3D).global_position + Vector3(0, -1.5, 0)
	if host:
		_put(lift.global_position + Vector3(0.8, 2.0, 0))
		await _secs(4.0)
		_put(shore)
		await _secs(3.0)
		var saved := SaveFile.read()
		_good(not Game.flag(&"l5_out") and not "SunOut" in String(saved.checkpoint), "nothing is saved up there before it is over: %s" % saved.checkpoint)
	await _meet("one is up")
	if not host:
		_put(lift.global_position + Vector3(-0.8, 2.0, 0))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_out")), 10.0), "both up: out")
	if host:
		_good(await _ticks_until(func() -> bool: return "SunOut" in String(SaveFile.read().checkpoint), 20.0), "now it is saved")
	await _begin_again()
	_good(bool(Game.flag(&"l5_out")) and not (_level.get("escape") as EngineEscape).running, "and begun again from there, nothing is left to run from")

## The guest is up first and leaves the game: the host, far below, still has the way before them, and gets out alone.
func _gone() -> void:
	await _on_the_ledge()
	var ledge := _player.global_position
	var lift := _find("LastDraught") as EngineLift
	if not host:
		_put(lift.global_position + Vector3(0.8, 2.0, 0))
	await _secs(4.0)
	await _go_and_come(func() -> void:
		await _secs(3.0)
		_good(_player.global_position.distance_to(ledge) < 5.0 and not Game.flag(&"l5_out") and (_level.get("escape") as EngineEscape).running, "whoever is left is still on the way up")
		_put(lift.global_position + Vector3(0.8, 2.0, 0))
		_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_out")), 10.0), "and is out alone"))

## The host has gone on alone and begun again, and then the other comes back: both have the same grips, and pull the same bore.
func _oneway() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead"])
	if host:
		(_level.get_node("Play/DrillDeck") as Checkpoint).activate()
	await _go_and_come(func() -> void:
		var old := _level.get_instance_id()
		Coop.tale.go_alone()
		Game.retry()
		await _until(func() -> bool: return not is_instance_id_valid(old), 30.0)
		_good(await _until(func() -> bool: return is_instance_valid(Game.level) and not Game.is_busy(), 60.0), "begun again alone")
		await _secs(2.0))
	_put(_land((_find("WoundWatch") as Node3D).global_position + Vector3(0.6 if host else -0.6, 0, 0)))
	var pull: EnginePull = _level.get("pull")
	var grips: PairPull = _level.get("pair_pull")
	if not _good(grips != null, "the grips for two are there"):
		return
	_good(await _until(func() -> bool: return grips.in_two() and not Story.in_cutscene, 60.0), "and it is time for them")
	_good(not pull.enabled, "not for the one grip of whoever is alone")
	await _meet("the guest pulls")
	if not host:
		await _grip(grips._ends[1], func() -> bool: return pull.done > 0.06, 3.0)
		_bot._key("use", false)
		_good(pull.done > 0.0, "the guest's hands move it: %.2f" % pull.done)
	await _secs(0.3)
	await _meet("pulled")
	var theirs: float = await _swap("bore", pull.done)
	_good(absf(theirs - pull.done) < 0.15, "both see it in the same place: %.2f and %.2f" % [pull.done, theirs])

## The guest is let in again in the middle of the last fight, and sees her as she is.
func _fight() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3"])
	_put(_land(Vector3(0 if host else 3, 1.6, 24)))
	var fight := _find("BroodFight") as EncounterZone
	_good(await _until(func() -> bool: return fight.running and not Story.in_cutscene, 60.0), "she wakes")
	await _secs(5.0)
	await _go_and_come(func() -> void: await _secs(1.0))
	await _secs(6.0)
	_good(not (_find("Shell") as MeshInstance3D).is_visible_in_tree(), "her case is gone, here too")
	var brood: Brood = _level.get("brood")
	_good(brood.can_process() and brood.is_in_group(&"enemy") and brood.model.hitboxes[0].collision_layer != 0, "and she can be hurt here")

func _on_the_ledge() -> void:
	await _quiet_fights()
	await _flags([&"l5_seen", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead", &"l5_pulled", &"l5_answered"])
	if host:
		(_level.get_node("Play/DrillDeck") as Checkpoint).activate()
		_level.call("_nobody_left")
		_level.call("_say", &"run", 0.0)
	_good(await _until(func() -> bool: return (_level.get("escape") as EngineEscape).running, 8.0), "it is time to run")
	_put(_land(Vector3(-66, 87, -132)))
	await _meet("on the ledge")

func _out() -> void:
	var escape: EngineEscape = _level.get("escape")
	if not escape.running:
		await _quiet_fights()
		if host:
			Game.set_flag(&"l5_brood_dead")
			Game.set_flag(&"l5_answered")
			_level.call("_say", &"run", 0.0)
		_good(await _until(func() -> bool: return escape.running, 8.0), "it is time to run, here")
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
		# What only this machine has counted
		Game.stats.kills = 137
		Game.seconds += 900.0
		rope.use(_player)
	_good(await _until(func() -> bool: return seen == [&"cs_ending"], 60.0), "both see the end: %s" % [seen])
	_good(await _until(func() -> bool: return _level.get_children().any(func(n: Node) -> bool: return n is EngineTally), 90.0), "and what it came to")
	var mine: Array = _tally()
	var theirs_: Array = await _swap("tally", mine)
	_good("137" in mine and mine == theirs_, "the same numbers for both: %s and %s" % [mine, theirs_])

func _tally() -> Array:
	return _level.find_children("*", "EngineTally", true, false)[0].find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
