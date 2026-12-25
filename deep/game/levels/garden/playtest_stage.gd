extends Node
# The tests behind playtest.gd. `walk` goes from the start to the exit through real input, using what must be used; `falls` drops the
# player off every open edge of the hollow and the meadow and asks whether there is a way back up on foot.

const SCENE := "res://levels/garden/garden.tscn"
## Name, where to walk, and what to do there.
const ROUTE := [
	["the edge", Vector3(0, 0, -14), ""],
	["the lip", Vector3(-3, 0.6, -44), ""],
	["the first flower", Vector3(27.4, -5.7, -58.2), "turn DishA 1"],
	["the second flower", Vector3(28.4, -5.7, -64.2), "turn DishB 2 garden_light"],
	["the cushion", Vector3(28.2, -5.7, -72.2), "stand garden_water"],
	["the duet's door", Vector3(-34.0, -6, -74), "puzzle"],
	["the gate", Vector3(0, -6, -100), "wait gate"],
	["the near shelf", Vector3(0, -4, -134), ""],
	["the ride", Vector3(0, -4, -217), "ride"],
	["the rope", Vector3(-7, -4, -246), ""],
	["the last glade", Vector3(2, -5, -287), "fight"],
	["the exit", Vector3(2, -5, -314), "finished"],
]
var level: Level
var p: Player
var bot: Bot
var clock := 0.0
var moved := 0
var options := {}
## Checkpoints reached so far, and whether one waits to be loaded again (walk reload=1).
var saves: Array[String] = []
var pending := false

class Walker extends Bot:
	func _way() -> Vector3:
		_path_wait -= get_physics_process_delta_time()
		if _path_wait <= 0.0:
			_path_wait = 0.4
			var query := NavigationPathQueryParameters3D.new()
			query.map = player.get_world_3d().navigation_map
			query.start_position = player.global_position
			query.target_position = goal
			query.path_search_max_polygons = 0
			query.navigation_layers = 5
			var result := NavigationPathQueryResult3D.new()
			NavigationServer3D.query_path(query, result)
			_path = result.path
		while _path.size() > 1 and _path[0].distance_to(player.global_position) < 1.0:
			_path.remove_at(0)
		return (_path[0] - player.global_position) * Vector3(1, 0, 1) if _path else Vector3.ZERO

func run(names: PackedStringArray) -> void:
	Settings.volatile = true
	Game.checkpoint_reached.connect(func() -> void:
		saves.append(Game.checkpoint_id)
		pending = options.has("reload"))
	SaveFile.path = "user://garden_playtest.json"
	for word in names:
		if word.contains("="):
			options[word.get_slice("=", 0)] = word.get_slice("=", 1)
	for id in names:
		if id.contains("="):
			continue
		SaveFile.erase()
		Game.flags = {}
		Game.checkpoint_id = ""
		Game.level_states = {}
		Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun", "breacher"], loaded = {rivet_gun = 12, breacher = 2}, reserve = {rivets = 60, shells = 16}, injectors = 3})
		level = load(SCENE).instantiate()
		add_child(level)
		await step(8)
		p = level.player
		print("== ", id)
		await call(id)
		level.queue_free()
		await get_tree().process_frame

