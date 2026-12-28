extends "res://levels/l3_cisterns/test/pair_tide.gd"
# Two games take the Cisterns together, from the wreck to the last stand, with keys and mouse only.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l3_cisterns/test/pair_dive.gd delay=40 loss=2 most=1800 rooms=choir
#   rooms=choir | stair | threads
#     [+calm][+swap][+seed3][+tries9][+at9][+to5]   stair and threads are for +calm: whoever has a pump or the lamp in hand does not fight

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
	var upto := 99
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
		elif w.begins_with("to"):
			upto = int(w.trim_prefix("to"))
	seed(number * 2 + int(host))
	Settings.volatile = true
	var up: Array = CHOIR
	up = [["up", "do", Vector3(14.5, 17.5, -34.4), {choir = "_by_ear", stair = "_two_locks", threads = "_by_light"}[way]]]
	steps = (START + up + END).slice(0, upto)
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
	# Broken off with +to
	if at_step < START.size() + END.size() - 1 and not _level.finished:
		return
	_note("seen it end")
	await _until(func() -> bool: return _noted("seen it end"), 30.0)

# ---- up ----------------------------------------------------------------

func _by_choir(_s: Array) -> void:
	for s: Array in CHOIR:
		await _walk(s[2], s[0])

## The Listener. The host knocks in the nave for the guest, and the guest in the loft for the host.
func _by_ear(_s: Array) -> void:
	var piece := _find("PairChoir") as PairChoir
	_legs.dead = false
	await _walk(Vector3(36, 3.4, 4), "the choir")
	await _legs._settle()
	await _meet("in the nave")
	if host:
		await _listen(piece, 0, "one up")
		await _through(piece)
		_note("two up")
	else:
		await _through(piece)
		_note("one up")
		await _listen(piece, 1, "two up")
	await _meet("up both")
	await _walk(Vector3(14.5, 17.5, -34.4), "the terrace")

## At the board: send it off by the other gallery's pipe while the partner is on the way, and then knock where they stand.
func _listen(piece: PairChoir, post: int, until: String) -> void:
	await _walk(PairChoir.POSTS[post] + Vector3(0, -1.4, 1.1), "the board", 0.7)
	await _legs._settle()
	_hands(false)
	var time := 0.0
	while not _noted(until) and time < 240.0:
		var there := _pal().global_position.distance_to(piece._curtains[1].global_position) < 4.5
		# Whoever was drawn away from the board by a fight goes back to it
		if _player.global_position.distance_to(PairChoir.POSTS[post] + Vector3(0, -1.4, 1.1)) > 1.6:
			_hands(true)
			await _walk(PairChoir.POSTS[post] + Vector3(0, -1.4, 1.1), "the board", 0.7)
			await _legs._settle()
			_hands(false)
		var id := ("HighThreads" if there else "Low") + str(post)
		var handle: Handle = piece._handles.filter(func(h: Handle) -> bool: return h.name == id)[0]
		await _grip(handle, func() -> bool: return _noted(until) or there != (_pal().global_position.distance_to(piece._curtains[1].global_position) < 4.5), 4.0)
		_bot._key("use", false)
		await _tick()
		time += 1.0 / 60.0
	_good(_noted(until), "until %s" % until)

## Straight there, and a jump wherever that leads no further: on the right the rock before the threads is a high step.
func _hop_to(to: Vector3) -> void:
	var still := 0
	for i in 480:
		var off := (to - _player.global_position) * Vector3(1, 0, 1)
		if off.length() < 0.35:
			break
		still = still + 1 if _player.velocity.slide(Vector3.UP).length() < 0.5 else 0
		_look(_player.global_position + off.normalized() * 3.0 + Vector3.UP * 1.5)
		_bot._key("forward", true)
		_bot._key("jump", still > 12 and still % 30 < 10)
		await _tick()
	_bot.release_all()

func _through(piece: PairChoir) -> void:
	var c := piece._curtains[1]
	for i in 6:
		await _walk(c.to_global(Vector3(0, 0.6, 1.8)), "the threads", 1.2)
		await _legs._settle()
		_hands(false)
		if await _ticks_until(func() -> bool: return c._shape.disabled, 20.0):
			await _hop_to(c.to_global(Vector3(0, 0.6, -2.6)))
			if c.to_local(_player.global_position).z < -1.0:
				break
	_good(c.to_local(_player.global_position).z < -1.0, "through the threads: %s" % _here())

## Where the Light Is Not. One has the lamp and the other climbs past its light; then it comes down again from the mirror.
func _by_light(_s: Array) -> void:
	var piece := _find("PairThreads") as PairThreads
	_legs.dead = false
	if host:
		await _climb_past(piece)
		await _legs._steer(PairThreads.MIRROR + Vector3(0, -1.3, -1.0), 0.7, 8.0)
		_note("one up")
		await _shine(piece, "Mirror", "two up")
	else:
		await _walk(PairThreads.LAMP + Vector3(0.4, -1.4, 1.1), "the lamp", 0.7)
		await _shine(piece, "Lamp", "one up")
		await _climb_past(piece)
		_note("two up")
	await _meet("up both")
	await _walk(Vector3(14.5, 17.5, -30.4), "the terrace")

