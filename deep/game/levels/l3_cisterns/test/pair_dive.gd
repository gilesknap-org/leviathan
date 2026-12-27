extends "res://levels/l3_cisterns/test/pair_tide.gd"
# Two games take the Cisterns together, from the wreck to the last stand, with keys and mouse only.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l3_cisterns/test/pair_dive.gd delay=40 loss=2 most=1800 rooms=choir
#   rooms=choir | stair | threads | apart (the host by the threads, the guest by the choir)
#     [+calm][+swap][+seed3][+tries9][+at9]   stair and threads are for +calm: whoever hangs on a pump or a ring does not fight

const Swimmer := preload("res://levels/l3_cisterns/test/swimmer.gd")

const START := [
	["the dip", "go", Vector3(-7.6, -0.6, 37.5), ""],
	["the balcony", "go", Vector3(0, 6, 20), ""],
	["the shore", "go", Vector3(17, 2, 8), ""],
	["shore won", "clear", Vector3(17, 2, 8), "ShoreFight"],
]
const CHOIR := [
	["the choir", "go", Vector3(36, 3.4, 4), ""],
	["the low way", "go", Vector3(42, 7.6, -21), ""],
	["the loft", "go", Vector3(34.5, 11, -31), ""],
	["the terrace", "go", Vector3(14.5, 17.5, -34.4), ""],
]
const END := [
	["the camp", "go", Vector3(2.4, 17.9, -44), ""],
	["the rib stair's foot", "go", Vector3(-14.5, 17.8, -25), ""],
	["terrace won", "clear", Vector3(-12, 17.8, -27), "TerraceFight"],
	["the ribs", "go", Vector3(-25.2, 26.5, 12), ""],
	["the gallery", "go", Vector3(-8, 33.2, 26), ""],
	["the laboratory", "go", Vector3(17, 33.4, 26.5), ""],
	["her cards", "do", Vector3.INF, "_her_cards"],
	["her", "do", Vector3(29.0, 33.4, 32.2), "_her"],
	["the fork", "take", Vector3(30.2, 33.4, 32.6), "Fork"],
	["the wall", "do", Vector3(27.2, 33.4, 33.4), "_ring"],
	["the passage", "go", Vector3(20.5, 27.6, 58), ""],
	["the lake", "go", Vector3(5, 23.2, 84), ""],
	["the stand", "do", Vector3(3, 23.2, 90), "_stand"],
]

## The legs of the one-player run, at this one's pace: they wait while somebody is down, and help.
class Legs extends "res://levels/l3_cisterns/test/hands_stage.gd":
	var pair: Node

	var _step_was := -1
	var _quiet_rooms := []
	var _since := 0.0
	var _told := 0.0

	func _tick() -> void:
		await pair._tick()
		clock = pair.clock
		# Weapons stay down in a quiet room: whoever has backed into one in a fight walks out of it again
		for room: QuietPuzzle in _rooms():
			if _player in room._inside and Game.in_combat():
				_swimmer.leaving = 0.6
		if _step_was != pair.at_step:
			_step_was = pair.at_step
			_since = clock
			_told = clock + 60.0
		elif clock > _told:
			_told = clock + 30.0
			_tell_why()
			# They stand in a pit and neither side reaches the other: on with it, as anybody would
			if Game.in_combat() and _player.health > 60.0:
				_swimmer.leaving = 20.0
		# The level makes it when it begins
		if not is_instance_valid(_swim):
			for node in pair._level.find_children("*", "CisternSwim", true, false):
				_swim = node

	func _say(text: String) -> void:
		pair._say(text)

	func _rooms() -> Array:
		if _quiet_rooms.is_empty() or not is_instance_valid(_quiet_rooms[0]):
			_quiet_rooms = pair._level.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is QuietPuzzle)
		return _quiet_rooms

	## So long at one step: who or what keeps them.
	func _tell_why() -> void:
		var lines := []
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive and (e.is_hunting() or e.global_position.distance_to(_player.global_position) < 15.0):
				lines.append("%s of %s hp %d %s at %s, %.0f m, %s" % [e.name, e.get_parent().name, e.health, Enemy.State.keys()[e.state], e.global_position.snappedf(0.1), e.global_position.distance_to(_player.global_position), "seen" if e.senses.visible else "-"])
		_say("   %d s at this step: %s, %s, idle %.0f, waiting %s, leaving %.0f, aims at %s, in combat %s" % [clock - _since, _state(), _player.arsenal.current, _idle, _swimmer.waiting, _swimmer.leaving, _bot._target if is_instance_valid(_bot._target) else null, Game.in_combat()])
		for line: String in lines.slice(0, 8):
			_say("      " + line)

	func _block(what: String) -> void:
		if dead:
			return
		dead = true
		pair.stuck += 1
		pair._good(false, "%s; %s, tide %.1f" % [what, _state(), WorldFx.tide])

	## Off the terrace into the bell: by the choir again, which one can walk alone.
	func _walk(goal: Vector3, title: String, within := REACH) -> void:
		if _fallen_from(goal) and not _climbing:
			await _up_again()
		await super(goal, title, within)

	func _up_again() -> void:
		_climbing = true
		_say("   down in the bell at %s: up by the choir" % _here())
		for s: Array in CHOIR:
			await _walk(s[2], s[0])
		_climbing = false

	func _stair(_upto := 0, _from := 0) -> void:
		await _up_again()

