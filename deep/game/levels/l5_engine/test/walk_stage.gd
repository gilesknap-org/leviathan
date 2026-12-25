extends Node
# Steps: [name, where to go, node under Play to use there, flag that must be set to move on]. A name with ! is played by a function here.

const STEPS := [
	["balcony", Vector3(0, 24, 47), "", "l5_seen"],
	["gallery", Vector3(16.4, 23.9, 38.6), "", ""],
	["mud house", Vector3(34, 18, 34), "", ""],
	["yard", Vector3(36, 17, 14), "", ""],
	["control", Vector3(43, 20, -10), "", "l5_control"],
	["porch", Vector3(12, 4.1, -37.5), "", ""],
	["separator", Vector3(16, 4, -47), "", ""],
	["feed 1", Vector3(22, 8, -61.2), "Feed1", "l5_feed_1"],
	["ring by the west door", Vector3(-10, 2.2, -33), "", ""],
	["north shelf", Vector3(8, 4, -34), "", ""],
	["control again", Vector3(38, 20, -12), "", ""],
	["vein", Vector3(33, 31.4, -43), "", ""],
	["crown", Vector3(8.6, 40, -11), "", ""],
	["feed 3", Vector3(7.4, 40, 4.2), "Feed3", "l5_feed_3"],
	["balcony back", Vector3(0, 24, 49), "", ""],
	["west ledge", Vector3(-27, 28.4, 31), "", ""],
	["shelf", Vector3(-43, 34.2, -12.5), "", ""],
	["shoulder", Vector3(2, 33, -12.4), "", ""],
	["north ledge", Vector3(20, 27, -36), "", ""],
	["service bridge", Vector3(0, 15.8, 37.3), "", ""],
	["valve", Vector3(-43.5, 8, 5.5), "", ""],
	["feed 2", Vector3(-73.2, 8.4, 5.5), "Feed2", "l5_feed_2"],
	["!updraught", Vector3(-54, 34.2, -14.5), "", ""],
	["ring", Vector3(-6, 0, 29), "", ""],
	["!brood", Vector3.INF, "", "l5_brood_dead"],
	["drill deck", Vector3(23, 17, 9), "", ""],
	["!wound", Vector3.INF, "", "l5_answered"],
	["!escape", Vector3.INF, "", "l5_out"],
	["!aboard", Vector3.INF, "", ""],
]

var clock := 0.0
var _held := 0
var _held_at := Vector3.ZERO
var hurt := 0.0
var deaths := 0
var calm := false
## trace=<file>: where the player's feet were, ten times a second
var trace: FileAccess
var player: Player
var level: Level
var bot: Bot
var _last := 100.0

func at(phase: String) -> void:
	print("WALK %5.0fs %s  at %s hp %d  beat %.1f" % [clock, phase, player.global_position.snapped(Vector3.ONE * 0.1), player.health, WorldFx.current.interval])

