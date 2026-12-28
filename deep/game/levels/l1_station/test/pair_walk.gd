extends "res://levels/l1_station/test/walk_stage.gd"
# Two games take Station Nine together, from the jetty to the lift, with keys and mouse only: both walk the steps of
# walk_stage.gd, take turns at whatever is to be used, wait for each other after each step, help each other up, and compare
# what they know after it.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_walk.gd delay=40 loss=2 most=600 rooms=0-8
# When both are down the game goes back to the last checkpoint, and so do they; more than three times is a failure.
#   rooms=<from>-<to>[+calm][+swap][+trace][+seed3][+tries20][+low22]    calm: nobody can be hurt; swap: the other one begins;
#   tries: so many times back to a checkpoint before the run fails (3);
#   low: after a jump in one of them has only so many rivets and the other full pockets, turn about by seed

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
## Real milliseconds that one waits for the other.
var longest_wait := 240000
var swapped := 0
var helping := false
var downs := 0
var retries := 0
var most_retries := 3
var low := -1
## Step -> how often this one went down in it, and how often both did.
var downs_in := {}
var retries_in := {}
## The last hits this one took: [when, how much, by whom].
var _blows: Array[Array] = []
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
		elif w.begins_with("tries"):
			most_retries = int(w.trim_prefix("tries"))
		elif w.begins_with("low"):
			low = int(w.trim_prefix("low"))
	seed(number * 2 + int(host))
	Settings.volatile = true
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
	# A message lost right after loading is sent again only seconds later, and the opening is over when both have asked for that.
	_good(await _until(func() -> bool: return _player.controlled and not get_tree().paused, 15.0), "they have their hands, and the world goes on")
	if from > 0:
		await _both_jump_in(from)
		if low >= 0:
			var full := (number + int(host)) % 2 == 0
			Game.loadout.loaded[&"rivet_gun"] = 12 if full else mini(low, 12)
			Game.loadout.reserve[&"rivets"] = Loadout.MAX_RESERVE.rivets if full else maxi(low - 12, 0)
	await _meet("start")
	at_step = from
	reached[Game.checkpoint_id] = from
	await _all_steps(to)

func _all_steps(to: int) -> void:
	while at_step <= mini(to, steps.size() - 1) and not _finished():
		var over := [false]
		_stepped.connect(func() -> void: over[0] = true, CONNECT_ONE_SHOT)
		_whole_step(at_step)
		while not over[0] and not dead:
			await get_tree().physics_frame
		if not dead:
			at_step += 1
		elif not await _again():
			return
	if to >= steps.size() - 1:
		_good(await _until(func() -> bool: return _level.finished and _level.hud._open is Summary, 90.0), "both see how it went")
	_bot.release_all()
	_good(stuck == 0, "nobody needed help from outside: %d times" % stuck)
	_say("over in %.0f s, hurt %d, down %d times, back to a checkpoint %d times, %s" % [clock, hurt, downs, retries, _state()])
	_say("count of downs %s; of both down %s; seconds in a fight with both guns empty %s" % [downs_in, retries_in, dry_in])
	await _meet("over")
	if to >= steps.size() - 1:
		await _the_end()
	else:
		_say("cut short on purpose after '%s': THE END WAS LEFT OUT" % steps[to][0])

## On to the next chapter there is for two, still joined.
func _the_end() -> void:
	await get_tree().create_timer(2.0).timeout
	(_level.hud._open as Summary)._go_on()
	var next: StringName = Game.chapters()[1].id
	_good(await _until(func() -> bool: return _both() and Game.level_id == next, 90.0), "both go on to %s: %s" % [next, Game.level_id])
	_note("gone on")
	await _until(func() -> bool: return _noted("gone on"), 30.0)

## This level's own player and bot, now and after every reload.
func _take_over() -> void:
	_level = Game.level
	_player = _level.player
	_player.invulnerable = calm
	_last = _player.health
	if not _player.health_changed.is_connected(_note_health):
		_player.health_changed.connect(_note_health)
		_player.hurt.connect(_note_blow)
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: _say("fight %s, %s" % [zone.name, _state()]))
		if trace and host:
			zone.wave_started.connect(func(wave: int) -> void: _say("wave %d of %s after %d kills; about: %s" % [wave, zone.name, Game.stats.kills,
				get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive).map(func(e: Enemy) -> String: return "%s%s" % [e.id, e.global_position.snapped(Vector3.ONE)])]))
		zone.completed.connect(func() -> void: _say("won %s, %s" % [zone.name, _state()]))
	if is_instance_valid(_bot):
		_bot.free()
	_bot = Walker.new()
	_bot.crawls = true
	_bot.setup(_player, &"competent", number * 2 + int(host) + retries * 10)
	add_child(_bot)
	_bot.set_physics_process(false)

func _whole_step(i: int) -> void:
	var began := clock
	_bot.set_physics_process(true)
	await _step(steps[i])
	# After the lift there is nothing to compare: the last scene runs, and the host may be further on.
	if not _finished() and i < steps.size() - 1:
		await _gather()
		_say("%-15s %4.0f s, %s" % [steps[i][0], clock - began, _state()])
		_bot.goal = Vector3.INF
		await _meet("step%d" % i)
		# On a full machine a guest's copy of the level may be some seconds behind just after the loading
		await _compare(steps[i][0], 12 if i == 0 else 4)
		if steps[i][0] in ["spanner", "rivet gun"]:
			var tool: StringName = &"spanner" if steps[i][0] == "spanner" else &"rivet_gun"
			_good(await _until(func() -> bool: return _player.arsenal.current == tool, 3.0), "both have it in hand, whoever took it: '%s'" % _player.arsenal.current)
		if steps[i][0] == "lift station":
			_good(Game.objective == "Take the lift down", "at the lift it says '%s'" % Game.objective)
	_stepped.emit()

