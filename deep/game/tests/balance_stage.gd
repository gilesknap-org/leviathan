extends Node
# Plays fights in the arena with a bot and gathers what happened.

const MIXES := "skitter*3;host*2;skitter*3,host*2;skitter*2,host*2,spitter;stalker;warden;spitter*2,host"
const LIMIT := 240.0

var _result := {}
var _fight := 0
var _gun_seed := -1
var _starts := {}
var _bot: Bot
var _recent: Array[Dictionary] = []

func report(args: PackedStringArray) -> void:
	var opt := {runs = "12", mix = MIXES, skill = "average,competent", difficulty = "1", kit = "rivet", from = "0"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_gun_seed = int(opt.get("gun_seed", -1))
	Settings.volatile = true
	SaveFile.path = "user://balance.json"
	var all: Array[Dictionary] = []
	print("%-30s %-10s %-10s %5s %6s %6s %6s %5s %6s  %s" % ["mix", "difficulty", "skill", "win", "time", "taken", "hits%", "seen%", "ammo", "killed by"])
	for level: String in opt.difficulty.split(","):
		Game.difficulty = int(level)
		for mix: String in opt.mix.split(";"):
			for skill: String in opt.skill.split(","):
				var rows: Array[Dictionary] = []
				for i in int(opt.runs):
					rows.append(await fight(mix, StringName(skill), int(opt.from) + i, opt.kit))
				var sum := summarise(rows)
				sum.merge({mix = mix, difficulty = Tuning.NAMES[int(level)], skill = skill, rows = rows})
				all.append(sum)
				print("%-30s %-10s %-10s %4d%% %5.1fs %6.0f %5d%% %4d%% %6.0f  %s" % [mix, sum.difficulty, skill, sum.win, sum.time, sum.taken,
					sum.accuracy, sum.seen, sum.ammo, sum.killers])
				print("    seconds from first hit to death %s   attacks %s   damage %s%s" % [sum.ttk, sum.tries, sum.sources, "   boss health left %d%%" % sum.left if sum.left > 0.0 else ""])
	if opt.has("out"):
		var file := FileAccess.open(opt.out, FileAccess.WRITE)
		file.store_string(JSON.stringify(all, "\t"))

func fight(mix: String, skill: StringName, number: int, kit: String) -> Dictionary:
	seed(1000 + number * 77)
	var full := kit == "full"
	Game.loadout = Loadout.from_dict({
		weapons = ["spanner", "rivet_gun"] + (["breacher"] if full else []), current = "rivet_gun",
		loaded = {rivet_gun = 12, breacher = 2}, reserve = {rivets = 42, shells = 8 if full else 0}, injectors = 1, flares = 1})
	if kit == "boss":
		# What the player brings plus what the lift floor has lying about.
		Game.loadout = Loadout.from_dict({
			weapons = ["spanner", "rivet_gun", "breacher", "grapple"] + (["arc_lance"] if mix == "brood" else []), current = "rivet_gun",
			loaded = {rivet_gun = 12, breacher = 2}, reserve = {rivets = 60, shells = 16}, injectors = 3, flares = 2})
	var brought: int = Game.loadout.reserve.rivets + 12
	Game.reached = ["arena"]
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.stats = {kills = 0, deaths = 0, shots = 0, hits = 0, damage_taken = 0.0}
	get_tree().change_scene_to_file("res://tests/arena.tscn")
	for i in 5:
		await get_tree().physics_frame
	var arena: Node = Game.level
	var player: Player = arena.player
	# Gun uses a private generator for spread and recoil, independent of seed().
	# Opt in for paired regression runs. Ordinary tests keep their usual spread.
	if _gun_seed >= 0:
		player.arsenal.gun._rng.seed = _gun_seed + number * 77
	_result = {win = false, time = 0.0, by = "", seen = 0.0, taken = 0.0, ttk = {}, sources = {}, tries = {},
		landed = {}, injectors = 0, unseen = false, last_second = 0.0, blow = 0.0,
		boss_loss = {}, boss_open = 0.0, boss_phases = []}
	_starts = {}
	_recent = []
	player.hurt.connect(_on_hurt.bind(player))
	player.died.connect(_on_death)
	player.healed.connect(func() -> void: _result.injectors += 1)
	var bot := Bot.new()
	bot.setup(player, skill, number)
	add_child(bot)
	_bot = bot
	var clock := 0.0
	var next := 0.0
	var quiet := 0
	var queue := EncounterZone.parse(mix)
	while clock < LIMIT and player.alive:
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
		# With nothing in sight a player goes looking.
		bot.goal = _nearest(player)
		if queue and clock > next:
			next = clock + 0.8
			var kind: StringName = queue.pop_front()
			var e: Enemy = arena.spawn(kind, _entrance(player) if kind != &"brood" else Vector3(0, 0.05, -10))
			_watch(e)
		# A host may still let something out, so wait for quiet.
		quiet = quiet + 1 if queue.is_empty() and arena.living() == 0 else 0
		if quiet > 100:
			break
	_result.left = 100.0 * Game.boss.health / Game.boss.max_health if is_instance_valid(Game.boss) and Game.boss.alive else 0.0
	_result.win = player.alive and arena.living() == 0
	_result.time = clock - quiet / 60.0
	# Who was left when the time ran out, to find the ones nobody can reach.
	if player.alive and not _result.win:
		_result.standing = []
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive:
				_result.standing.append("%s %s at %s, player at %s" % [e.id, Enemy.State.keys()[e.state], e.global_position.snappedf(0.1), player.global_position.snappedf(0.1)])
		print("    left standing: ", _result.standing)
	_result.shots = Game.stats.shots
	_result.hits = Game.stats.hits
	_result.ammo = brought - Game.loadout.reserve.get(&"rivets", 0) - Game.loadout.loaded.get(&"rivet_gun", 0)
	bot.queue_free()
	await get_tree().physics_frame
	return _result

## Somewhere 9 to 15 metres off and out of sight, as levels are meant to place entrances.
func _entrance(player: Player) -> Vector3:
	var map := player.get_world_3d().navigation_map
	var eye := player.view.aim_origin()
	for i in 40:
		var a := randf() * TAU
		var at := NavigationServer3D.map_get_closest_point(map, player.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(9, 15))
		if at.distance_to(player.global_position) < 8.0 or absf(at.y - player.global_position.y) > 1.0:
			continue
		if i > 25 or player.view.forward().dot((at - eye).normalized()) < 0.4 or not AimAssist._clear(player, eye, at + Vector3.UP):
			return at + Vector3.UP * 0.05
	return Vector3.INF

func _nearest(player: Player) -> Vector3:
	var best := Vector3.INF
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and (best == Vector3.INF or e.global_position.distance_to(player.global_position) < best.distance_to(player.global_position)):
			best = e.global_position
	return best

func _watch(e: Enemy) -> void:
	if e is Boss:
		_study(e)
		(e as Boss).wants_help.connect(func(id: StringName, count: int) -> void:
			for i in count:
				_watch(Game.level.spawn(id, _entrance(Game.level.player))))
	e.damaged.connect(func(_h: Hit) -> void:
		if not _starts.has(e):
			_starts[e] = Engine.get_physics_frames())
	e.died.connect(func(who: Enemy) -> void:
		var took := (Engine.get_physics_frames() - int(_starts.get(who, 0))) / 60.0
		_result.ttk.get_or_add(String(who.id), []).append(took))

	e.attacking.connect(func(a: Attack) -> void:
		var key := "%s %s" % [e.id, a.clip]
		_result.tries[key] = _result.tries.get(key, 0) + 1
		await get_tree().create_timer(e._windup(a) * 0.95, true, true).timeout
		if is_instance_valid(e) and (not e.alive or e.state not in [Enemy.State.ATTACK, Enemy.State.SPECIAL]):
			_result.tries[key + " broken"] = _result.tries.get(key + " broken", 0) + 1)
	if e.has_signal(&"released"):
		e.connect(&"released", _watch)

## Where a boss loses its health: by weapon and part, open or not, and when each phase begins.
func _study(boss: Boss) -> void:
	var came := Engine.get_physics_frames()
	var had := [boss.health]
	boss.damaged.connect(func(hit: Hit) -> void:
		var gun: String = _bot.player.arsenal.current if hit.source == _bot.player and hit.kind != &"blast" else String(hit.kind)
		var part := "core" if hit.part.begins_with("core") else ("sac" if hit.part.begins_with("sac") else String(hit.part))
		var key := "%s %s %s" % [gun, part, "open" if boss.open > 0.0 else "shut"]
		_result.boss_loss[key] = _result.boss_loss.get(key, 0.0) + had[0] - boss.health
		had[0] = boss.health)
	boss.phase_changed.connect(func(_p: int) -> void:
		_result.boss_phases.append((Engine.get_physics_frames() - came) / 60.0)
		had[0] = boss.health)
	while is_instance_valid(boss) and boss.alive and is_instance_valid(_bot):
		_result.boss_open += get_physics_process_delta_time() if boss.open > 0.0 else 0.0
		await get_tree().physics_frame

func _name(hit: Hit) -> String:
	if is_instance_valid(hit.source) and hit.source is Enemy:
		var e: Enemy = hit.source
		return "%s %s" % [e.id, e._attack.clip if e._attack and hit.kind == &"melee" else hit.kind]
	return String(hit.kind)

func _on_hurt(amount: float, angle: float, hit: Hit, _player: Player) -> void:
	_result.taken += amount
	if absf(angle) < deg_to_rad(60):
		_result.seen += amount
	var from := _name(hit)
	_result.sources[from] = _result.sources.get(from, 0.0) + amount
	_result.landed[from] = _result.landed.get(from, 0) + 1
	_recent.append({at = Engine.get_physics_frames(), amount = amount, angle = angle})

## A death is unseen when the last blow came from outside the view and the bot had not noticed who dealt it.
func _on_death(hit: Hit) -> void:
	_result.by = _name(hit)
	var last: Dictionary = _recent.back() if _recent else {angle = 0.0, amount = 0.0}
	_result.blow = last.amount
	_result.unseen = absf(last.angle) > deg_to_rad(60) and not (is_instance_valid(hit.source) and _bot._known.has(hit.source))
	for r in _recent:
		if Engine.get_physics_frames() - r.at <= 60:
			_result.last_second += r.amount

func summarise(rows: Array[Dictionary]) -> Dictionary:
	var n := float(rows.size())
	var out := {win = 0.0, time = 0.0, taken = 0.0, seen = 0.0, ammo = 0.0, left = 0.0}
	var shots := 0.0
	var hits := 0.0
	var by := {}
	var ttk := {}
	var sources := {}
	var tries := {}
	for r in rows:
		out.win += 100.0 * float(r.win) / n
		out.time += r.time / n
		out.taken += r.taken / n
		out.seen += r.seen
		out.ammo += r.ammo / n
		out.left += r.left / n
		shots += r.shots
		hits += r.hits
		if r.by:
			by[r.by] = by.get(r.by, 0) + 1
		elif not r.win:
			by["time out"] = by.get("time out", 0) + 1
		for id: String in r.ttk:
			ttk.get_or_add(id, []).append_array(r.ttk[id])
		for s: String in r.sources:
			sources[s] = sources.get(s, 0.0) + r.sources[s] / n
	for r in rows:
		for s: String in r.tries:
			tries[s] = snappedf(tries.get(s, 0.0) + r.tries[s] / n, 0.1)
	for s: String in sources:
		sources[s] = snappedf(sources[s], 0.1)
	out.tries = tries
	out.seen = 100.0 * out.seen / maxf(out.taken * n, 1.0)
	out.accuracy = 100.0 * hits / maxf(shots, 1.0)
	out.killers = by
	out.sources = sources
	var medians := {}
	for id: String in ttk:
		var list: Array = ttk[id]
		list.sort()
		medians[id] = snappedf(list[list.size() / 2], 0.1)
	out.ttk = medians
	return out