func play(args: PackedStringArray) -> void:
	var opt := {from = "balcony", to = "!aboard", skill = "competent", seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	calm = opt.has("calm")
	if opt.has("trace"):
		trace = FileAccess.open(opt.trace, FileAccess.WRITE)
	Settings.volatile = true
	SaveFile.path = "user://walk_l5.json"
	SaveFile.erase()
	seed(int(opt.seed))
	Game.level_id = &"l5_engine"
	for flag: StringName in [&"revealed", &"warden_truce"]:
		Game.set_flag(flag)
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 30:
		await get_tree().physics_frame
	level = Game.level
	player = level.player
	player.invulnerable = calm
	player.health_changed.connect(func(v: float) -> void:
		hurt += maxf(_last - v, 0.0)
		_last = v)
	player.died.connect(func(hit: Hit) -> void:
		deaths += 1
		at("DIED to %s" % (hit.source.name if hit and is_instance_valid(hit.source) else "?")))
	Story.cutscene_started.connect(func(id: StringName) -> void: at("cutscene %s" % id))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: at("  fight %s, rivets %s shells %s" % [zone.name, Game.loadout.reserve.get("rivets", 0), Game.loadout.reserve.get("shells", 0)]))
		zone.completed.connect(func() -> void: at("  won %s, rivets %s shells %s injectors %d" % [zone.name, Game.loadout.reserve.get("rivets", 0), Game.loadout.reserve.get("shells", 0), Game.loadout.injectors]))
	bot = Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.seed))
	# On foot, crawling, and the ways that only the player can take
	bot._query.navigation_layers = 7
	add_child(bot)
	# Only the way itself, with nobody on it
	if opt.has("alone"):
		level._nobody_left()
	var names: Array = STEPS.map(func(s: Array) -> String: return s[0])
	var first := names.find(opt.from)
	var last := names.find(opt.to)
	for i in range(0, last + 1):
		var step: Array = STEPS[i]
		if i < first:
			_grant(step)
			continue
		if i == first and i > 0:
			var before := i - 1
			while STEPS[before][1] == Vector3.INF:
				before -= 1
			player.global_position = (STEPS[before][1] as Vector3) + Vector3.UP * 0.3
			player.reset_physics_interpolation()
			await _wait(1.0)
		if (step[0] as String).begins_with("!"):
			await call("_" + (step[0] as String).substr(1))
		else:
			await _step(step)
		if step[3] and not Game.flag(step[3]):
			print("WALK   FLAG %s MISSING after %s" % [step[3], step[0]])
		if deaths:
			print("WALK stopped: dead at '%s'" % step[0])
			break
	print("WALK end %.0fs, hurt %d, deaths %d" % [clock, hurt, deaths])

func _tick() -> void:
	await get_tree().physics_frame
	_hop()
	_push()
	clock += 1.0 / Engine.physics_ticks_per_second
	if trace and Engine.get_physics_frames() % 6 == 0:
		var at_ := player.global_position
		trace.store_line("%.2f %.2f %.2f %.2f %d" % [clock, at_.x, at_.y, at_.z, int(player.motor.on_ground)])
	# It pressed "use" and got a bench or a note
	if get_tree().paused and is_instance_valid(level.hud._open):
		level.hud._open.queue_free()
	if fmod(clock, 60.0) < 0.016:
		at("  ..%s%s" % [" paused" if get_tree().paused else "", " cutscene" if Story.in_cutscene else ""])

## The bot only walks. Where the way goes over a gap and on at the same height, jump it.
func _hop() -> void:
	if not bot.active or not player.motor.on_ground or bot.goal == Vector3.INF or bot._path.is_empty():
		return
	var ahead := (bot._path[0] - player.global_position) * Vector3(1, 0, 1)
	if ahead.length() < 0.6 or bot._path[0].y < player.global_position.y - 1.2:
		return
	var from := player.global_position + ahead.normalized() * 0.55 + Vector3.UP * 0.4
	if not player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6, Layers.WORLD)):
		bot.tap("jump")

## Held up for a second: do what a person does, try the door, then climb.
func _push() -> void:
	if not bot.active or bot.goal == Vector3.INF or Story.in_cutscene or player.global_position.distance_to(_held_at) > 0.7:
		_held_at = player.global_position
		_held = 0
		return
	_held += 1
	if _held % 60 == 40:
		bot.tap("use", 0.3)
	elif _held % 60 == 0:
		bot.tap("jump")

func _wait(seconds: float) -> void:
	var until := clock + seconds
	while clock < until:
		await _tick()

func _grant(step: Array) -> void:
	if step[2]:
		var node := level.get_node_or_null("Play/" + step[2])
		if node is Interactable:
			(node as Interactable).use(player)
	if step[3]:
		Game.set_flag(StringName(step[3]))
	if step[0] == "!brood":
		var fight: EncounterZone = level.get_node("Play/BroodFight")
		for e: Node in fight.get_children():
			if e is Brood:
				e.queue_free()
		level.call(&"_brood_dead")
	if step[0] == "!wound":
		level.call(&"_hide", ["Trunk", "Shell"])