## Both were down. Whatever was going on stops where it stands (see _tick), and they begin again where the game puts them.
func _again() -> bool:
	for sig: Dictionary in _stepped.get_connections():
		_stepped.disconnect(sig.callable)
	retries += 1
	var place: String = steps[at_step][0]
	retries_in[place] = retries_in.get(place, 0) + 1
	_bot.release_all()
	_bot.set_physics_process(false)
	_say("both down in '%s'" % steps[at_step][0])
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
	_say("back at '%s', %s" % [steps[at_step][0], _state()])
	# However many are allowed in all: more than six at one place is a place nobody gets past
	return _good(retries <= most_retries and retries_in[place] <= 6, "back to a checkpoint for the %d. time, the %d. for '%s'" % [retries, retries_in[place], place])

func _finished() -> bool:
	return is_instance_valid(_level) and _level.finished

func _good(ok: bool, what: String) -> bool:
	print(("ok   " if ok else "FAIL ") + what)
	return ok

func _say(text: String) -> void:
	print("      %5.0f  %s" % [clock, text])

func _both() -> bool:
	return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and is_instance_valid(Game.level)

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
	_note(what, mine)
	var base := _base(what)
	var other := base + str(int(not host))
	var from := Time.get_ticks_msec()
	while not FileAccess.file_exists(other):
		if Coop.link.other == 0 or Time.get_ticks_msec() - from > longest_wait:
			_good(false, "the other one never came to '%s'" % what)
			return null
		await _tick()
	return FileAccess.open(other, FileAccess.READ).get_var()

func _base(what: String) -> String:
	return folder.path_join(("note_%d_%s" % [retries, what]).validate_filename().replace(" ", "_") + ".")

## Say something without waiting for the answer.
func _note(what: String, mine: Variant = true) -> void:
	var base := _base(what)
	var file := FileAccess.open(base + "tmp%d" % int(host), FileAccess.WRITE)
	file.store_var(mine)
	file.close()
	DirAccess.rename_absolute(base + "tmp%d" % int(host), base + str(int(host)))

## Whether the other one has said it.
func _noted(what: String) -> bool:
	return FileAccess.file_exists(_base(what) + str(int(not host)))

func _digest() -> Dictionary:
	var doors := {}
	for d: Door in _level.find_children("*", "Door", true, false):
		doors[String(d.name)] = [d.is_open, d.sealed]
	return {items = _level.save_state().items, doors = doors, flags = Game.flags.duplicate(), objective = Game.objective,
		weapons = Game.loadout.weapons.duplicate(), amber = Game.loadout.amber, keys = Game.loadout.keys.duplicate(), foes = Coop.foes.count(),
		checkpoint = Game.checkpoint_id}

func _compare(what: String, looks := 4) -> void:
	var mine := {}
	var theirs: Variant
	# Something may be on its way at the moment of looking.
	for turn in looks:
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
			if turn >= 4:
				_say("%s: the same for both only at look %d" % [what, turn + 1])
			break
	var odd: Array[String] = []
	for k: String in mine:
		if mine[k] is Dictionary:
			for id: Variant in mine[k].merged(theirs[k]):
				if var_to_str(mine[k].get(id)) != var_to_str(theirs[k].get(id)):
					odd.append("%s %s: %s here, %s there" % [k, id, mine[k].get(id), theirs[k].get(id)])
		elif var_to_str(mine[k]) != var_to_str(theirs[k]):
			odd.append("%s: %s here, %s there" % [k, mine[k], theirs[k]])
	if mine.foes != theirs.foes:
		_say("enemies here: %s" % [Coop.foes.roll()])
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

## Look at the other one and tap; again if that missed.
func _clip(tool: LineTool, line: CoopLine) -> bool:
	for i in 4:
		await _look_until(func() -> Vector3: return CoopLine.chest(_pal()), func() -> bool: return tool.target == _pal(), 3.0)
		await _tap_key(KEY_C)
		if await _until(line.strung, 2.0):
			return true
		_say("   the tap missed: in view %s, partner %.1f m off" % [tool.target, _pal().global_position.distance_to(_player.global_position)])
	return false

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
	if _shut_in and is_instance_valid(_shut_in) and not _shut_in.sealed and not _shut_in.done:
		_opened += 1
	_count_dry()
	if helping or not is_instance_valid(_player):       # in the middle of a reload
		return
	if (_player as CoopPlayer).down:
		downs += 1
		downs_in[steps[at_step][0]] = downs_in.get(steps[at_step][0], 0) + 1
		_say("down at %s in '%s', %s" % [_here(), steps[at_step][0], _cause()])
		helping = true
		while (_player as CoopPlayer).down:
			await super()
			if dead:
				await _never
		helping = false
		_say("up again, %s" % _state())
	elif is_instance_valid(_pal()) and _pal().down:
		await _help_up()

## How long this one stood in a fight with nothing left for either gun, and in which steps.
var dry_in := {}
var _dry := false

func _count_dry() -> void:
	var now: bool = is_instance_valid(_player) and _player.alive and Game.in_combat() and Arsenal.spent(Game.loadout)
	var place: String = steps[mini(at_step, steps.size() - 1)][0]
	if now:
		dry_in[place] = dry_in.get(place, 0.0) + 1.0 / 60.0
	if now and not _dry:
		_say("DRY in '%s', lance %d, %s" % [place, Game.loadout.loaded.get(&"arc_lance", 0), _state()])
	_dry = now

