extends "res://levels/l4_fever/test/pair_fever.gd"
# Two games go through what the Garden asks of two (deep/docs/COOP_STORY.md, section 15).
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/garden/test/pair_garden.gd delay=40 loss=2 most=300 rooms=arrive   or leave, late, ferry, aboard, small, light, water, duet, strider, ending, joined by +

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
		Game.start_level(&"garden")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"garden", 120.0), "both are in the Garden"):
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

# ---- the first sight ---------------------------------------------------

## The guest looks out alone and then leaves the game: the scene does not come to a host who stands somewhere else.
func _leave() -> void:
	var scenes: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: scenes.append(id))
	if not host:
		_put(_land((_find("Arrive") as Node3D).global_position))
	await _secs(2.0)
	await _go_and_come(func() -> void:
		await _secs(4.0)
		_good(scenes.is_empty() and not Game.flag(&"garden_seen"), "nothing plays to somebody who is not there: %s" % [scenes]))
	await _meet("leave")

## A cut is healed while the guest is on the way in.
func _late() -> void:
	var cuts: Array = _level.get("CUTS")
	await _go_and_come(func() -> void:
		await _until(func() -> bool: return Coop.tale._wants_in >= 0 or Coop.tale.settled(), 60.0)
		_good(not Coop.tale.settled(), "in time")
		Game.set_flag(cuts[0].flag))
	_good(await _ticks_until(func() -> bool: return (_level.get("mended") as Array)[0] > 0.9, 30.0), "it is healed here: %.2f" % (_level.get("mended") as Array)[0])

## One has crossed and waits over there, the other was left behind. It comes back for them, and nobody sees it jump.
func _ferry() -> void:
	var s := _level.get("strider") as GardenStrider
	if host:
		s.at_far = true
		s.along = s.length()
		s._place(0.0)
	var far := s._line.sample_baked(s.length())
	var near := s._line.sample_baked(0.0)
	_put(_land((_find("FarShelf" if host else "NearShelf") as Node3D).global_position))
	await _meet("on either side")
	_good(Vector2(_player.global_position.x - (far if host else near).x, _player.global_position.z - (far if host else near).z).length() < s.hears, "within its hearing")
	_good(await _ticks_until(func() -> bool: return s.global_position.distance_to(Vector3(far.x, s.global_position.y, far.z)) < 6.0, 3.0), "it stands at the far shelf for both")
	var most := [0.0]
	var last := [s.global_position]
	await _ticks_until(func() -> bool:
		most[0] = maxf(most[0], s.global_position.distance_to(last[0]))
		last[0] = s.global_position
		return false, 14.0)
	_good(s.global_position.distance_to(Vector3(far.x, s.global_position.y, far.z)) > 3.0, "it sets off for the one who was left behind: %.1f m on its way" % s.global_position.distance_to(Vector3(far.x, s.global_position.y, far.z)))
	_good(most[0] < 3.0, "and nobody sees it jump: %.1f m" % most[0])

## The one who has crossed stays on its back. It still goes back for the other, and sets off again once they are on it too.
func _aboard() -> void:
	var s := _level.get("strider") as GardenStrider
	if host:
		s.at_far = true
		s.along = s.length()
		s._place(0.0)
		await _secs(0.5)
		_put(s.to_global(Vector3(0, 0.3, 0.6)))
		await _ticks_until(func() -> bool: return s.carries(_player), 3.0)
		s._ferried = true
		s._rode.assign([_player])
		s._wait = -INF
	else:
		_put(_land((_find("NearShelf") as Node3D).global_position))
	await _meet("one aboard over there")
	_good(await _ticks_until(func() -> bool: return s.along < s.length() - 2.0, 25.0), "it goes back with whoever stays aboard: %.1f m of %.1f" % [s.along, s.length()])
	if host:
		_good(s.riding(), "who is on it still")
		await _secs(1.0)
		s.along = 3.0
		s._pace = 0.3
	_good(await _ticks_until(func() -> bool: return s.along < 0.2 and not s.moving, 25.0), "to the one who was left behind")
	await _secs(4.0)
	_good(s.along < 0.5, "and waits there")
	await _meet("fetched")
	if not host:
		_put(s.to_global(Vector3(0.8, 0.3, 0.6)))
	_good(await _ticks_until(func() -> bool: return s.along > 2.0, 20.0), "and off again as soon as they are on it")

