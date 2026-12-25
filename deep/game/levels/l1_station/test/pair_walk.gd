extends "res://levels/l1_station/test/walk_stage.gd"
# Two games take Station Nine together, from the jetty to the lift, with keys and mouse only: both walk the steps of
# walk_stage.gd, take turns at whatever is to be used, wait for each other after each step, help each other up, and compare
# what they know after it.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_walk.gd delay=40 loss=2 most=600 rooms=0-8
# When both are down the game goes back to the last checkpoint, and so do they; more than three times is a failure.
#   rooms=<from>-<to>[+calm][+swap][+trace][+seed3]    calm: nobody can be hurt; swap: the other one begins

## Fight -> the first step by which it has been fought.
const FOUGHT := {WashroomBite = 9, CommonFight = 11, ShopFight = 14, HubAmbush = 16, TunnelFight = 18, PumpFight = 25, ArchStalker = 32}

## A person's hands on a quiet puzzle. There is no navigation mesh in there, so it walks straight.
class Fingers extends "res://puzzles/test/hands.gd":
	func tick(n := 1) -> void:
		for i in n:
			await get_tree().physics_frame

	func walk(goal: Vector3, close := 0.3, limit := 8.0) -> bool:
		var time := 0.0
		while time < limit and Vector2(player.global_position.x - goal.x, player.global_position.z - goal.z).length() > close:
			var to := Vector3(goal.x, player.global_position.y + 1.5, goal.z)
			turn(to)
			key(KEY_W, absf(off(to).x) < 0.5)
			await tick()
			time += 1.0 / 60.0
		still()
		return time < limit

	func stand_for(piece: PuzzlePiece) -> Vector3:
		var at := puzzle.to_local(piece.global_transform * piece.box.get_center()) + Vector3(0, 0, 1.35)
		return puzzle.to_global(Vector3(at.x, 0, at.z))

var host := false
var folder := ""
var at_step := 0
var swapped := 0
var helping := false
var downs := 0
var retries := 0
## Host: checkpoint -> the step it was reached in.
var reached := {}
var calm := false
var number := 1
signal _never
signal _stepped

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var words := args[2].split("+")
	var from := int(words[0].get_slice("-", 0))
	var to := int(words[0].get_slice("-", 1))
	swapped = int("swap" in words)
	trace = "trace" in words
	calm = "calm" in words
	for w in words:
		if w.begins_with("seed"):
			number = int(w.trim_prefix("seed"))
	seed(number * 2 + int(host))
	Settings.volatile = true
	Coop.trying = [&"l1_station"]
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		Game.new_game(Tuning.STANDARD)
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(_both, 90.0), "both are in the level"):
		return
	_take_over()
	_good(_level.level_id == &"l1_station", "a new game for two begins at Station Nine: %s" % _level.level_id)
	Game.entering.connect(func(_id: StringName) -> void: dead = true)
	Game.checkpoint_reached.connect(func() -> void:
		if Game.checkpoint_id and not reached.has(Game.checkpoint_id):
			reached[Game.checkpoint_id] = at_step
		_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	_skip_scenes()
	_good(await _until(func() -> bool: return not Story.in_cutscene and _level.has_node(^"Play/PairJetty"), 60.0), "the opening is over")
	_good(_level.find_children("SoloOnly*", "", true, false).is_empty(), "nothing is left of the solo way over")
	if from > 0:
		await _both_jump_in(from)
	await _meet("start")
	at_step = from
	reached[Game.checkpoint_id] = from
	while at_step <= mini(to, STEPS.size() - 1) and not _finished():
		var over := [false]
		_stepped.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
		_whole_step(at_step)
		while not over[0] and not dead:
			await get_tree().physics_frame
		if not dead:
			at_step += 1
		elif not await _again():
			return
	if to >= STEPS.size() - 1:
		_good(await _until(func() -> bool: return _level.finished and _level.hud._open is Summary, 90.0), "both see how it went")
	_bot.release_all()
	_good(stuck == 0, "nobody needed help from outside: %d times" % stuck)
	_say("over in %.0f s, hurt %d, down %d times, back to a checkpoint %d times, %s" % [clock, hurt, downs, retries, _state()])
	await _meet("over")

## This level's own player and bot, now and after every reload.
func _take_over() -> void:
	_level = Game.level
	_player = _level.player
	_player.invulnerable = calm
	_last = _player.health
	_player.health_changed.connect(_note_health)
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: _say("fight %s, %s" % [zone.name, _state()]))
		zone.completed.connect(func() -> void: _say("won %s, %s" % [zone.name, _state()]))
	if is_instance_valid(_bot):
		_bot.free()
	_bot = Walker.new()
	_bot.setup(_player, &"competent", number * 2 + int(host) + retries * 10)
	add_child(_bot)
	_bot.set_physics_process(false)