func _note_blow(amount: float, _angle: float, hit: Hit) -> void:
	var by: Variant = hit.source.get(&"id") if is_instance_valid(hit.source) else null
	_blows.append([clock, amount, "%s/%s" % [by, hit.kind] if by else String(hit.kind)])

## Who did it in the last ten seconds, and how much company there was.
func _cause() -> String:
	var by := {}
	for blow in _blows:
		if clock - blow[0] < 10.0:
			by[blow[2]] = by.get(blow[2], 0) + roundi(blow[1])
	var text := "last blow %s; in 10 s %s" % [_blows.back()[2] if _blows else "none", by]
	if is_instance_valid(_pal()):
		text += "; partner %.0f m off%s; close by %d, by the partner %d" % [_pal().global_position.distance_to(_player.global_position),
			" and down" if _pal().down else "", _foes_near(_player), _foes_near(_pal())]
	return text

func _foes_near(who: Node3D) -> int:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool:
		return e.alive and e.global_position.distance_to(who.global_position) < 10.0).size()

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
		Game.set_flag(CoopTools.HAVE_LINE)
		for id: String in FOUGHT:
			var zone := _find(id) as EncounterZone
			if zone and FOUGHT[id] <= at:
				# As after a reload: whoever lived there is gone too.
				zone.load_state(true)
				if zone.flag_on_complete:
					Game.set_flag(zone.flag_on_complete)
		for i in at:
			if steps[i][1] == "puzzle":
				Game.set_flag(StringName("puzzle_" + (_find(steps[i][3]) as PuzzleRoom).id))
		if at > 17:
			(_level.get_node(^"Play/PairTunnel") as PairTunnel).release.take(true, true)
		if at > 18:
			# Nobody throws that breaker with the main still flooded.
			(_level.get_node(^"Play/PairValves") as PairValves).valves.done = true
			Game.set_flag(PairValves.SOLVED)
		await _jump_in(at)
		# Come back here, with what they have now, and not to the beginning.
		var near: Checkpoint
		var far := INF
		for c: Checkpoint in _level.find_children("Check*", "Checkpoint", true, false):
			var off := (c.global_position - _player.global_position) * Vector3(1, 4, 1)
			# The gallery's is over the gap from where the shaft begins.
			if off.length() < far and not (at < 28 and c.name == &"CheckGallery"):
				far = off.length()
				near = c
		# On the jetty there is none yet: there it is the level's own beginning.
		if at > 3:
			near.activate()
	else:
		for k in range(at - 1, -1, -1):
			if steps[k][1] != "clear" and steps[k][2] != Vector3.INF:
				_player.global_position = steps[k][2] + Vector3(0.8, 0.3, 0)
				break
	if at > 0 and not CoopLine.current:
		# The Line comes from the jetty.
		CoopTools.equip(_level)
	for i in 60:
		await get_tree().physics_frame
	await _until(func() -> bool: return not Story.in_cutscene, 40.0)
	await _meet("landed")
	# A scene on the way has put both somewhere else.
	for k in range(at - 1, -1, -1):
		if steps[k][1] != "clear" and steps[k][2] != Vector3.INF:
			_player.global_position = steps[k][2] + Vector3(0.4 if host else -0.4, 0.3, 0)
			break
	for i in 30:
		await get_tree().physics_frame

# ---- steps that are not the same for two --------------------------------

func _step(s: Array) -> void:
	if s[1] == "leap":
		await _line()
	elif s[0] == "tunnel" and not Game.flag(PairTunnel.SOLVED):
		await _wires()
	elif s[0] == "tunnel breaker" and not Game.flag(PairValves.SOLVED):
		await _plates()
		await _step(s)
	elif s[0] == "stairs one":
		await _window_cleaner()
		await super(s)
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
	if room.id == "boiler":
		await _steam(room, title)
		return
	if _my_turn():
		await _puzzle(room, title)
		return
	await _walk(room.to_global(Vector3(1.0, 0, 2.4)), title, 1.4)

## Into a quiet room on one's own feet; returns this player's hands.
func _come_in(room: PuzzleRoom, title: String) -> Fingers:
	await _walk(room.to_global(Vector3(0, 0, 1.2)), title, 0.8)
	for door: Door in _level.find_children("*", "Door", true, false):
		if not door.is_open and door.global_position.distance_to(room.global_position) < 2.0:
			await _open(door)
	await _straight(room, -1.4, title)
	_hands(false)
	var fingers := Fingers.new()
	add_child(fingers)
	fingers.setup(_player, room.get_child(0), false)
	return fingers

