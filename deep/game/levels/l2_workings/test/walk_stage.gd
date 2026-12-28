extends Node
# Steps: [name, where to go, what to use there (node under Play), flag that must be set to move on].

const STEPS := [
	["balcony", Vector3(-11.3, 12, -11.3), "", ""],
	["path", Vector3(-37, 7.8, 0), "", ""],
	["yard", Vector3(0, 0, 28), "", ""],
	["office", Vector3(-6, 0, 43), "", ""],
	["breacher", Vector3(44.4, 0, 18.2), "Breacher", ""],
	["pit", Vector3(64, -2, -6), "", ""],
	["bench", Vector3(78, 1, 0), "", ""],
	["terrace", Vector3(66, 4.5, -22), "", ""],
	["fuse east", Vector3(85, 4.5, -21), "FuseEast", "l2_fuse_east"],
	["east way out", Vector3(43.4, 6, -18), "", ""],
	["east boards", Vector3(18.6, 9.8, -1), "", ""],
	["yard again", Vector3(3.4, 0, 24), "", ""],
	["fit 1", Vector3(3.4, 0, 23.6), "FuseBoardUse", "l2_fitted_east"],
	["timber in", Vector3(-38, 0, 36), "", ""],
	["store", Vector3(-71, 0, 34), "", ""],
	["deck", Vector3(-79.4, 5.4, 36), "", ""],
	["upper", Vector3(-50, 5.4, 28), "", ""],
	["fuse timber", Vector3(-38.2, 5.4, 35.6), "FuseTimber", "l2_fuse_timber"],
	["grapple", Vector3(-44.6, 6.5, 14.8), "GrappleTimber", ""],
	["west boards", Vector3(-18.4, 4.6, -0.4), "", ""],
	["yard west", Vector3(-12, 0, 24), "", ""],
	["fit 2", Vector3(3.4, 0, 23.6), "FuseBoardUse", "l2_fitted_timber"],
	["switchyard", Vector3(38.0, 0, 47), "Puzzle_switchyard", "puzzle_switchyard"],
	["landing", Vector3(20, -8.8, 69), "", ""],
	["tank", Vector3(0, -10.2, 82), "", "l2_tank_seen"],
	["settling", Vector3(31, -10.2, 90), "", ""],
	["pump house", Vector3(18, -8.8, 83), "", "l2_pump_seen"],
	["fuse sump", Vector3(12.2, -8.8, 82), "FuseSump", "l2_fuse_sump"],
	["culvert", Vector3(-8, -9.6, 50), "", ""],
	["bolt", Vector3(-4.3, -9.6, 26.2), "CulvertBolt", "l2_culvert"],
	["ledge", Vector3(-4, -9.6, 19.5), "", ""],
	["stair", Vector3(17.8, 0, 12.2), "", ""],
	["fit 3", Vector3(3.4, 0, 23.6), "FuseBoardUse", "l2_power"],
	["lift", Vector3(1.4, 0, 0.6), "Lift/LiftLever", "l2_riding"],
]

const LEAPS := {"yard again": Vector3(13, 5.4, 19.3), "yard west": Vector3(-11.4, 0.6, 20.4), "deck": Vector3(-67.2, 0.2, 49), "lift": Vector3(1.2, 0.1, 0.9)}

var trace := false
var clock := 0.0
var hurt := 0.0
var deaths := 0
## What foot.gd, walk.gd and the like end with: true until the stage has seen what it is there to see.
var fell_short := true
var kills := 0

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1", lives = "12"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://walk_l2.json"
	SaveFile.erase()
	seed(int(opt.seed))
	trace = opt.has("trace")
	Game.level_id = &"l2_workings"
	var kit := Loadout.new()
	kit.weapons.append_array([&"spanner", &"rivet_gun"])
	kit.loaded = {rivet_gun = 12}
	kit.reserve = {rivets = 48}
	kit.injectors = 2
	kit.flares = 2
	kit.current = &"rivet_gun"
	Game.loadout = kit
	Story.cutscene_started.connect(func(id: StringName) -> void: print("WALK   %5.0fs cutscene %s" % [clock, id]))
	get_tree().change_scene_to_file("res://levels/l2_workings/l2_workings.tscn")
	for i in 20:
		await get_tree().physics_frame
	var bot := _arm(opt)
	if int(opt.from) > 5:
		kit.give_weapon(&"breacher") if kit.has_method(&"give_weapon") else kit.weapons.append(&"breacher")
		kit.reserve = {rivets = 48, shells = 8}
	var i := 0
	while i <= mini(STEPS.size(), int(opt.to)):
		if i < int(opt.from):
			await _grant(STEPS[i], Game.level.player)
			i += 1
			continue
		if i == int(opt.from) and i > 0 and not deaths:
			Game.level.player.global_position = (STEPS[i - 1][1] as Vector3) + Vector3.UP * 0.2
		if i < STEPS.size():
			await _step(STEPS[i], Game.level.player, bot, Game.level)
		else:
			await _finale(Game.level.player, bot, Game.level)
		if not _dead:
			i += 1
			continue
		if deaths > int(opt.lives):
			print("WALK stopped: %d deaths" % deaths)
			return
		bot = await _again(bot, opt)
		i = _resume(int(opt.from))
		print("WALK   back at %s, on to '%s'" % [Game.checkpoint_id, STEPS[i][0] if i < STEPS.size() else "the end"])
	fell_short = int(opt.to) >= STEPS.size() and not Game.level.finished
	print("WALK end %.0fs, hurt %d, deaths %d" % [clock, hurt, deaths])