func step(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame
		clock += 1.0 / Engine.physics_ticks_per_second

## As leaving and choosing Continue would: only what is in the file comes back.
func _reload(r: Array) -> void:
	pending = false
	bot.active = false
	bot.release_all()
	for id: String in keys.keys():
		key(id, false)
	while Story.in_cutscene:
		await step()
	var was := _facts()
	level.queue_free()
	await level.tree_exited
	await get_tree().process_frame
	Game.flags = {}
	Game.level_states = {}
	Game.checkpoint_id = ""
	Game.loadout = Loadout.new()
	Game.restore(SaveFile.read())
	level = load(SCENE).instantiate()
	add_child(level)
	await step(90)
	p = level.player
	p.invulnerable = true
	bot.player = p
	bot._known.clear()
	bot._target = null
	var now := _facts()
	var mark := level._start_transform().origin
	var bad: Array[String] = []
	for k: String in was:
		if was[k] != now[k] and not (k == "objective" and was[k] in ["", level.first_objective]):      # a place may say it on arrival
			bad.append("%s was %s, is %s" % [k, was[k], now[k]])
	if p.global_position.distance_to(mark) > 1.0 or not p.is_on_floor():
		bad.append("player at %s, floor %s, mark %s" % [p.global_position, p.is_on_floor(), mark])
	if not level.biscuit or level.biscuit.global_position.distance_to(p.global_position) > 8.0 or not level.biscuit.is_on_floor():
		bad.append("Biscuit at %s" % level.biscuit.global_position)
	if not Game.loadout.has_weapon(&"rivet_gun"):
		bad.append("no weapons")
	print("%s  loaded at %s, %s, on the way to %s: %s" % ["FAULT" if bad else "ok   ", Game.checkpoint_id, p.global_position.snapped(Vector3.ONE * 0.1), r[0], "; ".join(bad) if bad else str(now)])

## What must be the same after loading.
func _facts() -> Dictionary:
	var s: GardenStrider = level.strider
	var gate: FeverValve = level.find_child("Gate", true, false)
	var guard: EncounterZone = level.find_child("Defend", true, false)
	var duet := level.find_child("Puzzle_duet", true, false).get_child(0) as QuietPuzzle
	return {closed = level.closed(), whole = bool(Game.flag(&"garden_whole")), gate = gate.passable(), far = s.at_far, strider = s.global_position.snapped(Vector3(4, 4, 4)), won = guard.done,
		paper = bool(Game.flag(&"garden_open")), duet = duet.is_solved, seen = bool(Game.flag(&"garden_seen")), objective = Game.objective,
		dishes = [level.mending.first.value, level.mending.second.value], water = level.mending.pressed[0] > 0.9 and level.mending.pressed[1] > 0.9}

func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()

## Keys of our own, for when the bot rests.
var keys := {}

func key(id: String, on: bool) -> void:
	if keys.get(id, false) == on:
		return
	keys[id] = on
	var e := InputEventKey.new()
	e.physical_keycode = Bot.KEYS[id]
	e.keycode = Bot.KEYS[id]
	e.pressed = on
	Input.parse_input_event(e)

func walk() -> void:
	p.invulnerable = true
	Story.cutscene_started.connect(func(id: StringName) -> void: print("       %5.0f s cutscene %s" % [clock, id]))
	for z: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		z.started.connect(func() -> void: print("       %5.0f s fight %s" % [clock, z.name]))
		z.completed.connect(func() -> void: print("       %5.0f s won %s" % [clock, z.name]))
	bot = Walker.new()
	bot.setup(p, &"competent", 1)
	add_child(bot)
	var first := int(options.get("from", 0))
	if options.has("alone"):                   # nobody small to help with the water
		level.biscuit.queue_free()
		level.biscuit = null
	for i in ROUTE.size():
		var r: Array = ROUTE[i]
		if i < first:
			for f: Array in [["turn DishB 2 garden_light", &"garden_light"], ["stand garden_water", &"garden_water"], ["puzzle", &"puzzle_duet"]]:
				if r[2] == f[0]:
					Game.set_flag(f[1])
			continue
		if i == first and i:
			put(ROUTE[i - 1][1] + Vector3.UP * 0.3)
			await step(10)
		if r[2] == "ride":
			await _ride(r[1])
		else:
			await _go(r[0], r[1], 100.0 if r[2] != "finished" else 30.0)
			while pending:                         # the way there begins again from the save
				await _reload(r)
				await _go(r[0], r[1], 100.0)
			await _do(r)
		if pending:
			await _reload(r)
			await _go(r[0], r[1], 100.0)
		if i >= int(options.get("to", 99)):
			break
		print("STEP   %5.0f s %-16s at %s, cuts closed %d" % [clock, r[0], p.global_position.snapped(Vector3.ONE * 0.1), level.closed()])
	var missing: Array[String] = []
	for c: Checkpoint in level.find_children("*", "Checkpoint", true, false):
		if not c.used:
			missing.append(c.name)
	print("SAVES  %s, never reached %s" % [saves, missing])
	print("WALK   %.0f s, helped by the script %d times, finished %s" % [clock, moved, level.finished])
	bot.queue_free()

func _do(r: Array) -> void:
	var what: String = r[2]
	if what.begins_with("use "):
		var it: Interactable = level.find_child(what.substr(4), true, false)
		bot.active = false
		bot.release_all()
		var d := it.use_point() - p.eye_position()
		p.view.set_facing(atan2(-d.x, -d.z), asin(d.normalized().y))
		await step(6)
		var before := it.spent
		key("use", true)
		await step(4)
		key("use", false)
		await step(16)
		print("       used %s by hand: %s (%.1f m away)" % [it.name, it.spent and not before, d.length()])
		if not it.spent:
			moved += 1
			it.use(p)
	elif what.begins_with("turn "):
		var words := what.split(" ")
		var it: GardenDish = level.find_child(words[1], true, false)
		bot.active = false
		bot.release_all()
		for n in int(words[2]):
			var was := it.value
			var d := it.use_point() - p.eye_position()
			p.view.set_facing(atan2(-d.x, -d.z), asin(d.normalized().y))
			await step(6)
			key("use", true)
			await step(4)
			key("use", false)
			await step(50)
			print("       turned %s by hand: %s (%.1f m away)" % [it.name, it.value != was, d.length()])
		await step(120)
		if words.size() > 3:
			print("       %s mended by its light: %s" % [words[3], Game.flag(StringName(words[3]))])
			if not Game.flag(StringName(words[3])):
				moved += 1
				Game.set_flag(StringName(words[3]))
	elif what.begins_with("stand "):
		bot.active = false
		bot.release_all()
		var flag := StringName(what.substr(6))
		var began := clock
		while clock - began < 25.0 and not Game.flag(flag):
			await step()
		print("       %s: %s after %.0f s on the cushion, Biscuit %s" % [flag, Game.flag(flag), clock - began, "%.1f m from the other" % level.biscuit.global_position.distance_to(level.mending.pads[1].global_position) if level.biscuit else "away"])
		if not Game.flag(flag):               # alone: run across while the first is still down
			await _go("the other cushion", level.mending.pads[1].global_position, 8.0)
			await step(240)
			print("       alone, across to the other: %s" % Game.flag(flag))
			if not Game.flag(flag):
				moved += 1
				Game.set_flag(flag)
	elif what == "puzzle":
		await _duet()
	elif what == "wait gate":
		var gate: FeverValve = level.find_child("Gate", true, false)
		for i in 60 * 15:
			await step()
			if gate.passable():
				break
		print("       gate open: %s" % gate.passable())
	elif what == "fight":
		for i in 60 * 150:
			await step()
			if Game.flag(&"garden_open"):
				break
		print("       wall opening: %s" % Game.flag(&"garden_open"))
		await step(60 * 6)
	elif what == "finished":
		await step(60)

## Into the room on foot, to the stone in the middle, every flower by the use key, and out again.
func _duet() -> void:
	var room: PuzzleRoom = level.find_child("Puzzle_duet", true, false)
	var duet := room.get_child(0) as QuietPuzzle
	if not room.built() or not duet:
		print("FAULT  the duet's room is a stand-in")
		return
	var stand := room.to_global(Vector3(0, 0, -7.4))
	await _straight(room.to_global(Vector3(0, 0, 0.6)))
	await _straight(stand)
	print("       in the room: %s, %.1f m from the stone, feet %.2f m over the floor, floor %s" % [duet.occupied(), Vector2(p.global_position.x - stand.x, p.global_position.z - stand.z).length(), p.global_position.y - stand.y, p.is_on_floor()])
	var began := clock
	var played := 0
	var missed := 0
	while clock - began < 150.0 and not duet.is_solved:
		var move := duet.next_move()
		if move.is_empty():
			await step(6)
			continue
		var flower: PuzzlePiece = move[0]
		for turn in 2:                         # the point looked at is known once it has been looked near
			var d := (flower.global_position - p.eye_position())
			p.view.set_facing(atan2(-d.x, -d.z), asin(d.normalized().y))
			await step(4)
		var heard := [false]
		var hear := func(_k: PuzzlePiece) -> void: heard[0] = true
		flower.connect(&"pressed", hear)
		key("use", true)
		await step(4)
		key("use", false)
		await step(12)
		flower.disconnect(&"pressed", hear)
		if heard[0]:
			played += 1
		else:
			missed += 1
			print("       %s did not answer, aimed at %s" % [flower.name, duet.aimed])
			if missed > 4:
				break
	print("       duet solved by hand: %s, %d flowers played, %d missed, %.0f s; flag %s, closed %d, whole %s" % [duet.is_solved, played, missed, clock - began, Game.flag(&"puzzle_duet"), level.closed(), Game.flag(&"garden_whole")])
	if not duet.is_solved:
		moved += 1
		duet.solve()
		await step(60 * 90)
	await step(60 * 4)
	await _straight(room.to_global(Vector3(0, 0, -0.5)))
	await _straight(Vector3(-28, -6, -74))
	print("       out again: %s, still inside %s, song cut closed %s" % [p.global_position.snapped(Vector3.ONE * 0.1), duet.occupied(), level.closed()])

## Without a map: straight there on the keys.
func _straight(to: Vector3) -> void:
	bot.active = false
	bot.release_all()
	for i in 60 * 12:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		if d.length() < 0.35:
			break
		p.view.set_facing(atan2(-d.x, -d.z), 0.0)
		key("forward", true)
		await step()
	key("forward", false)
	await step(20)
	var gap := ((to - p.global_position) * Vector3(1, 0, 1)).length()
	if gap > 0.8:
		moved += 1
		print("STUCK  %5.0f s short by %.1f m of %s at %s" % [clock, gap, to.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1)])
		put(to + Vector3.UP * 0.3)
		await step(20)