## The steam pipes: one at the wall sees leaks and no numbers, the other at the desk has the lever, the tap and the gauges.
func _steam(room: PuzzleRoom, title: String) -> void:
	var p: BoilerPuzzle = room.get_child(0)
	var desk := p.desk
	var pipes := _my_turn()
	if not _good(desk != null and not desk.whole(), "there is a desk, and the gauges are there"):
		stuck += 1
		return
	if not pipes:
		await _ticks_until(func() -> bool: return _noted("steam room"), 30.0)
	var fingers := await _come_in(room, title)
	if pipes:
		await fingers.walk(room.to_global(Vector3(0, 0, -7.6)))
		_note("steam room")
	else:
		await fingers.walk(room.to_global(Vector3(3.75, 0, -1.25)))
	await _meet("steam places")
	_good(p.flow.legs.is_empty() and p.flow.leaks.is_empty(), "no steam yet")
	if pipes:
		_good(await _ticks_until(func() -> bool: return not p.flow.leaks.is_empty(), 10.0), "it leaks")
		await _lay(p, fingers, BoilerPuzzle.TEMPTING)
		_good(await _ticks_until(func() -> bool: return p.flow.leaks.is_empty() and p.flow.legs.size() > 0, 3.0), "and now it does not")
		_note("steam tight")
		await _meet("steam read once")
		await _lay(p, fingers, BoilerPuzzle.RIGHT)
		_note("steam urn")
		await _meet("steam read twice")
		_good(await _ticks_until(func() -> bool: return p.flow.legs.is_empty(), 4.0), "dark again")
	else:
		await _let_in(desk, "steam tight")
		_good(desk.gauges.door.reading == 4.0 and desk.gauges.oil.reading == 4.0, "the first way: %.0f and %.0f" % [desk.gauges.door.reading, desk.gauges.oil.reading])
		await _meet("steam read once")
		await _let_in(desk, "steam urn")
		_good(desk.gauges.oil.reading == 4.0 and p.flow.shut, "with the urn joined up and its tap shut, the oil still has %.0f" % desk.gauges.oil.reading)
		await _meet("steam read twice")
		_bot._key("use", false)
		await fingers.walk(room.to_global(Vector3(2.5, 0, -1.2)))
		_good(await _press(desk._use.use_point(), func() -> bool: return desk.tap, 0.0), "the tap is open")
		await fingers.walk(room.to_global(Vector3(3.75, 0, -1.25)))
	await _meet("steam tap")
	_good(not p.is_solved, "nothing is right without steam")
	if not pipes:
		_good(await _press_long(desk._handle.use_point(), func() -> bool: return bool(Game.flag(&"puzzle_boiler")), 10.0), "steam, held")
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(&"puzzle_boiler")) and p.is_solved, 12.0), "the shaft door thaws for the %s: %s" % ["one at the pipes" if pipes else "one at the desk", p.flow.out]):
		stuck += 1
	await _meet("steam done")
	# The desk tells the pipes on its next tick.
	_good(await _ticks_until(func() -> bool: return p.flow.out.door == 4.0 and p.flow.out.urn == 2.0 and desk.whole(), 2.0), "and the steam stays on")
	if pipes:
		await _ticks_until(func() -> bool: return _noted("steam out"), 30.0)
	await fingers.walk(room.to_global(Vector3(0, 0, -1.4)))
	fingers.queue_free()
	await _straight(room, 1.2, title)
	await _walk(room.to_global(Vector3(1.4 if pipes else -1.0, 0, 3.0)), title, 1.2)
	_note("steam out")
	_hands(true)

## Hold the lever until the other says so, and long enough to read by.
func _let_in(desk: SteamDesk, until: String) -> void:
	_good(await _press_long(desk._handle.use_point(), func() -> bool: return _noted(until), 150.0), "the lever is held until '%s'" % until)
	var time := 0.0
	while time < 1.0:
		_look(desk._handle.use_point())
		_bot._key("use", true)
		await _tick()
		time += 1.0 / 60.0

## Turn the pipes, by hand, until they lie as drawn.
func _lay(p: BoilerPuzzle, fingers: Fingers, plan: Array) -> void:
	for y in BoilerPuzzle.H:
		for x in BoilerPuzzle.W:
			var tile := p.piece(BoilerPuzzle.tile_name(Vector2i(x, y)))
			if plan[y][x] != " " and BoilerPuzzle.TURNS[BoilerPuzzle.KINDS[y][x]][tile.value] != plan[y][x]:
				await fingers.make([tile, BoilerPuzzle.TURNS[BoilerPuzzle.KINDS[y][x]].find(plan[y][x])], (x + y) % 2 == 1)
	if fingers.trouble:
		_good(false, "%s" % [fingers.trouble])

## With this player's own hands, piece by piece, as the other one hears and sees it.
func _puzzle(room: PuzzleRoom, title: String) -> void:
	if not room.built():
		await super(room, title)
		return
	var puzzle: QuietPuzzle = room.get_child(0)
	var fingers := await _come_in(room, title)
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
	await _meet("jetty edge")
	var line := CoopLine.current
	var tool := LineTool.of(_player)
	var wet := [0]
	for c in jetty.catchers:
		c.caught.connect(func(_p: Player) -> void:
			wet[0] += 1
			_say("in the sea at %s, hanging %s, on the Line %s" % [_here(), tool.hanging, tool.on_line()]))
	if holds:
		_good(await _clip(tool, line), "one tap clips on")
		_press_key(KEY_CTRL, true)
		_good(await _until(func() -> bool: return tool.braced, 2.0), "and one braces")
		await _meet("jetty braced")
		await _meet("jetty over the edge")
		_press_key(KEY_W, true)
		_good(await _ticks_until(func() -> bool: return _pal().global_position.y < -1.75, 12.0), "the other is let down to %.2f" % _pal().global_position.y)
		_press_key(KEY_W, false)
		await _meet("jetty released")
		_press_key(KEY_S, true)
		_good(await _ticks_until(func() -> bool: return _pal().motor.on_ground and _pal().global_position.y > -0.3, 20.0), "and hauled up again to %.2f" % _pal().global_position.y)
		_press_key(KEY_S, false)
		_press_key(KEY_CTRL, false)
	else:
		await _meet("jetty braced")
		await _look_until(func() -> Vector3: return Vector3(2.7, 1.4, 60), func() -> bool: return false, 0.6)
		_bot._key("forward", true)
		_good(await _ticks_until(func() -> bool: return tool.hanging, 5.0), "the other steps off and hangs")
		_bot._key("forward", false)
		await _meet("jetty over the edge")
		var point := jetty.release.use.use_point()
		_good(await _press_long(point, func() -> bool: return jetty.release.on, 25.0), "the release is in reach, from %s" % _here())
		_bot.release_all()
		await _meet("jetty released")
		var time := 0.0
		while time < 20.0 and not (_player.is_on_floor() and _player.global_position.y > -0.3):
			_look(Vector3(_player.global_position.x, 1.5, 76))
			_bot._key("forward", true)
			await _tick()
			time += 1.0 / 60.0
		_bot.release_all()
		_good(wet[0] == 0, "they were hauled up, not fished out: %s" % _here())
	await _meet("jetty up")
	_good(await _until(jetty.span.is_open, 10.0), "the span is down")
	if holds:
		await _look_until(func() -> Vector3: return _player.global_position + Vector3(3, 9, 6), func() -> bool: return tool.target == null, 2.0)
		await _tap_key(KEY_C)
		_good(await _until(func() -> bool: return not line.strung(), 3.0), "the Line is put away")
	await _meet("jetty unclipped")
	_hands(true)
	await _leap(Vector3(1.4 if holds else 2.8, 0, 71.6), Vector3(1.4 if holds else 2.8, 0, 65), "the step")
	await _walk(Vector3(2, 0, 57), "the shore half")