## The next curtain before whoever climbs is where the light belongs, well over their head.
func _shine(piece: PairThreads, id: String, until: String) -> void:
	_hands(false)
	var handle := piece._lamp_handle if id == "Lamp" else piece._mirror_handle
	_good(await _grip(handle, func() -> bool: return handle.holder == _player, 6.0), "a hand on the %s: %s" % [id, _button(handle)])
	var time := 0.0
	while not _noted(until) and time < 240.0:
		# Where whoever climbs is now says which it is, also after a fall
		var at := _pal().global_position
		var next := 0
		if at.y > 14.2 and at.z < -15.6:
			next = 3
		elif at.y > 7.8 and at.x > 1.0 or at.y > 11.0:
			next = 2
		elif at.y > 5.0:
			next = 1
		if next < 3:
			_look(piece._curtains[next].to_global(Vector3(0, piece._curtains[next].size.y * 0.8, 0)))
		else:
			_look(PairThreads.IDLE)
		_bot._key("use", true)
		await _tick()
		time += 1.0 / 60.0
	_bot._key("use", false)
	_good(_noted(until), "until %s" % until)

func _climb_past(piece: PairThreads) -> void:
	var mine := "one up" if host else "two up"
	_hands(false)
	var falls := -1
	var i := 0
	await _legs._tick()
	var misses := 0
	while falls < 7 and misses < 9:
		if _player.global_position.y < 1.4 or i == 0:
			falls += 1
			i = 0
			var raft := piece.get_node(^"RaftThreads") as CisternRaft
			await _legs._steer(raft.global_position + Vector3(1.0, 0, 2.6), 0.9, 25.0)
			if not await _climbs_to(raft.global_position, raft.global_position.y - 0.3, 10.0):
				continue
		if i in [3, 8, 16]:
			var curtain := piece._curtains[[3, 8, 16].find(i)]
			await _ticks_until(func() -> bool: return curtain._shape.disabled and curtain._drawn > 0.95, 40.0)
		var step := i if i < 3 else i - 1 if i > 3 and i < 11 else i - 2 if i > 11 and i < 19 else -1
		if step >= 0:
			# What the light has swept away one waits for
			await _ticks_until(func() -> bool: return piece._steps[step]._knit > 0.95 and piece._steps[step]._fear < 0.05, 15.0)
		var land := _land(piece, i)
		if not await _hop(land):
			misses += 1
			_say("   missed step %d at %s, now %s; light %s %s, on %x, gone %x, open %x, hands %d" % [i, land.snappedf(0.1), _here(), piece.aim.snappedf(0.1), piece.glance.snappedf(0.1), piece.hot, piece.gone, piece.open, piece.hands("Lamp")])
			if _player.global_position.y > 1.4:
				# Still on something: from where one is
				i = _nearest_step(piece)
			else:
				i = 0
				continue
		i += 1
		if i > PairThreads.STEPS.size() + 2:
			break
	_good(_player.global_position.y > 16.8, "%s, %d falls: %s" % [mine, falls, _here()])
	await _legs._settle()

## Three steps, the first column, seven steps, the second, seven, and the lip.
func _land(piece: PairThreads, i: int) -> Vector3:
	if i < 3:
		return piece._steps[i].home
	if i == 3:
		return Vector3(-7.6, 5.2, -13.4)
	if i < 11:
		return piece._steps[i - 1].home
	if i == 11:
		return Vector3(9.4, 10.4, -10)
	if i < 19:
		return piece._steps[i - 2].home
	return Vector3(6.9, 17.6, -18.9)

func _nearest_step(piece: PairThreads) -> int:
	for i in range(19, -1, -1):
		var off := _land(piece, i) - _player.global_position
		if absf(off.y) < 0.7 and Vector2(off.x, off.z).length() < (2.6 if i in [3, 11] else 1.3):
			return i
	return -1

## From where one stands to there: a run, a jump at the edge, and the feet on it.
func _hop(land: Vector3) -> bool:
	var time := 0.0
	var from := _player.global_position
	var flown := false
	while time < 5.0:
		var off := (land - _player.global_position) * Vector3(1, 0, 1)
		_look(Vector3(land.x, _player.view.aim_origin().y - 0.4 * off.length() - 0.2, land.z))
		var floor_ := _player.is_on_floor()
		if floor_ and off.length() < 0.55 and absf(_player.global_position.y - land.y) < 0.9:
			_bot.release_all()
			await _tick()
			return true
		if _player.global_position.y < minf(from.y, land.y) - 2.0:
			break
		var want := off - _player.velocity * Vector3(1, 0, 1) * 0.16
		var ahead := want.dot(_player.view.forward().slide(Vector3.UP).normalized())
		_bot._key("forward", ahead > 0.12)
		_bot._key("back", ahead < -0.25)
		var gone := ((_player.global_position - from) * Vector3(1, 0, 1)).length()
		if floor_ and off.length() > 1.0 and (gone > 0.45 or off.length() < 1.9) or flown and land.y > _player.global_position.y + 0.1:
			_bot._key("jump", true)
			flown = true
		else:
			_bot._key("jump", false)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	await _ticks_until(func() -> bool: return _player.is_on_floor() or _player.motor.wading > 0.3, 3.0)
	return false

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
	await _legs._look_out(s[2] + Vector3(1.0 if host else -1.0, 0, 2.0), s[0])
	var time := 0.0
	while not _level.finished and time < 240.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		_bot.set_physics_process(not Story.in_cutscene and _player.controlled)
		_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else (_nearest_foe(s[2]) if stand.stand.running else s[2])
	_good(_level.finished, "the chapter ends for this one after %.0f s" % time)