func _arm(opt: Dictionary) -> Bot:
	var level: Level = Game.level
	var player := level.player
	player.view.global_basis = Basis.IDENTITY
	player.invulnerable = opt.has("calm")
	_last = player.health
	player.health_changed.connect(func(v: float) -> void: _note_health(v))
	player.died.connect(func(hit: Hit) -> void:
		print("WALK   %5.0fs died at %s to %s" % [clock, player.global_position.snapped(Vector3.ONE * 0.1), (hit.source.get("id") if hit.source is Enemy else hit.source.name) if is_instance_valid(hit.source) else hit.kind])
		_dead = true
		deaths += 1)
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: print("WALK   %5.0fs fight %s, hp %d, rivets %s shells %s" % [clock, zone.name, player.health, Game.loadout.reserve.get("rivets", 0), Game.loadout.reserve.get("shells", 0)]))
		zone.completed.connect(func() -> void: print("WALK   %5.0fs won %s, hp %d, rivets %s shells %s injectors %d" % [clock, zone.name, player.health, Game.loadout.reserve.get("rivets", 0), Game.loadout.reserve.get("shells", 0), Game.loadout.injectors]))
	var bot := Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.seed) + deaths)
	add_child(bot)
	return bot

## What "Try again" does on the death screen.
func _again(bot: Bot, opt: Dictionary) -> Bot:
	bot.queue_free()
	_want = null
	_passed.clear()
	await get_tree().create_timer(1.0).timeout
	await Game.retry()
	_dead = false
	return _arm(opt)

## Where each checkpoint picks the walk up again, if no mark on the save says later.
const PICK_UP := {"CheckOffice": "breacher", "CheckPit": "pit", "CheckBench": "terrace", "CheckFitEast": "timber in", "CheckTimber": "store", "CheckFitTimber": "switchyard", "CheckSump": "tank", "CheckPump": "pump house", "CheckBridge": "lift"}

func _resume(from: int) -> int:
	var next := from
	var here: String = PICK_UP.get(String(Game.checkpoint_id).get_file(), "")
	for i in STEPS.size():
		if STEPS[i][0] == here:
			next = maxi(next, i)
	for i in STEPS.size():
		if STEPS[i][3] and Game.flag(STEPS[i][3]):
			next = maxi(next, i + 1)
	return next

var _dead := false
var _stood := Vector3.ZERO
var _last := 100.0
func _note_health(v: float) -> void:
	hurt += maxf(_last - v, 0.0)
	_last = v

var _want: Pickup
var _want_time := 0.0
var _passed := {}

## People pick up what lies about: turn aside for anything useful within a dozen metres.
func _errand(player: Player, bot: Bot, goal: Vector3, delta: float) -> Vector3:
	var arsenal := player.arsenal
	var dry := arsenal.loaded(&"rivet_gun") + arsenal.reserve(&"rivet_gun") + arsenal.loaded(&"breacher") + arsenal.reserve(&"breacher") == 0
	if (Game.in_combat() or is_instance_valid(bot._target)) and not dry:
		return goal
	_want_time -= delta
	if is_instance_valid(_want) and _want_time > 0.0:
		return _want.global_position
	_want = null
	var map := player.get_world_3d().navigation_map
	for p: Pickup in Game.level.find_children("*", "Pickup", true, false):
		if StringName(p.kind) not in Pickup.AUTO or _passed.has(p) or p.global_position.distance_to(player.global_position) > (30.0 if dry else 12.0):
			continue
		_passed[p] = true
		var path := NavigationServer3D.map_get_path(map, player.global_position, p.global_position, true, 5)
		var far := 0.0
		for i in range(1, path.size()):
			far += path[i].distance_to(path[i - 1])
		if path and far < (45.0 if dry else 20.0) and path[-1].distance_to(p.global_position) < 2.2:
			_want = p
			_want_time = 7.0
			return p.global_position
	return goal