## The flooded tunnel: one at the socket keeps the Line tight, the other wades from shutter to shutter; then they change over.
func _wires() -> void:
	if _player.global_position.y > -1.0:
		# Back in the canteen after a fall. The way on foot knows nothing of the bolted hatch in the safe room.
		await _step(steps[16])
	var room: PairTunnel = _level.get_node(^"Play/PairTunnel")
	var first := _my_turn()
	var shorts := [0]
	var line := CoopLine.current
	line.shorted.connect(func(_at: Vector3) -> void: shorts[0] += 1)
	_good(is_instance_valid(room.hatch) and room.shutters.all(func(s: LiveShutter) -> bool: return s.t < 0.05), "the shutters are dead and the hatch is bolted")
	await _walk(Vector3(-1.5, -4, -24.6) if first else Vector3(-3.0, -4, -25.6), "the socket", 0.5)
	_hands(false)
	await _meet("tunnel clip")
	var tool := LineTool.of(_player)
	if first:
		_good(await _clip(tool, line), "clipped on")
		await _plug(room.sockets[0])
	await _meet("tunnel plugged")
	if first:
		await _mind_slack("tunnel through")
		_good(await _until(func() -> bool: return room.sockets[1].user == 1 - Pair.slot_of(_player), 2.0), "the other is plugged in at the second socket")
		await _tap_key(KEY_SPACE)
		_good(await _until(func() -> bool: return room.sockets[0].user < 0, 2.0), "and this one lets go of the first")
		await _wade([Vector3(5.6, -5.9, -29.6), Vector3(8.0, -6.5, -34.6), Vector3(6.9, -6.6, -40.0), Vector3(4.2, -6.6, -43.4), Vector3(1.0, -6.5, -46.6), room.place(2, Vector3(0.8, 0.1, -1.2)).origin])
		_hands(false)
		_good(await _press(room.release.use.use_point(), func() -> bool: return room.release.on, room.release.hold_time), "the release is in reach, from %s" % _here())
		_note("tunnel released")
	else:
		await _wade([Vector3(5.6, -5.9, -29.6), Vector3(8.0, -6.5, -34.6), Vector3(6.9, -6.6, -40.0), room.place(1, Vector3(0.8, 0.1, -1.2)).origin])
		await _plug(room.sockets[1])
		_note("tunnel through")
		await _mind_slack("tunnel released")
		await _tap_key(KEY_SPACE)
	_good(await _until(func() -> bool: return bool(Game.flag(PairTunnel.SOLVED)), 3.0), "the shutters are open for good; the Line touched the water %d times" % shorts[0])
	await _look_until(func() -> Vector3: return _player.global_position + Vector3(0, 9, 1), func() -> bool: return tool.target == null, 1.0)
	if first and line.strung():
		await _tap_key(KEY_C)
	_good(await _until(func() -> bool: return not line.strung(), 3.0), "the Line is put away")
	_hands(true)
	_good(await _until(func() -> bool: return room.shutters.all(func(s: LiveShutter) -> bool: return s.t > 0.95), 6.0), "all three stay up")
	await _clear(Vector3(-2.6, -5.9, -48.7), _find("TunnelFight"), "tunnel")
	_good(not is_instance_valid(room.hatch), "the hatch is open")