func _whole_step(i: int) -> void:
	var began := clock
	_bot.set_physics_process(true)
	await _step(STEPS[i])
	# After the lift there is nothing to compare: the last scene runs, and the host may be further on.
	if not _finished() and i < STEPS.size() - 1:
		await _gather()
		_say("%-15s %4.0f s, %s" % [STEPS[i][0], clock - began, _state()])
		_bot.goal = Vector3.INF
		await _meet("step%d" % i)
		await _compare(STEPS[i][0])
	_stepped.emit()

## Both were down. Whatever was going on stops where it stands (see _tick), and they begin again where the game puts them.
func _again() -> bool:
	for sig: Dictionary in _stepped.get_connections():
		_stepped.disconnect(sig.callable)
	retries += 1
	_bot.release_all()
	_bot.set_physics_process(false)
	_say("both down in '%s'" % STEPS[at_step][0])
	for i in 10:
		await get_tree().physics_frame
	if not _good(await _until(_both, 60.0), "both are back in the level"):
		return false
	dead = false
	helping = false
	_take_over()
	for i in 60:
		await get_tree().physics_frame
	var back: Variant = await _swap("again", reached.get(Game.checkpoint_id, 0))
	at_step = int(back) if not host else int(reached.get(Game.checkpoint_id, 0))
	_say("back at '%s', %s" % [STEPS[at_step][0], _state()])
	return _good(retries <= 3, "back to a checkpoint for the %d. time" % retries)

func _finished() -> bool:
	return is_instance_valid(_level) and _level.finished

func _good(ok: bool, what: String) -> bool:
	print(("ok   " if ok else "FAIL ") + what)
	return ok

func _say(text: String) -> void:
	print("      %5.0f  %s" % [clock, text])

func _both() -> bool:
	return Coop.together() and Coop.tale.settled() and not Game.is_busy() and is_instance_valid(Game.level)

func _until(what: Callable, longest: float) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > longest * 1000.0:
			return false
		await get_tree().process_frame
	return true

func _join(port: int) -> bool:
	for attempt in 20:
		Coop.join("127.0.0.1:%d" % port)
		if await _until(func() -> bool: return Coop.active, 3.0):
			return true
	return false

# ---- the two of them ---------------------------------------------------

## Wait until the other has come as far. Fights go on meanwhile.
func _meet(what: String) -> void:
	await _swap(what, true)

## Show each other a value; returns theirs.
func _swap(what: String, mine: Variant) -> Variant:
	var base := folder.path_join(("note_%d_%s" % [retries, what]).validate_filename().replace(" ", "_") + ".")
	var file := FileAccess.open(base + "tmp%d" % int(host), FileAccess.WRITE)
	file.store_var(mine)
	file.close()
	DirAccess.rename_absolute(base + "tmp%d" % int(host), base + str(int(host)))
	var other := base + str(int(not host))
	var from := Time.get_ticks_msec()
	while not FileAccess.file_exists(other):
		if Coop.link.other == 0 or Time.get_ticks_msec() - from > 240000:
			_good(false, "the other one never came to '%s'" % what)
			return null
		await _tick()
	return FileAccess.open(other, FileAccess.READ).get_var()

func _digest() -> Dictionary:
	var doors := {}
	for d: Door in _level.find_children("*", "Door", true, false):
		doors[String(d.name)] = [d.is_open, d.sealed]
	return {items = _level.save_state().items, doors = doors, flags = Game.flags.duplicate(), objective = Game.objective,
		weapons = Game.loadout.weapons.duplicate(), amber = Game.loadout.amber, keys = Game.loadout.keys.duplicate(), foes = Coop.foes.count(),
		checkpoint = Game.checkpoint_id}

