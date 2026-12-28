extends "res://tests/balance_stage.gd"
# See balance_pump.gd.

const STAIRS := Vector3(39.35, 0.05, -81.15)
const LONGEST := 300.0

var _wave := -1

func report(opt: Variant) -> void:
	var o := {runs = "20", from = "0", skill = "average,competent", boxes = "1", health = "100", kit = "12+28", injectors = "1", name = "today", without = "", out = "user://pump.jsonl"}
	o.merge(opt, true)
	Settings.volatile = true
	SaveFile.path = "user://balance.json"
	for skill: String in o.skill.split(","):
		for i in int(o.runs):
			var real := Time.get_ticks_msec()
			var row := await pump(o, StringName(skill), int(o.from) + i)
			row.merge({name = o.name, skill = skill, number = int(o.from) + i, real = (Time.get_ticks_msec() - real) * 0.001})
			var file := FileAccess.open(o.out, FileAccess.READ_WRITE if FileAccess.file_exists(o.out) else FileAccess.WRITE)
			file.seek_end()
			file.store_line(JSON.stringify(row))
			file.close()
			print("%s %s %d: %s wave %d  %.0fs  lost %.0f  shots %d hits %d  dry %s  most %d  %s  (%.0fs)" % [o.name, skill, row.number, "win" if row.win else "LOST",
				row.wave + 1, row.time, row.taken, row.shots, row.hits, row.dry, row.most, row.by, row.real])

func pump(o: Dictionary, skill: StringName, number: int) -> Dictionary:
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], current = "rivet_gun", loaded = {rivet_gun = int(o.kit.get_slice("+", 0))},
		reserve = {rivets = int(o.kit.get_slice("+", 1))}, injectors = int(o.injectors), flares = 1})
	Game.flags = {warden_truce = false, revealed = false, l1_armed = true, l1_inside = true, l1_hub = true, l1_sump = true, l1_dorms = true, l1_shop = true,
		l1_tunnel = true, l1_second = true, l1_breakers = true}
	Game.reached = ["l1_station"]
	Game.level_states = {}
	Game.checkpoint_id = "Play/CheckPumps"
	Game.stats = {kills = 0, deaths = 0, shots = 0, hits = 0, damage_taken = 0.0}
	await Game.enter_level(&"l1_station")
	var level := Game.level as Level
	while Game.is_busy() or not is_instance_valid(Game.level) or not Game.level.player:
		await get_tree().physics_frame
	level = Game.level
	var zone := level.find_child("PumpFight") as EncounterZone
	# The rest of the station has been fought through by now
	for z: EncounterZone in get_tree().get_nodes_in_group(&"encounter"):
		if z != zone:
			z.load_state(true)
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	# Not every state of the game has all of them
	var there := ["RivetsPump1", "RivetsPump2", "RivetsPump3", "RivetsPump4", "InjectorPump", "InjectorPump2"].filter(func(id: String) -> bool: return level.find_child(id) != null)
	for id: String in o.without.split(",", false):
		level.find_child(id).free()
		there.erase(id)
	for id: String in there:
		(level.find_child(id) as Pickup).amount *= int(o.boxes)
	for i in 30:
		await get_tree().physics_frame
	var player := level.player
	# Where the scene at the main switch leaves them
	player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(163.0)), STAIRS))
	player.health = float(o.health)
	Game.loadout.health = player.health
	seed(1000 + number * 77)
	_result = {win = false, time = 0.0, by = "", seen = 0.0, taken = 0.0, ttk = {}, sources = {}, tries = {}, landed = {}, injectors = 0, unseen = false,
		last_second = 0.0, blow = 0.0, dry = [], waves = [], most = 0, near = 0, at_once = [0, 0, 0, 0, 0], healed = 0.0, boxes = [], dry_time = 0.0}
	_starts = {}
	_recent = []
	_wave = -1
	player.hurt.connect(_on_hurt.bind(player))
	player.died.connect(_on_death)
	player.healed.connect(func() -> void: _result.injectors += 1)
	var wild := skill == &"wild"
	var bot: Bot = load("res://tests/balance_pump_%s.gd" % ("wild" if wild else "bot")).new()
	bot.setup(player, &"average" if wild else skill, number)
	add_child(bot)
	_bot = bot
	zone.wave_started.connect(func(index: int) -> void:
		_wave = index
		_result.waves.append({at = _result.time, health = player.health, rivets = _rivets(), injectors = Game.loadout.injectors, taken = _result.taken}))
	for id: String in there:
		(level.find_child(id) as Pickup).taken.connect(func() -> void: _result.boxes.append([id, _wave, snappedf(_result.time, 0.1)]))
	level._world.set_power("main", true)
	Game.set_flag(&"l1_awake")
	var watched := {}
	var was_dry := false
	while _result.time < LONGEST and player.alive and not zone.done:
		await get_tree().physics_frame
		_result.time += get_physics_process_delta_time()
		var foe := _nearest(player)
		bot.goal = bot.errand() if bot.errand() != Vector3.INF else foe
		var busy := 0
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if not e.alive:
				continue
			if not watched.has(e):
				watched[e] = true
				_watch(e)
			busy += int(e.state in [Enemy.State.ATTACK, Enemy.State.SPECIAL] or e.is_charging())
		_result.most = maxi(_result.most, busy)
		_result.at_once[mini(busy, 4)] += 1
		var dry := _rivets() == 0
		if dry and not was_dry:
			_result.dry.append(_wave + 1)
		was_dry = dry
		_result.dry_time += get_physics_process_delta_time() if dry else 0.0
	_result.win = player.alive and zone.done
	_result.wave = _wave
	_result.left = player.health
	_result.rivets_left = _rivets()
	_result.injectors_left = Game.loadout.injectors
	_result.shots = Game.stats.shots
	_result.hits = Game.stats.hits
	if player.alive and not zone.done:
		_result.by = "time out"
		_result.standing = zone._alive.map(func(e: Enemy) -> String: return "%s %s %s" % [e.id, e.global_position.snappedf(0.1), player.global_position.snappedf(0.1)])
		print(_result.standing)
	bot.queue_free()
	await get_tree().physics_frame
	return _result

func _rivets() -> int:
	return int(Game.loadout.reserve.get(&"rivets", 0)) + int(Game.loadout.loaded.get(&"rivet_gun", 0))