func _ride(to: Vector3) -> void:
	var s: GardenStrider = level.strider
	var began := clock
	bot.active = false
	bot.release_all()
	for i in 60 * 9:                          # aboard on foot
		var d := (s.global_position - p.global_position) * Vector3(1, 0, 1)
		p.view.set_facing(atan2(-d.x, -d.z), 0.0)
		key("forward", d.length() > 0.8)
		await step()
		if d.length() < 0.8:
			break
	key("forward", false)
	print("       aboard on foot: %s, %s from its middle" % [s.riding(), (p.global_position - s.global_position).snapped(Vector3.ONE * 0.1)])
	if not s.riding():
		moved += 1
		put(s.global_position + Vector3.UP * 0.4)
	var off := 0
	var worst := 0.0
	for i in 60 * 120:
		await step()
		var there := (p.global_position - s.global_position) * Vector3(1, 0, 1)
		worst = maxf(worst, there.length())
		if not s.riding():
			off += 1
		if s.at_far and not s.moving:
			break
	print("       ride %.0f s over %.0f m, off its back for %d ticks, slid %.2f m at most, arrived %s" % [clock - began, s.length(), off, worst, s.at_far and not s.moving])
	for i in 60 * 6:
		var d := (to - p.global_position) * Vector3(1, 0, 1)
		p.view.set_facing(atan2(-d.x, -d.z), 0.0)
		key("forward", d.length() > 1.0)
		await step()
		if d.length() < 1.0:
			break
	key("forward", false)