func _compare(what: String) -> void:
	var mine := {}
	var theirs: Variant
	# Something may be on its way at the moment of looking.
	for turn in 4:
		for i in 50:
			await _tick()
		mine = _digest()
		theirs = await _swap("%s_%d" % [what, turn], mine)
		if theirs == null:
			return
		# Only the host saves.
		mine.erase("checkpoint")
		theirs.erase("checkpoint")
		if mine.hash() == theirs.hash():
			break
	var odd: Array[String] = []
	for k: String in mine:
		if mine[k] is Dictionary:
			for id: Variant in mine[k].merged(theirs[k]):
				if var_to_str(mine[k].get(id)) != var_to_str(theirs[k].get(id)):
					odd.append("%s %s: %s here, %s there" % [k, id, mine[k].get(id), theirs[k].get(id)])
		elif var_to_str(mine[k]) != var_to_str(theirs[k]):
			odd.append("%s: %s here, %s there" % [k, mine[k], theirs[k]])
	_good(odd.is_empty(), "%s: both agree%s" % [what, "" if odd.is_empty() else " not on " + "; ".join(odd)])

func _pal() -> CoopPartner:
	return Coop.people.partner

## Whose turn it is to use what this step is about.
func _my_turn() -> bool:
	return (at_step + swapped + int(host)) % 2 == 0

## Hold the button through every scene.
func _skip_scenes() -> void:
	var held := false
	while is_inside_tree():
		if held != Story.in_cutscene:
			held = Story.in_cutscene
			_press_key(KEY_E, held)
		await get_tree().process_frame