func _arrive() -> void:
	var at := (_find("Arrive") as Node3D).global_position
	var scenes: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: scenes.append(id))
	if not host:
		_put(_land(at))                          # whoever is first: here it is the guest
	await _secs(3.0)
	var gap := (_player if host else _pal()).global_position.distance_to(at)
	_good(gap > 9.0 or not scenes.is_empty(), "the host is still behind: %.1f m" % gap)
	_good(gap < 9.0 or scenes.is_empty(), "it waits for both")
	await _meet("one is there")
	if host:
		_put(_land(at + Vector3(1.2, 0, 0.6)))
	_good(await _until(func() -> bool: return scenes == [&"cs_garden"], 12.0), "then both see it: %s" % [scenes])
	_good(await _until(func() -> bool: return not Story.in_cutscene and bool(Game.flag(&"garden_seen")), 40.0), "to its end")

# ---- small lives -------------------------------------------------------

func _small() -> void:
	var unnamed := _level.find_children("*", "Interactable", true, false).filter(func(n: Node) -> bool: return "@" in String(_level.get_path_to(n)))
	_good(unnamed.is_empty(), "everything to be touched has a name: %s" % [unnamed.map(func(n: Node) -> String: return String(_level.get_path_to(n)))])
	var shy := _level.find_children("Shy*", "GardenShy", true, false)
	var theirs: Array = await _swap("shy", shy.map(func(n: Node) -> String: return String(n.name)))
	_good(shy.size() > 30 and theirs == shy.map(func(n: Node) -> String: return String(n.name)), "the same shy ones here and there: %d and %d" % [shy.size(), theirs.size()])
	var one := shy.filter(func(n: GardenShy) -> bool: return n.name.begins_with("Shy1_"))[0] as GardenShy
	for turn in 2:
		_put(_land(one.global_position + Vector3(0, 0, 2.6 if host else -2.6)))
		await _meet("by a flower %d" % turn)
		await _ticks_until(func() -> bool: return one._shut < 0.05, 8.0)
		await _meet("it stands open %d" % turn)
		if host == (turn == 0):
			one.use(_player) if host else Coop.people.use(one)
		_good(await _ticks_until(func() -> bool: return one._shut > 0.6, 6.0), "touched by %s it shuts here" % ["Marlow", "Moss"][turn])
	var chime := _level.find_children("*", "GardenChime", true, false)[0] as GardenChime
	var sung := [0]
	chime.sung.connect(func(_n: int) -> void: sung[0] += 1)
	_put(_land(chime.global_position + Vector3(0, 0, 1.4 if host else -1.4)))
	await _meet("by a chime")
	await _secs(0.5)
	if not host:
		Coop.people.use(chime)
	await _secs(2.0)
	_good(sung[0] == 1 and chime._glow >= 0.0, "a chime sings once here: %d" % sung[0])

# ---- light -------------------------------------------------------------

func _light() -> void:
	var m := _level.get("mending") as GardenMending
	_put(_land(GardenMending.FIRST + Vector3(-1.4, 0, 0) if host else GardenMending.SECOND + Vector3(-1.4, 0, 0)))
	await _meet("by the flowers")
	if not _good(m._ready_, "they stand"):
		return
	if host:
		m.first.use(_player)
	await _secs(2.5)
	_good(m.first.value == 1 and m.second.lit > 0.5, "the first turned for both")
	await _meet("one is right")
	for i in 2:
		if not host:
			Coop.people.use(m.second)
		await _secs(1.6)
		_good(m.second.value == i + 1, "the guest turns the other: %d" % m.second.value)
		await _meet("turned %d" % i)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"garden_light")), 8.0), "and the cut has light")
	await _secs(0.5)
	_good(not m.first.enabled and not m.second.enabled, "the flowers rest")
	_good(await _ticks_until(func() -> bool: return float(_level.get("mended")[0]) > 0.5, 9.0), "it closes here")