## The valve room: one has wheels and today's crest, the other the cards; each knows only what its own machine shows there.
func _plates() -> void:
	var room: PairValves = _level.get_node(^"Play/PairValves")
	var v := room.valves
	var south := _my_turn()
	_good(not room.breaker.ready_to_use(), "the breaker is locked")
	await _walk(Vector3(-10, -4, -50), "the valve room", 0.5)
	if south:
		await _walk(Vector3(-10, -4, -46.4), "through the glass wall", 0.4)
		await _walk(Vector3(-13, -4, -46.2), "the wheels", 0.5)
	else:
		await _walk(Vector3(-13.6, -4, -50.4), "the cards", 0.5)
	_hands(false)
	if not _good(await _ticks_until(func() -> bool: return v.sealed, 8.0), "the glass door shuts behind them, from %s" % _here()):
		stuck += 1
		return
	_shut_in = v
	_opened = 0
	await _meet("valves shut in")
	# As near as one gets to read them: that is still in here
	if south:
		await _nose_to(-13.6, 1.0, "the crest")
	else:
		for x: float in [-15.3, -14.0, -12.7]:
			await _nose_to(x, -1.0, "a card")
		_good(absf(_player.global_position.z - PairValves.WALL) < 0.7, "with the nose to the card: %.2f m from the middle of the wall" % absf(_player.global_position.z - PairValves.WALL))
	# "Mine has a fish on it."
	var crest: int = await _swap("valves crest", v._today if south else -1)
	var open_these := []
	for spokes in range(3, 8):
		if not south and v._cards[crest] >> v._spokes.find(spokes) & 1:
			open_these.append(spokes)
	# "Then open the ones with three, five and six."
	var told: Array = await _swap("valves spokes", open_these)
	if south:
		for i in ValveSet.WHEELS:
			if v._spokes[i] in told:
				var wheel := v._wheels[i]
				await _walk(Vector3(wheel.global_position.x, -4, -45.9), "wheel %d" % i, 0.8)
				_hands(false)
				_good(await _press(wheel.use_point(), func() -> bool: return v.open_ >> i & 1 == 1, wheel.hold_time), "wheel %d with %d spokes turns, from %s" % [i, v._spokes[i], _here()])
	_good(await _ticks_until(func() -> bool: return v.is_routed, 40.0), "the right wheels are open")
	if south:
		await _nose_to(-15.1, 1.0, "the needle")
	else:
		await _walk(Vector3(-18.2, -4, -50.0), "the main valve", 0.4)
		_hands(false)
		for i in 12:
			if v.done:
				break
			var h: Handle = v._turns[0] if v.main < v._band else v._turns[1]
			if absf(v.main - v._band) > 0.03:
				await _look_until(h.use_point, func() -> bool: return _player.interact.target == h, 2.0)
				var was := v.main
				_good(await _press_long(h.use_point(), func() -> bool: return absf(v.main - v._band) < 0.02, 10.0), "%s: %.2f to %.2f of %.2f, from %s, in view %s, %s" % [h.name, was, v.main, v._band, _here(), _player.interact.target, _button(h)])
			_bot._key("use", false)
			for k in 100:
				await _tick()
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(PairValves.SOLVED)), 40.0), "the main has settled, at %.2f" % v.main)
	_shut_in = null
	_good(_opened == 0, "the glass door stayed shut all the while: %d ticks open" % _opened)
	_good(await _ticks_until(func() -> bool: return room.door.t >= 1.0 and v.water < 0.1, 10.0), "the glass door is open and the water gone")
	_good(room.breaker.ready_to_use(), "the breaker is free")
	_hands(true)

## The valve room that is not to open meanwhile, and for how many ticks it did.
var _shut_in: ValveSet
var _opened := 0

## Up against the glass wall, on this side of it (-1 the cards', 1 the wheels'), until it goes no farther.
func _nose_to(x: float, side: float, title: String) -> void:
	await _walk(Vector3(x, -4, PairValves.WALL + side * 1.6), title, 0.4)
	_hands(false)
	var time := 0.0
	while time < 1.6:
		_look(Vector3(x, -2.3, PairValves.WALL))
		_bot._key("forward", time > 0.3)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	_say("   at %s: %.2f m from the middle of the wall" % [title, absf(_player.global_position.z - PairValves.WALL)])