var way := "choir"
var _legs: Legs

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var words := args[2].split("+")
	way = words[0]
	var from := 0
	swapped = int("swap" in words)
	trace = "trace" in words
	calm = "calm" in words
	for w in words:
		if w.begins_with("seed"):
			number = int(w.trim_prefix("seed"))
		elif w.begins_with("tries"):
			most_retries = int(w.trim_prefix("tries"))
		elif w.begins_with("at"):
			from = int(w.trim_prefix("at"))
	seed(number * 2 + int(host))
	Settings.volatile = true
	var up: Array = CHOIR
	if way != "choir":
		up = [["up", "do", Vector3(14.5, 17.5, -34.4), {stair = "_two_locks", threads = "_by_rings", apart = "_by_rings" if host else "_by_choir"}[way]]]
	steps = START + up + END
	patience = 30.0
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		for id: StringName in [&"breacher", &"grapple"]:
			Game.loadout.give_weapon(id)
		Game.loadout.loaded = {rivet_gun = 12, breacher = 2}
		Game.loadout.reserve = {rivets = 48, shells = 8}
		Game.start_level(&"l3_cisterns")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l3_cisterns" and not Story.in_cutscene, 120.0), "both are in the Cisterns"):
		return
	Game.entering.connect(func(_id: StringName) -> void: dead = true)
	Game.checkpoint_reached.connect(func() -> void:
		if Game.checkpoint_id and not reached.has(Game.checkpoint_id):
			reached[Game.checkpoint_id] = at_step
		if is_instance_valid(_player):
			_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	_take_over()
	reached = {"": from}
	at_step = from
	if from > 0:
		if host:
			for i in from:
				if steps[i][1] == "clear":
					(_find(steps[i][3]) as EncounterZone).load_state(true)
				elif steps[i][3] is String and steps[i][3] == "_her_cards":
					Game.set_flag(&"puzzle_cards")
		for k in range(from - 1, -1, -1):
			if steps[k][2] != Vector3.INF:
				_put(steps[k][2] + Vector3(0.4 if host else -0.4, 0.3, 0))
				break
	for i in 60:
		await get_tree().physics_frame
	await _meet("start")
	await _all_steps(99)

func _take_over() -> void:
	super()
	_bot.free()
	_bot = Swimmer.new()
	_bot.setup(_player, &"competent", number * 2 + int(host) + retries * 10)
	add_child(_bot)
	_bot.set_physics_process(false)
	if is_instance_valid(_legs):
		_legs.free()
	_legs = Legs.new()
	_legs.pair = self
	_legs._level = _level
	_legs._player = _player
	_legs._bot = _bot
	_legs._swimmer = _bot
	add_child(_legs)

func _base(what: String) -> String:
	return folder.path_join(("note_%d_%s" % [retries, what]).validate_filename().replace(" ", "_") + ".")

func _walk(goal: Vector3, title: String, within := REACH) -> void:
	_legs.dead = false
	await _legs._walk(goal, title, within)

func _the_end() -> void:
	_note("seen it end")
	await _until(func() -> bool: return _noted("seen it end"), 30.0)

# ---- up ----------------------------------------------------------------

func _by_choir(_s: Array) -> void:
	for s: Array in CHOIR:
		await _walk(s[2], s[0])

func _by_rings(_s: Array) -> void:
	_legs.dead = false
	# One after the other: there is one place to stand at the foot
	if not host and way == "threads":
		await _ticks_until(func() -> bool: return _noted("first up"), 240.0)
	await _legs._threads()
	_note("first up")
	await _walk(Vector3(14.5, 17.5, -34.4), "the terrace")

## The Lock-keepers on foot. The host goes first in the first lock, the guest in the second.
func _two_locks(_s: Array) -> void:
	var locks := _find("PairLocks") as PairLocks
	_legs.dead = false
	await _walk(Vector3(-24, 3.0, 5), "the stair")
	await _walk(Vector3(-27.6, 3.2, 5.4), "its mouth", 1.0)
	await _meet("at the first lock")
	if host:
		await _aboard()
		await _climbs_to(FIRST_LEDGE, 5.2, 30.0)
		_good(_player.global_position.y > 5.2, "the host is up on the ledge: %s" % _here())
		_note("one up")
		await _work(locks, "Ledge", "two up")
	else:
		await _work(locks, "Shore", "one up")
		await _aboard()
		await _climbs_to(FIRST_LEDGE, 5.2, 30.0)
		_good(_player.global_position.y > 5.2, "the guest comes after: %s" % _here())
		_note("two up")
	await _walk(Vector3(-46, 9.8, -5.6), "the second lock", 1.2)
	await _legs._settle()
	await _out_by_landing()
	await _meet("at the second lock")
	if host:
		await _work(locks, "Brink", "one over")
		await _swim_over(locks)
		_note("two over")
	else:
		await _swim_over(locks)
		_note("one over")
		await _work(locks, "Far", "two over")
	await _walk(Vector3(-46.3, 10.8, -22), "beyond it", 1.2)
	await _meet("over both")
	await _walk(Vector3(-15, 17.8, -29), "the terrace")

## Fallen into the second lock in a fight: back to the way in by Vance's landing, by which one gets out at any water.
func _out_by_landing() -> void:
	_hands(false)
	for i in 5:
		if _player.global_position.y > 9.0:
			return
		await _legs._steer(LANDING + Vector3(0.3, -0.9, -2.6), 0.7, 10.0)
		if await _climbs_to(LANDING, 8.1, 12.0):
			await _climbs_to(Vector3(-46.0, 9.6, -6.0), 9.0, 8.0)
	_good(_player.global_position.y > 9.0, "out of the second lock by the landing: %s" % _here())

## Into the water and on to the raft, which lies low, and wait until it has been pumped up.
func _aboard() -> void:
	_hands(false)
	await _legs._steer(Vector3(-32.5, _raft_top(), 5.6), 0.9, 12.0)
	for i in 4:
		if await _climbs_to(Vector3(RAFT.x, 0, RAFT.z), _raft_top() - 0.25, 8.0):
			break
	_good(_player.global_position.distance_to(Vector3(RAFT.x, _raft_top(), RAFT.z)) < 2.0, "aboard: %s, the raft at %.2f" % [_here(), _raft_top()])
	await _straight_to(Vector3(RAFT.x, 0, RAFT.z))
	_note("aboard")
	_good(await _ticks_until(func() -> bool: return _raft_top() > 2.9, 40.0), "and up it goes: %.2f" % _raft_top())

func _swim_over(locks: PairLocks) -> void:
	_hands(false)
	await _ticks_until(func() -> bool: return locks.q < -0.9, 30.0)
	for i in 4:
		await _legs._steer(Vector3(-46, 9.0, -14.0), 0.9, 10.0)
		if await _climbs_to(LAST_LEDGE, 9.7, 12.0):
			break
	_good(_player.global_position.y > 9.7, "over the second lock: %s" % _here())

## To that pump on foot, and at it until the other says so.
func _work(locks: PairLocks, id: String, until: String) -> void:
	var handle: Handle = locks._handles[PairLocks.PUMPS.map(func(p: Array) -> String: return p[0]).find(id)]
	var at := (handle.get_parent() as Node3D).to_global(Vector3(0, 0, 1.0))
	_hands(false)
	var there := false
	for i in 4:
		there = there or await _legs._steer(at, 0.5, 8.0)
	_good(there, "to the pump %s on foot: %s" % [id, _here()])
	if id in ["Shore", "Ledge"]:
		await _ticks_until(func() -> bool: return _noted("aboard"), 60.0)
	_good(await _grip(handle, func() -> bool: return locks.hands(id) > 0 if host else absf(locks.q) > 0.05, 6.0), "%s is pumped: %s" % [id, _button(handle)])
	_good(await _grip(handle, func() -> bool: return _noted(until), 90.0), "until %s" % until)
	_bot._key("use", false)

# ---- the laboratory and the lake ---------------------------------------

func _come_to(room: PuzzleRoom) -> void:
	await _walk(room.to_global(Vector3(0.5 if host else -0.5, 0, 1.8)), "the cards", 0.6)
	_hands(false)

func _her_cards(_s: Array) -> void:
	await _cards()
	var room := _find("Puzzle_cards") as PuzzleRoom
	await _on_foot([Vector3(0, 0, -1.2), Vector3(0, 0, 1.4)], room)
	_hands(true)

func _her(s: Array) -> void:
	await _ticks_until(func() -> bool: return false, 6.0)
	await _walk(s[2], s[0])
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l3_found")) and not Story.in_cutscene, 60.0), "both have seen the scene")

func _ring(s: Array) -> void:
	var strike := _find("Strike") as CisternStrike
	if _my_turn():
		await _walk(s[2], s[0], 1.1)
		_hands(false)
		_good(await _press(strike.use_point(), func() -> bool: return _noted("heard it") or strike._heard, 0.0), "the wall is struck")
		_note("heard it")
	else:
		await _walk(s[2], s[0], 3.0)
		await _ticks_until(func() -> bool: return strike._heard, 20.0)
		_note("heard it")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l3_wall_open")), 40.0), "and opens")
	_hands(true)

func _stand(s: Array) -> void:
	var stand := _find("Finale") as CisternFinale
	await _walk(s[2], s[0], 2.5)
	var time := 0.0
	while not _level.finished and time < 240.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		_bot.set_physics_process(not Story.in_cutscene and _player.controlled)
		_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else (_nearest_foe(s[2]) if stand.stand.running else s[2])
	_good(_level.finished, "the chapter ends for this one after %.0f s" % time)