# ---- water -------------------------------------------------------------

func _water() -> void:
	var m := _level.get("mending") as GardenMending
	var pad := func(i: int) -> Vector3: return m.pads[i].global_position + Vector3.UP * 0.4
	# Biscuit comes along, and would hold a cushion down as well: that is another way to do it
	var small := _level.get("biscuit") as Node3D
	small.set_physics_process(false)
	small.global_position = pad.call(0) + Vector3(-9, 0.4, 0)
	_put(pad.call(0) if host else pad.call(0) + Vector3(-4, 0.4, 0))
	await _meet("one is on it")
	await _secs(3.0)
	_good(m.pressed[0] > 0.9 and m.pressed[1] < 0.1, "one cushion down: %.2f %.2f" % [m.pressed[0], m.pressed[1]])
	# One alone runs from this to that
	if host:
		_put(pad.call(1))
	await _secs(2.2)
	_good(m.pressed[0] < 0.25 and not Game.flag(&"garden_water"), "it is up again before one can be on the other: %.2f, Biscuit %.1f m from it, the players %s" % [m.pressed[0], (_level.biscuit as Node3D).global_position.distance_to(m.pads[0].global_position) if is_instance_valid(_level.biscuit) else INF, Coop.players().map(func(who: Node3D) -> String: return "%.1f m" % who.global_position.distance_to(m.pads[0].global_position))])
	await _meet("not alone")
	if not host:
		_put(pad.call(0))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"garden_water")), 9.0), "two fill the bulb")
	await _secs(0.4)
	_good(m._pour.emitting, "and it pours here")

# ---- the song ----------------------------------------------------------

func _duet() -> void:
	var p := _level.find_children("*", "DuetPuzzle", true, false)[0] as DuetPuzzle
	if not _good(p.pair and p.in_two(), "it is laid out for two"):
		return
	var side := 0 if host else 1
	_put(p.to_global(DuetPuzzle.STAND + DuetPuzzle.side_way(side) + Vector3.UP * 0.1))
	await _meet("at the flowers")
	var far := INF
	for a: StringName in DuetPuzzle.LEFT:
		for b in Phrases.SCALE:
			if DuetPuzzle.side_of(b) == 1:
				far = minf(far, DuetPuzzle.pair_place(a).distance_to(DuetPuzzle.pair_place(b)))
	_good(far > 7.0, "the bows are too far apart for one: %.1f m" % far)
	for turn in DuetPuzzle.ROUNDS.size():
		_good(DuetPuzzle.side_of(Phrases.notes(DuetPuzzle.PAIRS[turn][0])[1]) != DuetPuzzle.side_of(Phrases.notes(DuetPuzzle.PAIRS[turn][0])[2]), "%s takes both" % DuetPuzzle.PAIRS[turn][0])
	var press := func(note: StringName) -> void: (p._flowers[note] as KeyPiece).press()
	var mine := func(voices: Array[StringName]) -> StringName:
		return voices.filter(func(n: StringName) -> bool: return DuetPuzzle.side_of(n) == side)[0]
	_good(await _ticks_until(func() -> bool: return p._asked, 20.0), "it asks here")
	_good(await _ticks_until(func() -> bool: return p._hums[side].visible and not p._hums[1 - side].visible, 4.0), "only this snail hums for whoever is here")
	await _meet("asked")
	# One voice alone fades, and nothing is lost
	if host:
		press.call(mine.call(p.rest()))
	_good(await _ticks_until(func() -> bool: return p._voices.size() == 1, 3.0), "one voice hangs in the air")
	_good(await _ticks_until(func() -> bool: return p._voices.is_empty(), 6.0) and p.turn == 0, "and fades alone")
	await _meet("faded")
	# A wrong pair is answered with the whole of it
	await _ticks_until(func() -> bool: return p._asked, 20.0)
	await _meet("asked again")
	press.call(&"D" if host else &"D2")
	_good(await _ticks_until(func() -> bool: return p.singing, 5.0), "it answers a wrong pair")
	await _secs(1.0)
	_good(p.turn == 0, "which is not the answer")
	for turn in DuetPuzzle.ROUNDS.size():
		_good(await _ticks_until(func() -> bool: return p._asked and p.turn == turn, 25.0), "it asks for %s" % p.word())
		await _meet("word %d" % turn)
		press.call(mine.call(p.rest()))
		if turn < DuetPuzzle.ROUNDS.size() - 1:
			_good(await _ticks_until(func() -> bool: return p.turn == turn + 1, 14.0), "sung by both: %d" % p.turn)
	_good(await _ticks_until(func() -> bool: return p.is_solved, 14.0), "and the last one with the note that nobody had")
	_good(await _ticks_until(func() -> bool: return p._apart == 0.0, 6.0), "the bows come together")
	_good(bool(Game.flag(&"puzzle_duet")) and p._blooms.all(func(b: Node3D) -> bool: return b.has_meta(&"out")), "every bed is in flower here")