func _go(id: String, to: Vector3, limit: float) -> void:
	bot.active = true
	bot.goal = to
	var best := INF
	var stuck := 0.0
	var began := clock
	while clock - began < limit:
		await step()
		if level.finished or not p.alive or pending:
			return
		var d := p.global_position.distance_to(to)
		if Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length() < 1.1 and absf(p.global_position.y - to.y) < 2.0:
			bot.goal = Vector3.INF
			return
		if d < best - 0.3:
			best = d
			stuck = 0.0
		elif not level.fighting and not Story.in_cutscene:
			stuck += 1.0 / Engine.physics_ticks_per_second
		if stuck > 14.0:
			break
	moved += 1
	print("STUCK  %5.0f s on the way to %s at %s" % [clock, id, p.global_position.snapped(Vector3.ONE * 0.1)])
	put(to + Vector3.UP * 0.4)
	await step(20)

## Over every edge; then the way back must exist on foot, the player must be unhurt and standing.
func falls() -> void:
	var map := p.get_world_3d().navigation_map
	var home := {hollow = Vector3(1, -4, -129), meadow = Vector3(1, -6, -90)}
	var bad := 0
	for f: Array in [["near shelf ahead", Vector3(0, -3, -138.5), "hollow"], ["near shelf left", Vector3(-13, -3, -134), "hollow"], ["near shelf right", Vector3(13, -3, -134), "hollow"], ["far shelf left", Vector3(-12.5, -3, -217), "hollow"], ["far shelf right", Vector3(12.5, -3, -217), "hollow"],
			["mid ride 1", Vector3(-17, -3, -159), "hollow"], ["mid ride 2", Vector3(0, -3, -174), "hollow"], ["mid ride 3", Vector3(22, -3, -192), "hollow"], ["mid ride 4", Vector3(6, -3, -209), "hollow"], ["lip", Vector3(-1, 1.4, -52), "meadow"], ["pool", Vector3(-24, -4, -90), "meadow"], ["east pool", Vector3(26, -4, -80), "meadow"]]:
		put(f[1])
		var before := p.health
		await step(60 * 5)
		var at := p.global_position
		var query := NavigationPathQueryParameters3D.new()
		query.map = map
		query.start_position = at
		query.target_position = home[f[2]]
		query.navigation_layers = 5
		query.path_search_max_polygons = 0          # the default gives up half way on a map this big
		var found := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(query, found)
		var path := found.path
		var gap: float = path[-1].distance_to(home[f[2]]) if path else INF
		if p.is_on_floor() and gap >= 1.6:          # perhaps only a step the map does not know: try it on foot
			var d: Vector3 = home[f[2]] - at
			p.view.set_facing(atan2(-d.x, -d.z), 0.0)
			key("forward", true)
			await step(60 * 4)
			key("forward", false)
			await step(30)
			query.start_position = p.global_position
			NavigationServer3D.query_path(query, found)
			gap = found.path[-1].distance_to(home[f[2]]) if found.path else INF
			print("       walked on to %s" % p.global_position.snapped(Vector3.ONE * 0.1))
		var ok: bool = p.is_on_floor() and p.health >= before and gap < 1.6
		bad += int(not ok)
		print("%s  %-18s landed %s, floor %s, health %.0f -> %.0f, way back ends %.1f m short at %s" % ["ok   " if ok else "FAULT", f[0], at.snapped(Vector3.ONE * 0.1), p.is_on_floor(), before, p.health, gap, path[-1].snapped(Vector3.ONE * 0.1) if path else Vector3.ZERO])
	print("FALLS  %d faults" % bad)

