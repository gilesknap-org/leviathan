extends "res://levels/heights/test/pair_day.gd"
# Flares for two, in the test arena: each player is told of them once, also after loading, playing the chapter again and coming back; and while one burns, skitters
# attack neither of the two who stand close to it, whoever threw it. How near they come is printed, as the host has it and as the guest sees it.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_flares.gd delay=40 loss=2 most=400 rooms=all

const COUNT := 5
const FIRST := "Press {flare} to throw a flare. Stay close while it burns and the little ones won’t attack."
var port := 0

func play(args: PackedStringArray) -> void:
	port = int(args[1])
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	# The arena under the name of a chapter
	var arena := FileAccess.open("user://arena_two.tscn", FileAccess.WRITE)
	arena.store_string(FileAccess.get_file_as_string("res://tests/arena.tscn").replace('&"arena"', '&"l2_workings"'))
	arena.close()
	Game.level_paths = {&"l2_workings": "user://arena_two.tscn"}
	if host:
		if not _good(Coop.open_game(port) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		# The host has been told already. Whoever is new has not
		Game.loadout.learn([&"hint_flare"])
		Game.start_level(&"l2_workings")
	elif not _good(await _join(port), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l2_workings", 120.0), "both are in the arena"):
		return
	await _settle_in()
	await _told(not host, "a new game")
	await _meet("told")
	await get_tree().create_timer(1.0).timeout
	if host:
		_good(Coop.people.theirs.knows(&"hint_flare"), "the host knows that the guest has been told")
	await _light(true, 1.2)
	await _light(false, 1.2)
	await _light(true, 4.0)
	await _light(false, 4.0)
	await _meet("thrown")
	_good(Game.loadout.knows(&"threw_flare") and Game.loadout.flares == 0, "each has thrown both of theirs")
	await get_tree().create_timer(1.0).timeout
	var was := _level.get_instance_id()
	if host:
		Game.save()
		Game.retry(false)
	_good(await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level.get_instance_id() != was and _both(), 90.0), "both have loaded again")
	await _settle_in()
	await _told(false, "after loading")
	await _meet("loaded")
	# The chapter from its beginning. The partner was new then, and nothing was kept of them
	was = _level.get_instance_id()
	if host:
		_good(not Game.level_starts["l2_workings"].other, "the chapter began without anything of the partner's")
		Game.replay_level(&"l2_workings")
	_good(await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level.get_instance_id() != was and _both(), 90.0), "both play the chapter again")
	await _settle_in()
	_good(Game.loadout.knows(&"threw_flare"), "whoever plays it again still knows what a flare is")
	# There has to be one to be told of
	Game.loadout.give(&"flares", 2, Loadout.MAX_FLARES)
	await _told(false, "playing it again")
	await _meet("again")
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		_good(await _until(_both, 90.0), "and is back")
	else:
		await get_tree().create_timer(1.0).timeout
		Coop.leave()
		Game.loadout = Loadout.new()
		await get_tree().create_timer(3.0).timeout
		_good(await _join(port), "the guest is let in again")
		_good(await _until(_both, 90.0), "and is in the level")
	await _settle_in()
	_good(Game.loadout.knows(&"threw_flare"), "and still knows what a flare is")
	await _told(false, "coming back")
	await _meet("end")

func _tick() -> void:
	await get_tree().physics_frame

func _settle_in() -> void:
	_level = Game.level
	_player = _level.player
	await get_tree().create_timer(1.0).timeout
	_player.invulnerable = true

## Whatever else there is to say goes by at once.
func _told(wanted: bool, when: String) -> void:
	var hints: Hints = _level.hud.hints
	var seen := 0
	# What two learn of the Line goes first
	var end := Time.get_ticks_msec() + (90000 if wanted else 9000)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if hints._left > 0.0:
			if hints._source == FIRST:
				seen += 1
				# And not once more
				end = mini(end, Time.get_ticks_msec() + 6000)
			hints._left = 0.0
		hints._gap = 0.0
		# The lesson in pointing goes first
		Coop.signs.teach = 0.0
	_good(seen == int(wanted), "%s: the %s is told of flares %d times" % [when, "host" if host else "guest", seen])

## Who throws it has it at their feet, and the other stands so far off.
func _light(by_host: bool, other: float) -> void:
	var who := ("host" if by_host else "guest") + ("" if other < 2.0 else " far")
	await _meet("light " + who)
	_player.place(Transform3D(Basis.IDENTITY, Vector3(0.0 if host == by_host else other, 0.05, 10)))
	_player.view.pitch = -1.3
	await get_tree().create_timer(1.0).timeout
	await _meet("throw " + who)
	if host == by_host:
		_player.arsenal.flares.throw()
	_good(await _until(func() -> bool: return get_tree().get_node_count_in_group(&"flare") == 1, 5.0), "both see the %s's flare" % who)
	var flare: Flare = get_tree().get_first_node_in_group(&"flare")
	await get_tree().create_timer(1.5).timeout
	var pack: Array[Enemy] = []
	if host:
		for i in COUNT:
			var s: Enemy = (_level as Node).call(&"spawn", &"skitter", flare.global_position * Vector3(1, 0, 1) + Vector3(0, 0.1, -9).rotated(Vector3.UP, (i - 2) * 0.7), false)
			s.alert(_player.global_position)
	await _until(func() -> bool: return get_tree().get_nodes_in_group(&"enemy").size() == COUNT, 5.0)
	# Hurt, and well again at once
	var hits := [0]
	var count := func(_amount: float, _angle: float, _hit: Hit) -> void: hits[0] += 1
	_player.hurt.connect(count)
	_player.invulnerable = false
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		pack.append(e)
	_good(pack.size() == COUNT, "%d skitters come" % pack.size())
	var edge: float = flare.reach * Tuning.value(&"light_fear", &"skitter")
	var nearest := INF
	var inside := 0.0
	var at := flare.global_position
	var began := Time.get_ticks_msec()
	while is_instance_valid(flare) and flare.lit:
		await get_tree().physics_frame
		at = flare.global_position
		_player.top_up(100.0)
		for s in pack:
			var gap := s.global_position.distance_to(at)
			nearest = minf(nearest, gap)
			inside += float(gap < edge - 0.3) / 60.0
	print("LIGHT %s's flare as the %s has it: at %s, edge %.1f m, nearest %.1f m, inside %.1f s in all, %.0f s; this player %.1f m from it, hit %d times" % [
		who, "host" if host else "guest", at, edge, nearest, inside, (Time.get_ticks_msec() - began) / 1000.0, _player.global_position.distance_to(at), hits[0]])
	_good(hits[0] == 0, "the %s is not attacked by the %s's flare: hit %d times" % ["host" if host else "guest", who, hits[0]])
	# And when it is out they do come
	_good(await _until(func() -> bool:
		_player.top_up(100.0)
		return pack.any(func(s: Enemy) -> bool: return s.global_position.distance_to(at) < edge - 1.5), 15.0), "they come when it is out")
	_player.invulnerable = true
	_player.hurt.disconnect(count)
	await _meet("out " + who)
	if host:
		for s in pack:
			s.queue_free()
	await _until(func() -> bool: return get_tree().get_nodes_in_group(&"enemy").is_empty(), 5.0)