func _press_key(code: Key, on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = on
	Input.parse_input_event(event)

func _tap_key(code: Key) -> void:
	_press_key(code, true)
	for i in 5:
		await _tick()
	_press_key(code, false)
	for i in 5:
		await _tick()

## Every wait goes through here, so whoever is down is waited for, and whoever is up goes to help.
func _tick() -> void:
	await super()
	if dead:
		await _never
	if helping:
		return
	if (_player as CoopPlayer).down:
		downs += 1
		_say("down at %s" % _here())
		helping = true
		while (_player as CoopPlayer).down:
			await super()
			if dead:
				await _never
		helping = false
		_say("up again, %s" % _state())
	elif is_instance_valid(_pal()) and _pal().down:
		await _help_up()

func _help_up() -> void:
	helping = true
	var goal := _bot.goal
	var steering := _bot.is_physics_processing()
	var time := 0.0
	while is_instance_valid(_pal()) and _pal().down and not (_player as CoopPlayer).down and not dead and time < 40.0:
		var near := _player.global_position.distance_to(_pal().global_position) < 2.0
		var free := not is_instance_valid(_bot._target) or _pal().down_for > 15.0
		if near and free:
			_bot.release_all()
			_bot.set_physics_process(false)
			_look(_pal().get_node(^"Help").use_point())
			_bot._key("use", is_instance_valid(_player.interact.target))
		else:
			_bot._key("use", false)
			_bot.set_physics_process(true)
			_bot.goal = _pal().global_position
			if free and fmod(time, 1.0) < 1.0 / 60.0 and not _reach(_player.global_position, _pal().global_position):
				await _by_ladder(_pal().global_position)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	_bot.goal = goal
	_bot.set_physics_process(steering)
	helping = false

## They lie above or below: take the ladder that leads there.
func _by_ladder(to: Vector3) -> void:
	if await _climb_out(to, "help"):
		return
	for ladder: Ladder in _level.find_children("*", "Ladder", true, false):
		var foot := ladder.global_position + ladder.global_basis.z * 0.9
		var top := ladder.global_position - ladder.global_basis.z * 0.8 + Vector3.UP * (ladder.size.y - 0.5)
		if _reach(_player.global_position, top) and _reach(foot, to):
			_say("   down %s to help" % ladder.name)
			await _down(top, ladder, "help")
			return

func _both_jump_in(at: int) -> void:
	await _meet("jump")
	if host:
		for id: String in FOUGHT:
			var zone := _find(id) as EncounterZone
			if zone and FOUGHT[id] <= at:
				zone.done = true
				if zone.flag_on_complete:
					Game.set_flag(zone.flag_on_complete)
		for i in at:
			if STEPS[i][1] == "puzzle":
				Game.set_flag(StringName("puzzle_" + (_find(STEPS[i][3]) as PuzzleRoom).id))
		await _jump_in(at)
		# Come back here, with what they have now, and not to the beginning.
		var near: Checkpoint
		var far := INF
		for c: Checkpoint in _level.find_children("Check*", "Checkpoint", true, false):
			var off := (c.global_position - _player.global_position) * Vector3(1, 4, 1)
			if off.length() < far:
				far = off.length()
				near = c
		near.activate()
	else:
		for k in range(at - 1, -1, -1):
			if STEPS[k][1] != "clear" and STEPS[k][2] != Vector3.INF:
				_player.global_position = STEPS[k][2] + Vector3(0.8, 0.3, 0)
				break
	for i in 60:
		await get_tree().physics_frame
	await _until(func() -> bool: return not Story.in_cutscene, 40.0)
	await _meet("landed")
	# A scene on the way has put both somewhere else.
	for k in range(at - 1, -1, -1):
		if STEPS[k][1] != "clear" and STEPS[k][2] != Vector3.INF:
			_player.global_position = STEPS[k][2] + Vector3(0.4 if host else -0.4, 0.3, 0)
			break
	for i in 30:
		await get_tree().physics_frame

# ---- steps that are not the same for two --------------------------------

func _step(s: Array) -> void:
	if s[1] == "leap":
		await _line()
	elif s[1] == "take" and not _find(s[3]):
		return  # the other one has it, and so have both
	elif s[1] in ["use", "take"] and not _my_turn():
		# The other one does it. Stand by, and see it done.
		var node := _find(s[3])
		var at: Vector3 = s[2] if s[2] != Vector3.INF else NavigationServer3D.map_get_closest_point(_player.get_world_3d().navigation_map, node.global_position)
		await _walk(at, s[0], 3.0)
	elif s[1] == "puzzle":
		await _puzzle_for_two(_find(s[3]), s[0])
	else:
		await super(s)

## One goes in and works it, the other waits outside.
func _puzzle_for_two(room: PuzzleRoom, title: String) -> void:
	if _my_turn():
		await _puzzle(room, title)
		return
	await _walk(room.to_global(Vector3(1.0, 0, 2.4)), title, 1.4)

## With this player's own hands, piece by piece, as the other one hears and sees it.
func _puzzle(room: PuzzleRoom, title: String) -> void:
	if not room.built():
		await super(room, title)
		return
	await _walk(room.to_global(Vector3(0, 0, 1.2)), title, 0.6)
	for door: Door in _level.find_children("*", "Door", true, false):
		if not door.is_open and door.global_position.distance_to(room.global_position) < 2.0:
			await _open(door)
	await _straight(room, -1.4, title)
	_hands(false)
	var puzzle: QuietPuzzle = room.get_child(0)
	var fingers := Fingers.new()
	add_child(fingers)
	fingers.setup(_player, puzzle, false)
	var flag := StringName("puzzle_" + room.id)
	var moves := 0
	var began := clock
	while clock - began < 150.0 and not Game.flag(flag) and not dead:
		@warning_ignore("redundant_await")
		await puzzle._until_still()
		var move := puzzle.next_move()
		if move:
			await fingers.make(move, moves % 2 == 1)
			moves += 1
		for i in 20:
			await _tick()
	var where := _here()
	if not _good(Game.flag(flag) == true, "%s solved by hand by the %s in %d moves, %.0f s" % [room.id, "host" if host else "guest", moves, clock - began]):
		_say("   %s from %s, next %s" % [fingers.trouble, where, puzzle.next_move()])
		stuck += 1
	await fingers.walk(room.to_global(Vector3(0, 0, -1.4)))
	fingers.queue_free()
	await _straight(room, 1.2, title)
	_hands(true)

## The middle of the jetty: one holds the Line, the other goes over the edge on it and lets the span down.
func _line() -> void:
	var jetty: PairJetty = _level.get_node(^"Play/PairJetty")
	var holds := _my_turn()
	if holds:
		await _walk(Vector3(2.7, 0, 80), "the Line", 0.7)
		_hands(false)
		_good(await _press(jetty.taken.use.use_point(), func() -> bool: return jetty.taken.on, jetty.taken.hold_time), "the Line is there to be taken")
	_good(await _until(func() -> bool: return LineTool.of(_player) != null and is_instance_valid(CoopLine.current), 5.0), "it is in this one's hands")
	if not LineTool.of(_player):
		stuck += 1
		return
	await _walk(Vector3(1.2, 0, 72.4) if holds else Vector3(2.7, 0, 71.4), "the edge", 0.6)
	_hands(false)
	await _meet("edge")
	var line := CoopLine.current
	var tool := LineTool.of(_player)
	var wet := [0]
	for c in jetty.catchers:
		c.caught.connect(func(_p: Player) -> void:
			wet[0] += 1
			_say("in the sea at %s, hanging %s, on the Line %s" % [_here(), tool.hanging, tool.on_line()]))
	if holds:
		await _look_until(func() -> Vector3: return CoopLine.chest(_pal()), func() -> bool: return tool.target == _pal(), 3.0)
		await _tap_key(KEY_C)
		_good(await _until(line.strung, 3.0), "one tap clips on")
		await _tap_key(KEY_CTRL)
		_good(await _until(func() -> bool: return tool.braced, 2.0), "and one braces")
		await _meet("braced")
		await _meet("over the edge")
		_press_key(KEY_W, true)
		_good(await _ticks_until(func() -> bool: return _pal().global_position.y < -1.75, 12.0), "the other is let down to %.2f" % _pal().global_position.y)
		_press_key(KEY_W, false)
		await _meet("released")
		_press_key(KEY_S, true)
		_good(await _ticks_until(func() -> bool: return _pal().motor.on_ground and _pal().global_position.y > -0.3, 20.0), "and hauled up again to %.2f" % _pal().global_position.y)
		_press_key(KEY_S, false)
		await _tap_key(KEY_CTRL)
	else:
		await _meet("braced")
		await _look_until(func() -> Vector3: return Vector3(2.7, 1.4, 60), func() -> bool: return false, 0.6)
		_bot._key("forward", true)
		_good(await _ticks_until(func() -> bool: return tool.hanging, 5.0), "the other steps off and hangs")
		_bot._key("forward", false)
		await _meet("over the edge")
		var point := jetty.release.use.use_point()
		_good(await _press_long(point, func() -> bool: return jetty.release.on, 25.0), "the release is in reach, from %s" % _here())
		_bot.release_all()
		await _meet("released")
		var time := 0.0
		while time < 20.0 and not (_player.is_on_floor() and _player.global_position.y > -0.3):
			_look(Vector3(_player.global_position.x, 1.5, 76))
			_bot._key("forward", true)
			await _tick()
			time += 1.0 / 60.0
		_bot.release_all()
		_good(wet[0] == 0, "they were hauled up, not fished out: %s" % _here())
	await _meet("up")
	_good(await _until(jetty.span.is_open, 10.0), "the span is down")
	if holds:
		await _look_until(func() -> Vector3: return _player.global_position + Vector3(3, 9, 6), func() -> bool: return tool.target == null, 2.0)
		await _tap_key(KEY_C)
		_good(await _until(func() -> bool: return not line.strung(), 3.0), "the Line is put away")
	await _meet("unclipped")
	_hands(true)
	await _leap(Vector3(1.4 if holds else 2.8, 0, 71.6), Vector3(1.4 if holds else 2.8, 0, 65), "the step")
	await _walk(Vector3(2, 0, 57), "the shore half")

func _look_until(at: Callable, done: Callable, longest: float) -> void:
	var time := 0.0
	while time < longest and not done.call():
		_look(at.call())
		await _tick()
		time += 1.0 / 60.0

func _ticks_until(what: Callable, longest: float) -> bool:
	var time := 0.0
	while not what.call():
		if time > longest:
			return false
		await _tick()
		time += 1.0 / 60.0
	return true

func _press(point: Vector3, done: Callable, hold: float) -> bool:
	# Only what was meant: a note lying near would open instead.
	var time := 0.0
	var held := 0.0
	var ok := false
	while time < 8.0:
		if done.call():
			ok = true
			break
		_look(point)
		var thing := _player.interact.target
		var on := is_instance_valid(thing) and (thing.use_point() as Vector3).distance_to(point) < 0.6
		held = held + 1.0 / 60.0 if on else 0.0
		_bot._key("use", on and fmod(held, hold + 0.7) < hold + 0.35)
		await _tick()
		time += 1.0 / 60.0
	_bot._key("use", false)
	if not ok:
		var to := point - _player.view.aim_origin()
		_say("   no use: %.2f m off, %d degrees aside, in view %s, controlled %s, screen %s, held %s" % [to.length(), rad_to_deg(to.angle_to(_player.view.forward())),
			_player.interact.target, _player.controlled, _level.hud._open, Input.is_action_pressed(&"interact")])
	return ok

## Hold the button for as long as the thing is in view.
func _press_long(point: Vector3, done: Callable, longest: float) -> bool:
	var time := 0.0
	while not done.call():
		if time > longest:
			_bot._key("use", false)
			return false
		_look(point)
		_bot._key("use", is_instance_valid(_player.interact.target))
		await _tick()
		time += 1.0 / 60.0
		if trace and fmod(time, 1.0) < 1.0 / 60.0:
			_say("   reaching from %s, in view: %s" % [_here(), _player.interact.target])
	_bot._key("use", false)
	return true