## The upper shaft: one is the winch and calls nothing, the other is the jib and says how high.
func _window_cleaner() -> void:
	var room: PairShaft = _level.get_node(^"Play/PairShaft")
	var line := CoopLine.current
	var tool := LineTool.of(_player)
	var above := _my_turn()
	_good(not room.cradle.wanted, "the cradle is down")
	await _walk(Vector3(-0.6, 0, -65.0) if above else Vector3(0.4, 0, -65.0), "the lip", 0.4)
	_hands(false)
	await _meet("shaft lip")
	if above:
		if not _good(await _clip(tool, line), "clipped on at the lip"):
			stuck += 1
		_press_key(KEY_CTRL, true)
		await _meet("shaft firm")
		await _meet("shaft hanging")
	else:
		await _meet("shaft firm")
		await _off_the_edge(tool, Vector3(0.4, 0, -70))
		await _meet("shaft hanging")
	for i in room.latches.size():
		var l := room.latches[i]
		if above:
			await _reel_to(l.position.y - 1.25)
			_note("shaft height%d" % i)
			_good(await _ticks_until(func() -> bool: return l.on, 60.0), "latch %d is thrown" % (i + 1))
		else:
			await _ticks_until(func() -> bool: return _noted("shaft height%d" % i), 30.0)
			_good(await _swing_to(l.use.use_point(), func() -> bool: return l.on, 45.0), "latch %d is in reach, last from %s" % [i + 1, _here()])
		await _meet("shaft latch%d" % i)
	# Up again, and over to the cradle
	if above:
		await _reel_to(-4.5)
	await _meet("shaft up")
	_good(await _ticks_until(func() -> bool: return room.cradle.is_open(), 12.0), "the cradle is up")
	var on_deck := func(p: Node3D) -> bool: return p.global_position.z < room.HI.z + 0.2 and p.global_position.x < room.HI.x + 0.3 and absf(p.global_position.y - room.HI.y) < 0.4
	if above:
		_good(await _ticks_until(func() -> bool: return on_deck.call(_pal()) and _noted("shaft landed"), 60.0), "the other is on the cradle, at %s" % _pal().global_position.snapped(Vector3.ONE * 0.1))
		_press_key(KEY_CTRL, false)
		await _meet("shaft loose")
		await _straight_to(Vector3(-1.4, 0, -65.2))
		await _meet("shaft firm there")
		_look(Vector3(-2.4, 1.4, -71))
		_bot._key("forward", true)
		_good(await _ticks_until(func() -> bool: return tool.hanging or on_deck.call(_player), 5.0), "steps into nothing: hanging %s, %s" % [tool.hanging, _here()])
		await _meet("shaft below")
		var time := 0.0
		while time < 25.0 and not (_player.is_on_floor() and on_deck.call(_player)):
			_look(Vector3(-2.4, -3.0, -74))
			_bot._key("forward", true)
			await _tick()
			time += 1.0 / 60.0
		_bot.release_all()
		_good(on_deck.call(_player), "and so is this one, hauled up: %s" % _here())
		await _meet("shaft both")
	else:
		var swung := 0
		while swung < 5 and not (on_deck.call(_player) and _player.is_on_floor()):
			swung += 1
			_say("   swing %d from %s" % [swung, _here()])
			await _swing_over(func() -> bool: return _player.global_position.z < room.HI.z + 1.2 and _player.velocity.z < -1.5 and _player.global_position.x < room.HI.x, func() -> bool: return on_deck.call(_player) and _player.is_on_floor(), 16.0)
		_good(on_deck.call(_player), "swung on to the cradle in %d goes: %s" % [swung, _here()])
		_note("shaft landed")
		await _meet("shaft loose")
		await _straight_to(Vector3(-2.4, -4, -70.6))
		_good(not room.way_up.down, "no ladder yet, with one still above")
		# The jump let go of the Line.
		_good(line.strung() or await _clip(tool, line), "clipped on again from the cradle")
		_press_key(KEY_CTRL, true)
		_good(await _ticks_until(func() -> bool: return tool.braced, 2.0), "and braces there")
		await _meet("shaft firm there")
		await _meet("shaft below")
		_press_key(KEY_S, true)
		_good(await _ticks_until(func() -> bool: return on_deck.call(_pal()) and _pal().motor.on_ground, 25.0), "hauled the other up to %s" % _pal().global_position.snapped(Vector3.ONE * 0.1))
		_press_key(KEY_S, false)
		_press_key(KEY_CTRL, false)
		await _meet("shaft both")
	if above and line.strung():
		await _look_until(func() -> Vector3: return _player.global_position + Vector3(3, 9, -3), func() -> bool: return tool.target == null, 1.5)
		await _tap_key(KEY_C)
	_good(await _until(func() -> bool: return not line.strung(), 3.0), "the Line is put away")
	await _up_again(room, above)
	await _straight_to(Vector3(-4.4 if above else -3.4, -4, -73.0))
	await _straight_to(Vector3(-7.4 if above else -6.4, -4, -73.0))
	await _straight_to(Vector3(-9.6 if above else -8.8, -4, -72.8))
	_hands(true)

## Back to where they came from, both of them, and down once more.
func _up_again(room: PairShaft, first: bool) -> void:
	_good(await _ticks_until(func() -> bool: return is_instance_valid(room.way_up.ladder), 8.0), "the ladder comes down once both are below")
	await _meet("shaft ladder")
	if not room.way_up.ladder:
		stuck += 1
		return
	var foot := Vector3(ShaftLadder.X, -4, -67.4)
	for up: bool in [true, false]:
		var way := "up" if up else "down"
		if not first:
			await _until(func() -> bool: return _noted("shaft %s" % way), 40.0)
		var aside := -1.6 if first else 0.7
		if up:
			await _straight_to(Vector3(ShaftLadder.X, -4, -69.6))
			await _straight_to(foot)
			await _climb(room.way_up.ladder, func() -> bool: return _player.global_position.y > -0.1 and _player.is_on_floor(), "the ladder up", Vector3(ShaftLadder.X, 0, -64.6), false)
		else:
			await _straight_to(Vector3(ShaftLadder.X, 0, -65.2))
			await _climb(room.way_up.ladder, func() -> bool: return _player.global_position.y < -3.5 and _player.motor.mode != PlayerMotor.Mode.LADDER and _player.is_on_floor(), "the ladder down", foot, true)
			await _straight_to(Vector3(ShaftLadder.X, -4, -69.6))
		await _straight_to(Vector3(ShaftLadder.X + aside, 0 if up else -4, -63.4 if up else -70.6))
		_good(absf(_player.global_position.y - (0.0 if up else -4.0)) < 0.3, "%s the ladder: %s" % [way, _here()])
		_note("shaft %s" % way)
		await _meet("shaft both %s" % way)
	_hands(false)

func _off_the_edge(tool: LineTool, toward: Vector3) -> void:
	await _look_until(func() -> Vector3: return toward + Vector3.UP * 1.4, func() -> bool: return false, 0.5)
	_bot._key("forward", true)
	_good(await _ticks_until(func() -> bool: return tool.hanging, 5.0), "stepped off and hangs, at %s" % _here())
	_bot._key("forward", false)

## The winch: until the other one's feet are at this height.
func _reel_to(y: float) -> void:
	var time := 0.0
	while time < 20.0:
		var off := _pal().global_position.y - y
		if absf(off) < 0.12:
			break
		_hold_key(KEY_W, off > 0.0)
		_hold_key(KEY_S, off < 0.0)
		await _tick()
		time += 1.0 / 60.0
	_hold_key(KEY_W, false)
	_hold_key(KEY_S, false)