func _step(step: Array) -> void:
	var goal: Vector3 = step[1]
	bot.goal = goal
	var time := 0.0
	var spot := player.global_position
	var stuck := 0.0
	var shoves := 0
	while not deaths:
		await _tick()
		if Story.in_cutscene:
			continue
		var delta := 1.0 / Engine.physics_ticks_per_second
		time += delta
		var left := player.global_position.distance_to(goal)
		# Stuck is not getting anywhere at all; a way round may lead away from the goal
		if player.global_position.distance_to(spot) > 2.0 or Game.in_combat():
			spot = player.global_position
			stuck = 0.0
		stuck += delta
		if left < 2.4 and not Game.in_combat():
			break
		if stuck > 8.0:
			# On to the next corner, so that one bad step does not hide the rest of the way; three on one leg and it is given up
			shoves += 1
			var on: Vector3 = goal if shoves > 3 or bot._path.is_empty() else bot._path[mini(1, bot._path.size() - 1)]
			print("WALK   STUCK at %s, %.1f m from '%s'; moved to %s" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0], on.snapped(Vector3.ONE * 0.1)])
			player.global_position = on + Vector3.UP * 0.4
			stuck = 0.0
		if time > 240.0:
			print("WALK   gave up on '%s' after 240 s; hunting: %s" % [step[0], get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s %s" % [e.name, e.global_position.snapped(Vector3.ONE)])])
			break
	_grant(step)
	await _wait(0.4)
	at("reached %-14s in %3.0f s" % [step[0], time])

func _updraught() -> void:
	bot.goal = Vector3(-68.5, 8.4, -10.6)
	var top := 0.0
	for i in 60 * 25:
		await _tick()
		top = maxf(top, player.global_position.y)
		if player.global_position.y > 33.5 and player.is_on_floor():
			break
	at("updraught, highest %.1f" % top)
	bot.goal = Vector3.INF

func _brood() -> void:
	var fight: EncounterZone = level.get_node("Play/BroodFight")
	var until := clock + 600.0
	var said := 0.0
	bot.goal = Vector3(0, 0, 23.5)
	while clock < until and not deaths and not Game.flag(&"l5_brood_dead"):
		await _tick()
		if calm and fight.running and is_instance_valid(Game.boss) and clock > said + 12.0:
			# Not a fight, only the order of things: knock a phase off her now and then
			(Game.boss as Enemy).take_hit(Hit.make(400.0, &"bullet", player, (Game.boss as Enemy).global_position, Vector3.UP, 1.0))
		if clock > said + 12.0:
			said = clock
			at("  brood %s phase %s" % [str(snappedf(Game.boss.health, 1.0)) if is_instance_valid(Game.boss) else "-", str((Game.boss as Brood).phase) if is_instance_valid(Game.boss) and Game.boss is Brood else "-"])
	at("brood over")

func _wound() -> void:
	bot.goal = Vector3(12.6, 17, 7.3)
	player.global_position = Vector3(18, 17.2, 9)
	var pull: EnginePull = level.get_node("Play/ThePull")
	var rhythm: EngineRhythm = level.get_node("Play/TheCollar")
	var words: EngineWords = level.get_node("Play/Words")
	var chime: EngineChime = level.get_node("Play/LastChime")
	for i in 60 * 40:
		await _tick()
		if pull.enabled:
			break
	at("pull is on offer: %s" % pull.enabled)
	bot.active = false
	bot.release_all()
	player.global_position = Vector3(12.9, 17.05, 7.45)
	var t0 := clock
	Input.action_press(&"interact")
	var told := false
	var lost := 0
	while pull.enabled and clock < t0 + 60.0:
		await _tick()
		_face(pull.global_position)
		if player.interact.target != pull and clock > t0 + 0.2:
			lost += 1
		if not told and clock > t0 + 4.0 and pull.done < 0.05:
			told = true
			var eye := player.view.aim_origin()
			var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, pull.use_point(), Layers.WORLD))
			print("WALK   progress %.2f armed %s pressed %s held %s need %.2f" % [player.interact.progress, player.interact._armed, Input.is_action_pressed(&"interact"), pull._held, pull.hold_time])
			at("  cannot hold it: %.2f m off, facing %.2f, controlled %s, target %s, blocked by %s at %.2f" % [eye.distance_to(pull.use_point()), player.view.forward().dot((pull.use_point() - eye).normalized()), player.controlled, player.interact.target, hit.collider if hit else null, hit.position.distance_to(pull.use_point()) if hit else 0.0])
	Input.action_release(&"interact")
	at("pulled in %.1f s, done %.2f, lost hold for %d ticks" % [clock - t0, pull.done, lost])
	t0 = clock
	if pull.enabled:
		pull.done = 1.0
	while not rhythm.active and clock < t0 + 60.0:
		await _tick()
	at("silence lasted %.1f s, beating %s" % [clock - t0, WorldFx.current.beating])
	for i in 3:
		rhythm.strike(rhythm.global_position)
		at("  stroke %d counted %d" % [i + 1, rhythm.count])
		if i < 2:
			await _wait(9.3)
	t0 = clock
	while words.at < 0 and clock < t0 + 30.0:
		await _tick()
	player.global_position = chime.to_global(Vector3(0.0, 0.1, 1.5))
	var rung: Array[StringName] = []
	chime.struck.connect(func(note: StringName) -> void: rung.append(note))
	await _wait(0.5)
	for note: StringName in EngineVoice.NOTES + ([&"D"] as Array[StringName]):
		_face((chime.get_node("Lug%d" % EngineVoice.NOTES.find(note)) as Node3D).global_position)
		await _wait(0.2)
		Input.action_press(&"interact")
		await _wait(0.1)
		Input.action_release(&"interact")
		await _wait(0.3)
	at("  rang by hand, from where one stands: %s" % [rung])
	for k in 6:
		if words.at < 0:
			break
		var word: StringName = EngineWords.ORDER[words.at]
		for note in Phrases.notes(word):
			chime.strike(EngineVoice.NOTES.find(note))
			await _wait(0.6)
		at("  said %s" % word)
		while words.busy:
			await _tick()
	t0 = clock
	while not Game.flag(&"l5_answered") and clock < t0 + 30.0:
		await _tick()
	at("she answered after %.1f s, beating %s" % [clock - t0, WorldFx.current.beating])
	bot.active = true

