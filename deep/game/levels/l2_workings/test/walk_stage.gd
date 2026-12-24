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
	["landing", Vector3(20, -8.8, 69), "", ""],
	["tank", Vector3(0, -10.2, 82), "", "l2_tank_seen"],
	["settling", Vector3(31, -10.2, 90), "", ""],
	["pump house", Vector3(18, -8.8, 83), "", "l2_pump_seen"],
	["fuse sump", Vector3(12.2, -8.8, 82), "FuseSump", "l2_fuse_sump"],
	["culvert", Vector3(-8, -9.6, 50), "", ""],
	["ledge", Vector3(-4, -9.6, 19.5), "", ""],
	["stair", Vector3(17.8, 0, 12.2), "", ""],
	["fit 3", Vector3(3.4, 0, 23.6), "FuseBoardUse", "l2_power"],
	["lift", Vector3(1.4, 0, 0.6), "Lift/LiftLever", "l2_riding"],
]

var clock := 0.0
var hurt := 0.0
var deaths := 0
var kills := 0

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://walk_l2.json"
	SaveFile.erase()
	seed(int(opt.seed))
	Game.level_id = &"l2_workings"
	var kit := Loadout.new()
	kit.weapons.append_array([&"spanner", &"rivet_gun"])
	kit.loaded = {rivet_gun = 12}
	kit.reserve = {rivets = 48}
	kit.injectors = 2
	kit.flares = 2
	kit.current = &"rivet_gun"
	Game.loadout = kit
	get_tree().change_scene_to_file("res://levels/l2_workings/l2_workings.tscn")
	for i in 20:
		await get_tree().physics_frame
	var level: Level = Game.level
	var player := level.player
	player.invulnerable = opt.has("calm")
	player.health_changed.connect(func(v: float) -> void: _note_health(v))
	player.died.connect(func(hit: Hit) -> void: print("WALK   died at %s to %s" % [player.global_position.snapped(Vector3.ONE * 0.1), hit.source.name if is_instance_valid(hit.source) else hit.kind]); deaths += 1)
	Story.cutscene_started.connect(func(id: StringName) -> void: print("WALK   %5.0fs cutscene %s" % [clock, id]))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: print("WALK   %5.0fs fight %s, hp %d, rivets %s shells %s" % [clock, zone.name, player.health, Game.loadout.reserve.get("rivets", 0), Game.loadout.reserve.get("shells", 0)]))
		zone.completed.connect(func() -> void: print("WALK   %5.0fs won %s, hp %d, rivets %s shells %s injectors %d" % [clock, zone.name, player.health, Game.loadout.reserve.get("rivets", 0), Game.loadout.reserve.get("shells", 0), Game.loadout.injectors]))
	var bot := Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.seed))
	add_child(bot)
	for i in STEPS.size():
		var step: Array = STEPS[i]
		if i > int(opt.to):
			break
		if i < int(opt.from):
			_grant(step, player)
			continue
		if i == int(opt.from) and i > 0:
			player.global_position = (STEPS[i - 1][1] as Vector3) + Vector3.UP * 0.2
		await _step(step, player, bot, level)
		if deaths:
			print("WALK stopped: dead at step %d" % i)
			return
	if int(opt.to) >= STEPS.size() - 1:
		await _finale(player, bot, level)
	print("WALK end %.0fs, hurt %d, deaths %d" % [clock, hurt, deaths])

var _last := 100.0
func _note_health(v: float) -> void:
	hurt += maxf(_last - v, 0.0)
	_last = v

func _grant(step: Array, player: Player) -> void:
	if step[2]:
		var node := (Game.level as Level).get_node_or_null("Play/" + step[2])
		if node is Interactable:
			(node as Interactable).use(player)

func _step(step: Array, player: Player, bot: Bot, _level: Level) -> void:
	var goal: Vector3 = step[1]
	bot.goal = goal
	var time := 0.0
	var best := INF
	var stuck := 0.0
	while true:
		await get_tree().physics_frame
		var delta := 1.0 / Engine.physics_ticks_per_second
		clock += delta
		if deaths:
			return
		if Story.in_cutscene:
			continue
		time += delta
		var left := player.global_position.distance_to(goal)
		if left < best - 0.3 or Game.in_combat():
			best = minf(best, left)
			stuck = 0.0
		stuck += delta
		if left < 2.2 and not Game.in_combat():
			break
		if stuck > 14.0:
			print("WALK   STUCK at %s, %.1f m from '%s'; moved there" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0]])
			player.global_position = goal + Vector3.UP * 0.3
			best = INF
			stuck = 0.0
		if time > 240.0:
			print("WALK   gave up on '%s' after 240 s, in combat %s, enemies %s" % [step[0], Game.in_combat(), get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s %s" % [e.name, e.global_position.snapped(Vector3.ONE)])])
			break
	_grant(step, player)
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
	while time < 420.0 and not deaths:
		await get_tree().physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
		clock += 1.0 / Engine.physics_ticks_per_second
		var lift: WorkingsLift = level.get_node("Play/Lift")
		if lift.stop == 1 and not lift.moving and not fight.running and not fight.done:
			bot.goal = Vector3(0, -36, 9.5)
		elif fight.running:
			bot.goal = Vector3.INF
		elif fight.done and lift.stop == 1:
			bot.goal = Vector3(1.0, -36, 0.8)
			if player.global_position.distance_to(lift.global_position) < 2.5:
				(lift.get_node("LiftLever") as Interactable).use(player)
		if level.finished:
			print("WALK %5.0fs LEVEL FINISHED" % clock)
			return
		if int(time) % 30 == 0 and fmod(time, 1.0) < 0.017:
			print("WALK   %5.0fs at %s hp %d boss %s" % [clock, player.global_position.snapped(Vector3.ONE * 0.1), player.health, str(Game.boss.health) if is_instance_valid(Game.boss) else "-"])
	print("WALK the finale did not end")