## The jib: lean the way it swings, along the way to the thing, and take hold when it is near.
func _swing_to(point: Vector3, done: Callable, longest: float) -> bool:
	var time := 0.0
	while not done.call():
		if time > longest:
			_bot.release_all()
			return false
		_look(point)
		var to := point - _player.view.aim_origin()
		var flat := Vector3(to.x, 0, to.z).normalized()
		var v := _player.velocity.dot(flat)
		_bot._key("forward", v > -0.05 or to.length() < 1.6)
		_bot._key("back", v <= -0.05 and to.length() >= 1.6)
		var thing := _player.interact.target
		_bot._key("use", is_instance_valid(thing) and (thing.use_point() as Vector3).distance_to(point) < 0.6)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	return true

## Swing along -Z until it is the moment, and jump.
func _swing_over(now: Callable, done: Callable, longest: float) -> void:
	var time := 0.0
	while time < longest and not done.call():
		_look(_player.global_position + Vector3(0, 1.4, -8))
		var v := _player.velocity.z
		_bot._key("forward", v < 0.05)
		_bot._key("back", v >= 0.05)
		if now.call():
			_say("   jumps at %s, %.1f m/s" % [_here(), _player.velocity.length()])
			_bot._key("back", false)
			_bot._key("forward", true)
			_bot._key("jump", true)
			for i in 6:
				await _tick()
			_bot._key("jump", false)
			for i in 90:
				await _tick()
				time += 1.0 / 60.0
				if done.call():
					break
			_say("   and is at %s" % _here())
			break
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()

## Where the way finder knows no way: straight there.
func _straight_to(to: Vector3) -> void:
	_hands(false)
	var time := 0.0
	while time < 8.0 and Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z).length() > 0.35:
		_look(Vector3(to.x, _player.global_position.y + 1.5, to.z) + (to - _player.global_position) * Vector3(0.3, 0, 0.3))
		_bot._key("forward", time > 0.5)
		await _tick()
		time += 1.0 / 60.0
	_bot._key("forward", false)
	if time >= 8.0:
		_help(to, "straight on")

## Nothing tells the way finder of the glass wall in the valve room: between its two halves lies the glass door.
func _walk(goal: Vector3, title: String, within := REACH) -> void:
	var here := _player.global_position
	if _behind_glass(here) != _behind_glass(goal) and here.y < -2.0 and goal.y < -2.0:
		var south := 1.0 if _behind_glass(goal) else -1.0
		await super(Vector3(-10, -4, PairValves.WALL - south * 1.4), title, 0.4)
		await super(Vector3(-10, -4, PairValves.WALL + south * 1.4), title, 0.4)
	await super(goal, title, within)

func _behind_glass(at: Vector3) -> bool:
	return at.x > PairValves.LO.x and at.x < PairValves.HI.x and at.z > PairValves.WALL and at.z < PairValves.HI.z and at.y < -2.0 and at.y > PairValves.LO.y - 0.5

func _plug(socket: PowerSocket) -> void:
	_hands(false)
	_good(await _press(socket._use.use_point(), func() -> bool: return socket.user == Pair.slot_of(_player), 0.0), "plugged in at %s, from %s" % [socket.name, _here()])

func _wade(way: Array) -> void:
	for at: Vector3 in way:
		var room: PairTunnel = _level.get_node(^"Play/PairTunnel")
		_say("   wading to %s from %s; shutters %s, alive '%s'" % [at.snapped(Vector3.ONE * 0.1), _here(), room.shutters.map(func(x: LiveShutter) -> float: return snappedf(x.t, 0.1)), CoopLine.current.energised()])
		var stuck_was := stuck
		await _walk(at, "wading", 0.7)
		if stuck > stuck_was:
			var l := CoopLine.current
			_say("   Line %.1f out, %.1f used, tripped %.1f, alive '%s', bends %d" % [l.length, l.used, l.tripped, l.energised(), l.path.bends.size()])

## At the socket: enough slack that the walker feels no pull, and too little to touch the water.
func _mind_slack(until: String) -> void:
	var time := 0.0
	while not _noted(until) and time < 150.0:
		var l := CoopLine.current
		var spare := l.length - l.used
		_hold_key(KEY_W, spare < 0.45)
		_hold_key(KEY_S, spare > 0.8)
		if fmod(time, 8.0) < 1.0 / 60.0:
			_say("   Line %.1f out, %.1f used, tripped %.1f, alive '%s', bends %d, partner %s" % [l.length, l.used, l.tripped, l.energised(), l.path.bends.size(), _pal().global_position.snapped(Vector3.ONE * 0.1)])
		await _tick()
		time += 1.0 / 60.0
	_hold_key(KEY_W, false)
	_hold_key(KEY_S, false)

var _held_keys := {}
func _hold_key(code: Key, on: bool) -> void:
	if _held_keys.get(code, false) != on:
		_held_keys[code] = on
		_press_key(code, on)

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
	var course := []
	while time < 8.0:
		if done.call():
			ok = true
			break
		if fmod(time, 1.0) < 1.0 / 60.0:
			course.append("%s yaw %d pitch %d" % [_here(), rad_to_deg(_player.view.yaw), rad_to_deg(_player.view.pitch)])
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
		_say("   the bot steers: %s, wheel open: %s, glide %.2f, aims %.1f, paused %s; every second: %s" % [_bot.is_physics_processing(), _player.arsenal.wheel_open,
			_player.view._glide_at, _player.arsenal.aim_amount, get_tree().paused, course])
	return ok

## Why a thing that is held on to may not be: what the button and the hand know of it.
func _button(h: Handle) -> String:
	var i := _player.interact
	return "armed %s, progress %.2f, down %s, enabled %s, holder %s, hands %d" % [i._armed, i.progress, Input.is_action_pressed(&"interact"), h.enabled, h.holder, h._piece.hands(h.name)]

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