func _face(point: Vector3) -> void:
	var to: Vector3 = point - player.view.aim_origin()
	player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func _escape() -> void:
	var escape: EngineEscape = level.get_node("Play/TheEscape")
	var t0 := clock
	while not escape.running and clock < t0 + 20.0:
		await _tick()
	var way := escape._path
	var next := 0
	t0 = clock
	var since := clock
	while next < way.size() and not deaths and not Game.flag(&"l5_out") and clock < t0 + 420.0:
		bot.goal = way[next]
		await _tick()
		var gap := player.global_position - way[next]
		if Vector2(gap.x, gap.z).length() < 3.2 and absf(gap.y) < 4.5:
			at("  way %2d after %3.0f s, water %.0f m below" % [next, clock - t0, player.global_position.y - escape.sea])
			next += 1
			since = clock
		elif clock > since + 16.0:
			print("WALK   STUCK at %s on the way to %d %s" % [player.global_position.snapped(Vector3.ONE * 0.1), next, way[next]])
			player.global_position = way[next] + Vector3.UP * 0.4
			since = clock
	at("escape took %.0f s, out %s" % [clock - t0, Game.flag(&"l5_out")])

func _aboard() -> void:
	bot.goal = Vector3(-107, 157, -174)
	for i in 60 * 60:
		await _tick()
		if player.global_position.distance_to(bot.goal) < 3.0:
			break
	at("at the rope")
	(level.get_node("Play/RopeUse") as Interactable).use(player)
	var t0 := clock
	while not level.finished and clock < t0 + 150.0:
		await _tick()
	at("LEVEL FINISHED %s, %.0f s after the rope" % [level.finished, clock - t0])