func _boss_at() -> Vector3:
	var best := Vector3.INF
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and absf(e.global_position.y + 36.0) < 6.0 and (best == Vector3.INF or e is Boss):
			best = e.global_position
	return best

func _pressed(player: Player) -> bool:
	return get_tree().get_nodes_in_group(&"enemy").any(func(e: Enemy) -> bool: return e.alive and e.is_hunting() and e.global_position.distance_to(player.global_position) < 16.0)

func _grant(step: Array, player: Player) -> void:
	if step[2]:
		var node := (Game.level as Level).get_node_or_null("Play/" + step[2])
		if node is Interactable:
			(node as Interactable).use(player)
		elif node is PuzzleRoom:
			# Its door is sealed while anybody in the yard is fighting
			for i in 60 * 120:
				if not (Game.level.get_node("Play/SwitchyardDoor") as Door).sealed:
					break
				await get_tree().physics_frame
				clock += 1.0 / Engine.physics_ticks_per_second
			await _solve(node as PuzzleRoom, player)

func _solve(room: PuzzleRoom, player: Player) -> void:
	if room.built():
		var scene := room.get_child(0)
		player.global_position = room.to_global(Vector3(0, 0.1, -2.0))
		if scene.has_method(&"solve"):
			scene.call(&"solve")
		for i in 60 * 240:
			if Game.flag(StringName("puzzle_" + room.id)):
				# No paths in a puzzle room: out at the door. pieces.gd does this part on foot.
				player.global_position = room.to_global(Vector3(0, 0.1, 1.6))
				return
			await get_tree().physics_frame
			clock += 1.0 / Engine.physics_ticks_per_second
		print("WALK   %s would not be solved; flag granted" % room.id)
		Game.set_flag(StringName("puzzle_" + room.id))
	else:
		(room.get_node("Switch") as Switch).use(player)