# ---- the strider -------------------------------------------------------

func _strider() -> void:
	var s := _level.get("strider") as GardenStrider
	# First the one who is only near, or it goes off with the other as if nobody were there
	if not host:
		_put(_land((_find("NearShelf") as Node3D).global_position))
	await _secs(1.0)
	await _meet("one is near")
	if host:
		_put(s.to_global(Vector3(0, 0.3, 0.6)))
	await _meet("one is on it")
	await _secs(6.0)
	var other: Player = _pal() if host else _player
	_good(not s.moving and s.along < 1.0, "it waits for the other: %.1f on its way, they are %.1f m off, %.1f m lower%s" % [s.along, other.global_position.distance_to(s.global_position), s.global_position.y - other.global_position.y, "" if Coop.all_up() else ", and one is down"])
	await _meet("waited")
	if not host:
		_put(s.to_global(Vector3(0.8, 0.3, 0.6)))
	_good(await _ticks_until(func() -> bool: return s.along > 6.0, 14.0), "and off it goes: %.1f" % s.along)
	_good(s.carries(_player) and s.riding(), "with whoever is here")
	var feet := s._feet.duplicate()
	await _secs(6.0)
	_good(range(4).any(func(i: int) -> bool: return s._feet[i].distance_to(feet[i]) > 1.0), "it walks here")
	var under := range(4).map(func(i: int) -> float: return (s._feet[i] - s.global_position).length())
	_good(under.max() < 34.0, "on its own feet: %.0f m at most" % under.max())
	_good(await _ticks_until(func() -> bool: return s.along > s.length() - 1.0, 100.0), "it comes to the far shelf")
	_good(_player.global_position.distance_to(s.global_position) < 4.5, "and nobody has been lost: %.1f m" % _player.global_position.distance_to(s.global_position))
	var pet := _level.get("biscuit") as Biscuit
	_good(pet.global_position.distance_to(s.global_position) < 6.0, "Biscuit rode along: %.1f m" % pet.global_position.distance_to(s.global_position))

# ---- the last ring -----------------------------------------------------

func _ending() -> void:
	if host:
		for id: StringName in [&"garden_light", &"garden_water", &"puzzle_duet", &"garden_whole"]:
			Game.set_flag(id)
	var guard := _find("Defend") as EncounterZone
	_put(_land(guard.global_position + Vector3(0.8 if host else -0.8, 1.0, 2.0)))
	_good(await _ticks_until(func() -> bool: return guard.running, 10.0), "it begins here")
	_good(bool(_level.get("fighting")), "the hands are up")
	await _meet("in it")
	if host:
		guard.load_state(true)
		guard.completed.emit()
	_good(await _ticks_until(func() -> bool: return not _level.get("fighting"), 8.0), "and down again")
	var wall := (_find("PaperWall") as Node).get_node(^"PaperShape") as CollisionShape3D
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"garden_open")) and wall.disabled, 12.0), "the thin wall opens here")
	await _meet("open")
	var out := _find("Leave") as TriggerVolume
	if host:
		_put(out.global_position)
	await _secs(2.0)
	_good(not _level.finished, "nobody leaves alone")
	await _meet("one is out")
	if not host:
		_put(out.global_position + Vector3(0.8, 0, 0))
	_good(await _until(func() -> bool: return _level.finished, 12.0), "together they do")