## The last fight with a player who can die: fights [skill=average] [runs=10] [difficulty=1] [injectors=2] [waves=a;b] [left=1] [seed=0].
func fights() -> void:
	var skill := StringName(options.get("skill", "average"))
	var runs := int(options.get("runs", 10))
	Game.difficulty = int(options.get("difficulty", 1))
	var zone_: EncounterZone = level.find_child("Defend", true, false)
	var mark: Checkpoint = level.find_child("BeforeLast", true, false)
	mark.used = true
	if options.has("waves"):
		zone_.waves = PackedStringArray(String(options.waves).split(";"))
	zone_.next_when_left = int(options.get("left", zone_.next_when_left))
	for f: StringName in [&"garden_seen", &"garden_light", &"garden_water", &"puzzle_duet"]:
		Game.set_flag(f)
	await step(30)
	var wins := 0
	var all := {time = 0.0, taken = 0.0, left = 0.0, used = 0.0}
	var by := {}
	var from := int(options.get("seed", 0))
	for n in range(from, from + runs):
		seed(1000 + n * 77)
		Game.checkpoint_id = mark.save_key()
		Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], current = "rivet_gun", loaded = {rivet_gun = 12, breacher = 2, arc_lance = 100},
			reserve = {rivets = 48, shells = 8}, injectors = int(options.get("injectors", 2)), flares = 1})
		Game.stats = {kills = 0, deaths = 0, shots = 0, hits = 0, damage_taken = 0.0}
		p.remove_from_group(&"player")
		level.hud.queue_free()
		p.queue_free()
		await get_tree().process_frame
		level._spawn_player()
		p = level.player
		level.hud = Hud.new()
		level.add_child(level.hud)
		for c: Dictionary in p.died.get_connections():      # no death screen: the next bot is waiting
			if c.callable.get_object() == level:
				p.died.disconnect(c.callable)
		level.rouse(false)
		Game.flags.erase(&"garden_open")
		zone_.done = false
		zone_.running = false
		zone_.wave = -1
		zone_._pending = 0
		zone_._waiting = false
		await step(10)
		var taken := [0.0]
		var killer := [""]
		p.hurt.connect(func(amount: float, _angle: float, hit: Hit) -> void: taken[0] += amount)
		p.died.connect(func(hit: Hit) -> void: killer[0] = String((hit.source as Enemy).id) if hit.source is Enemy else String(hit.kind))
		bot = Walker.new()
		bot.setup(p, skill, n)
		add_child(bot)
		var began := clock
		var start := -1.0
		while clock - began < 200.0 and p.alive and not zone_.done:
			await step()
			if start < 0.0 and zone_.running:
				start = clock
			var goal := Vector3(2, -5, -287)
			for e: Enemy in zone_._alive:
				if is_instance_valid(e) and e.alive and (goal.z == -287.0 or e.global_position.distance_to(p.global_position) < goal.distance_to(p.global_position)):
					goal = e.global_position
			bot.goal = goal
		if start < 0.0:
			print("FAULT  the fight never began, level finished %s" % level.finished)
			break
		var won := p.alive and zone_.done
		wins += int(won)
		var used: int = int(options.get("injectors", 2)) - Game.loadout.injectors
		all.time += clock - start
		all.taken += taken[0]
		all.used += used
		all.left += p.health if won else 0.0
		if not won:
			by[killer[0] if killer[0] else "time"] = by.get(killer[0] if killer[0] else "time", 0) + 1
		print("       %2d %s %4.0f s, wave %d, took %3.0f, %d injectors, health %3.0f, rivets %d %s" % [n, "won " if won else "DIED", clock - start, zone_.wave + 1, taken[0], used, p.health, Game.loadout.reserve.get(&"rivets", 0), killer[0]])
		bot.queue_free()
		put(mark.spawn_transform().origin)     # or they stroll out through the thin wall, and the level is over
		zone_.done = true                      # stops whoever was still to come
		await step(60 * 3)
		for e: Node in get_tree().get_nodes_in_group(&"enemy"):
			e.queue_free()
		for id: StringName in [&"flare", &"projectile", &"hazard"]:      # nor may the last one's light help the next
			for left: Node in get_tree().get_nodes_in_group(id):
				left.queue_free()
		zone_._alive.clear()
		AttackTokens.clear()
		await step(5)
	print("FIGHTS %s, %s, %s: won %d of %d, %.0f s, took %.0f, %.1f injectors, killed by %s" % [Tuning.NAMES[Game.difficulty], skill, zone_.waves, wins, runs, all.time / runs, all.taken / runs, all.used / runs, by])