func _step(step: Array, player: Player, bot: Bot, level: Level) -> void:
	var goal: Vector3 = step[1]
	# The bot cannot jump a gap on purpose, and cuts the corner of the store's stair.
	if LEAPS.has(step[0]):
		player.global_position = LEAPS[step[0]]
	bot.goal = goal
	var time := 0.0
	var still := Vector3.INF
	var stuck := 0.0
	var held_at := Vector3.INF
	var held := 0.0
	while true:
		await get_tree().physics_frame
		var delta := 1.0 / Engine.physics_ticks_per_second
		clock += delta
		if _dead:
			return
		if Story.in_cutscene:
			continue
		time += delta
		if player.is_on_floor():
			_stood = player.global_position
		elif player.global_position.y < _stood.y - 2.0:
			print("WALK   fell from %s" % _stood.snapped(Vector3.ONE * 0.1))
			_stood.y = -INF
		for door: Door in level.find_children("*", "Door", true, false):
			if not door.is_open and door.global_position.distance_to(player.global_position) < 2.4:
				door._set_open(true)
		if trace and fmod(time, 5.0) < delta:
			var foe: Enemy = bot._target if is_instance_valid(bot._target) else null
			var gun := "%s %d+%d%s" % [player.arsenal.current, player.arsenal.loaded(), player.arsenal.reserve(), " reloading" if player.arsenal.reloading() else ""]
			var sight := "clear %s off %.0f" % [bot._known[foe].clear, rad_to_deg(player.view.forward().angle_to(foe.aim_point() - player.view.aim_origin()))] if foe and bot._known.has(foe) else ""
			print("WALK     %5.0fs at %s %s target %s %s, hunting %s" % [clock, player.global_position.snapped(Vector3.ONE * 0.1), gun, "%s %s %d hp" % [foe.id, foe.global_position.snapped(Vector3.ONE * 0.1), foe.health] if foe else "-", sight,
				get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e._fighting).map(func(e: Enemy) -> String: return "%s%s %s %.0f stuck %.1f known %s" % [e.id, e.global_position.snapped(Vector3.ONE), Enemy.State.keys()[e.state], e.state_time, e._stuck, e.senses.last_known.snapped(Vector3.ONE)])])
		bot.goal = _errand(player, bot, goal, delta)
		if bot.goal != goal:
			stuck = 0.0
			continue
		var left := player.global_position.distance_to(goal)
		if player.global_position.distance_to(still) > 1.5 or _pressed(player):
			still = player.global_position
			stuck = 0.0
		stuck += delta
		# Somebody who cannot die can be held against a wall for ever: step out of it, and say so.
		if player.global_position.distance_to(held_at) > 1.5 or not _pressed(player):
			held_at = player.global_position
			held = 0.0
		held += delta
		if held > 15.0 and player.invulnerable:
			held = 0.0
			var out := NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, player.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 6.0)
			print("WALK   HELD at %s; moved to %s" % [player.global_position.snapped(Vector3.ONE * 0.1), out.snapped(Vector3.ONE * 0.1)])
			player.global_position = out + Vector3.UP * 0.2
		if left < 2.2 and not _pressed(player):
			break
		if stuck > 7.0:
			print("WALK   STUCK at %s, %.1f m from '%s'; moved there" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0]])
			player.global_position = goal + Vector3.UP * 0.3
			stuck = 0.0
		if time > 240.0:
			print("WALK   gave up on '%s' after 240 s, in combat %s, enemies %s" % [step[0], Game.in_combat(), get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s %s" % [e.name, e.global_position.snapped(Vector3.ONE)])])
			break
	await _grant(step, player)
	for i in 10:
		await get_tree().physics_frame
	clock += 0.17
	print("WALK %5.0fs reached %-13s in %3.0f s  hp %3d%s" % [clock, step[0], time, player.health, "" if not step[3] or Game.flag(step[3]) else "  FLAG %s MISSING" % step[3]])

func _finale(player: Player, bot: Bot, level: Level) -> void:
	var done := [false]
	Game.connect(&"level_finished", func(_l: Variant = null, _m: Variant = null) -> void: done[0] = true) if Game.has_signal(&"level_finished") else null
	bot.goal = Vector3.INF
	var fight: EncounterZone = level.get_node("Play/FightForeman")
	var time := 0.0
	var wait := 0.0
	while time < 420.0 and not _dead:
		await get_tree().physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
		clock += 1.0 / Engine.physics_ticks_per_second
		var lift: WorkingsLift = level.get_node("Play/Lift")
		if not Story.in_cutscene and fight.running:
			bot.goal = _errand(player, bot, _boss_at(), 1.0 / Engine.physics_ticks_per_second)
		if lift.stop == 1 and not lift.moving and not fight.running and not fight.done:
			bot.goal = Vector3(0, -36, 9.5)
			# The platform is not on the navigation mesh, and it has corners
			wait += 1.0 / Engine.physics_ticks_per_second
			if wait > 8.0:
				print("WALK   STUCK on the lift at %s; moved off it" % player.global_position.snapped(Vector3.ONE * 0.1))
				player.global_position = Vector3(0, -35.8, 5.0)
				wait = 0.0
		elif fight.running:
			pass
		elif fight.done and lift.stop == 1:
			player.global_position = Vector3(1.2, -35.9, 0.9)
			if player.global_position.distance_to(lift.global_position) < 2.5:
				(lift.get_node("LiftLever") as Interactable).use(player)
		elif lift.stop == 0 and not lift.moving and not Story.in_cutscene:
			# Knocked off as it left: it has come back up, and wants its lever pulled again
			wait += 1.0 / Engine.physics_ticks_per_second
			if wait > 5.0:
				wait = 0.0
				print("WALK   left behind by the lift; pulls the lever again")
				player.global_position = Vector3(1.2, 0.1, 0.9)
				await get_tree().physics_frame
				(lift.get_node("LiftLever") as Interactable).use(player)
		if level.finished:
			print("WALK %5.0fs LEVEL FINISHED" % clock)
			return
		if int(time) % (3 if trace else 30) == 0 and fmod(time, 1.0) < 0.017:
			print("WALK   %5.0fs at %s hp %d boss %s" % [clock, player.global_position.snapped(Vector3.ONE * 0.1), player.health, "%d %s at %s" % [Game.boss.health, Enemy.State.keys()[Game.boss.state], Game.boss.global_position.snapped(Vector3.ONE * 0.1)] if is_instance_valid(Game.boss) else "-"], get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.global_position.y < -20.0).map(func(e: Enemy) -> String: return "%s %s" % [e.id, e.global_position.snapped(Vector3.ONE)]))
	print("WALK the finale did not end")
