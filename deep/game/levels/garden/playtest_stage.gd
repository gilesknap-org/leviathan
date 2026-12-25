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
			await _do(r)
		print("STEP   %5.0f s %-16s at %s, cuts closed %d" % [clock, r[0], p.global_position.snapped(Vector3.ONE * 0.1), level.closed()])
	print("WALK   %.0f s, moved by hand %d times, finished %s" % [clock, moved, level.finished])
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
			Game.set_flag(StringName(words[3]))
	elif what.begins_with("stand "):
		bot.active = false
		bot.release_all()
		var flag := StringName(what.substr(6))
		var began := clock
		while clock - began < 25.0 and not Game.flag(flag):
			await step()
		print("       %s: %s after %.0f s on the cushion, Biscuit %.1f m from the other" % [flag, Game.flag(flag), clock - began, level.biscuit.global_position.distance_to(level.mending.pads[1].global_position)])
		if not Game.flag(flag):               # alone: run across while the first is still down
			await _go("the other cushion", level.mending.pads[1].global_position, 8.0)
			await step(240)
			print("       alone, across to the other: %s" % Game.flag(flag))
			Game.set_flag(flag)
	elif what == "puzzle":
		Game.set_flag(&"puzzle_duet")          # the room is another helper's; only its door is tested here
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
		if level.finished or not p.alive:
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
