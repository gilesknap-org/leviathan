extends Node
# Steps: [name, where to go, what to use there (node under Play), flag that must be set to move on, extra].

const T := 3.4
const STEPS := [
	["gate", Vector3(57, 0, 0), "", "heights_seen_sea", ""],
	["promenade", Vector3(28, 0, 0.6), "", "", ""],
	["pier", Vector3(18, 0.6, 18), "", "", ""],
	["gallery", Vector3(32, 0.6, 27.2), "GalleryGame", "heights_arcade_done", "shoot"],
	["arcade token", Vector3(20.5, 0.6, 39.4), "TokenArcade", "heights_token_arcade", ""],
	["pier back", Vector3(18, 0.6, 18), "", "", ""],
	["tea room", Vector3(-7, 0, -9), "", "", ""],
	["wheel", Vector3(-36, 0, 6.4), "", "", ""],
	["lever", Vector3(-36, 0, 7.6), "Wheel/Lever", "saved_dobbs", "hold"],
	["tower", Vector3(-12.2, 1.4, 29), "", "", ""],
	["jetty", Vector3(-12, -0.2, 16), "", "", ""],
	["lake token", Vector3(-34, 0.19, 36.2), "TokenLake", "heights_token_lake", ""],
	["back to land", Vector3(-12, 0, 8), "", "", ""],
	["golf", Vector3(21, 0.6, -10.6), "", "", ""],
	["model village", Vector3(23.6, 0.6, -23.2), "", "puzzle_railway", "room"],
	["golf token", Vector3(26.7, 0.6, -22.3), "RailwayToken", "heights_token_golf", ""],
	["parade", Vector3(8, 0, -0.5), "", "heights_parade_done", "wait"],
	["slot", Vector3(3, 3.4, -25.6), "TokenSlot", "heights_paid", ""],
	["cable car", Vector3(6, 3.4, -27.6), "", "", "finish"],
]

var clock := 0.0
var hurt := 0.0
var deaths := 0
var _last := 100.0

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1", level = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://walk_heights_%s_%s_%s_%s.json" % [opt.from, opt.seed, opt.skill, opt.level]
	SaveFile.erase()
	seed(int(opt.seed))
	Game.difficulty = int(opt.level)
	Game.level_id = &"heights"
	var kit := Loadout.new()
	kit.weapons.append_array([&"spanner", &"rivet_gun"])
	kit.loaded = {rivet_gun = 12}
	kit.reserve = {rivets = 48}
	kit.injectors = 2
	kit.flares = 2
	kit.current = &"rivet_gun"
	Game.loadout = kit
	get_tree().change_scene_to_file("res://levels/heights/heights.tscn")
	for i in 20:
		await get_tree().physics_frame
	var level: Level = Game.level
	var player := level.player
	player.invulnerable = opt.has("calm")
	player.health_changed.connect(func(v: float) -> void: _note_health(v))
	player.died.connect(func(hit: Hit) -> void: print("WALK   died at %s to %s" % [player.global_position.snapped(Vector3.ONE * 0.1), hit.source.name if is_instance_valid(hit.source) else hit.kind]); deaths += 1)
	Story.cutscene_started.connect(func(id: StringName) -> void: print("WALK   %5.0fs cutscene %s" % [clock, id]))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: print("WALK   %5.0fs fight %s, hp %d, rivets %s" % [clock, zone.name, player.health, Game.loadout.reserve.get("rivets", 0)]))
		zone.completed.connect(func() -> void: print("WALK   %5.0fs won %s, hp %d, rivets %s injectors %d" % [clock, zone.name, player.health, Game.loadout.reserve.get("rivets", 0), Game.loadout.injectors]))
	var bot := Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.seed))
	add_child(bot)
	for i in STEPS.size():
		var step: Array = STEPS[i]
		if i > int(opt.to):
			break
		if i < int(opt.from):
			if step[3]:
				Game.set_flag(StringName(step[3]))
			if i == 11:
				for id: String in ["FightUnder", "FightLove"]:
					(level.get_node("Play/" + id) as EncounterZone).load_state(true)
			continue
		if i == int(opt.from) and i > 0:
			player.global_position = (STEPS[i - 1][1] as Vector3) + Vector3.UP * 0.2
		await _step(step, player, bot, level)
		if deaths:
			print("WALK stopped: dead at step %d" % i)
			return
	print("WALK end %.0fs, hurt %d, deaths %d, finished %s" % [clock, hurt, deaths, level.finished])

func _note_health(v: float) -> void:
	hurt += maxf(_last - v, 0.0)
	_last = v

func _tick() -> void:
	await get_tree().physics_frame
	clock += 1.0 / Engine.physics_ticks_per_second

func _step(step: Array, player: Player, bot: Bot, level: Level) -> void:
	var goal: Vector3 = step[1]
	bot.goal = goal
	var time := 0.0
	var best := INF
	var stuck := 0.0
	while true:
		await _tick()
		var delta := 1.0 / Engine.physics_ticks_per_second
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
		# In the lake a jump only keeps it afloat, off the path along the bottom
		if stuck > 0.7 and fmod(stuck, 0.8) < 0.017 and (not player.motor.water or fmod(stuck, 8.0) > 5.0):
			bot.tap("jump")
		if left < 1.7 and not Game.in_combat():
			break
		if stuck > 14.0:
			print("WALK   STUCK at %s, %.1f m from '%s'; moved there" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0]])
			player.global_position = goal + Vector3.UP * 0.3
			best = INF
			stuck = 0.0
		if time > 240.0:
			print("WALK   gave up on '%s' after 240 s, at %s, in combat %s" % [step[0], player.global_position.snapped(Vector3.ONE * 0.1), Game.in_combat()])
			break
	if step[4] == "room":
		await _railway(player, bot, level)
	if step[2]:
		var node := level.get_node_or_null("Play/" + step[2])
		if node is Interactable and (node as Interactable).can_use(player):
			if player.view.global_position.distance_to((node as Node3D).global_position) > 3.4:
				print("WALK   %s is out of reach, %.1f m" % [step[2], player.view.global_position.distance_to((node as Node3D).global_position)])
			(node as Interactable).use(player)
		else:
			print("WALK   cannot use %s (%s)" % [step[2], node])
	match step[4]:
		"room":
			await _straight(player, bot, goal)
		"shoot":
			await _shoot(player, bot, level)
			await _until(step[3], 200.0)
		"hold":
			bot.active = false
			await _until(step[3], 90.0)
			bot.active = true
		"wait":
			await _until(step[3], 420.0)
		"finish":
			await _straight(player, bot, Vector3(6, 3.4, -31.4))
			print("WALK   on foot as far as %s" % player_at().snapped(Vector3.ONE * 0.1))
			bot.goal = Vector3.INF
			var t := 0.0
			while not level.finished and t < 40.0:
				await _tick()
				t += 1.0 / 60.0
			print("WALK %5.0fs %s; the car took them to %s" % [clock, "LEVEL FINISHED" if level.finished else "the level did not end", player.global_position.snapped(Vector3.ONE * 0.1)])
	for i in 10:
		await _tick()
	print("WALK %5.0fs reached %-13s in %3.0f s  hp %3d%s" % [clock, step[0], time, player.health, "" if not step[3] or Game.flag(step[3]) else "  FLAG %s MISSING" % step[3]])

## Through the door of the real puzzle room to its table, and let it be solved move by move.
func _railway(player: Player, bot: Bot, level: Level) -> void:
	var room := level.get_node("Play/Puzzle_railway") as PuzzleRoom
	var puzzle := room.get_child(0) as QuietPuzzle
	if not puzzle:
		print("WALK   no real railway puzzle here")
		return
	await _straight(player, bot, room.to_global(Vector3(0, 0, -1.2)))
	print("WALK   inside at %s, floor %.3f above the door sill, room occupied %s" % [player_at().snapped(Vector3.ONE * 0.01), player_at().y - room.global_position.y, puzzle.occupied()])
	var token := level.get_node("Play/RailwayToken") as Node3D
	print("WALK   token shown before: %s; next move: %s" % [token.is_visible_in_tree(), puzzle.next_move()])
	puzzle.solve()
	await _until("puzzle_railway", 150.0)
	print("WALK   solved %s; token shown after: %s" % [puzzle.is_solved, token.is_visible_in_tree()])

## Into a room the navigation mesh does not know: face it and walk.
func _straight(player: Player, bot: Bot, to: Vector3) -> void:
	bot.active = false
	bot.release_all()
	var t := 0.0
	while player.global_position.distance_to(to) > 1.0 and t < 12.0:
		var way := to - player.global_position
		player.view.set_facing(atan2(-way.x, -way.z), 0.0)
		Input.action_press(&"move_forward")
		await _tick()
		t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	if t >= 12.0:
		print("WALK   could not walk straight to %s, stopped at %s" % [to, player.global_position.snapped(Vector3.ONE * 0.1)])
	bot.active = true

func _until(flag: String, limit: float) -> void:
	var t := 0.0
	var bot := get_children().filter(func(n: Node) -> bool: return n is Bot)[0] as Bot
	var still := 0.0
	var was := player_at()
	while not Game.flag(flag) and t < limit and not deaths:
		await _tick()
		t += 1.0 / 60.0
		still += 1.0 / 60.0
		_help_yourself()
		if player_at().distance_to(was) > 1.0:
			was = player_at()
			still = 0.0
		if still > 1.5 and bot.active and fmod(still, 0.8) < 0.017:
			bot.tap("jump")
		if fmod(t, 40.0) < 0.017 and t > 1.0:
			print("WALK     %3.0f s: player %s hp %d, hunting: %s" % [t, player_at().snapped(Vector3.ONE * 0.1), Game.level.player.health, get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s %s hp %d" % [e.name, e.global_position.snapped(Vector3.ONE * 0.1), e.health])])
	print("WALK   waited %.0f s for %s" % [t, flag])

## The bot never goes for what lies about, as anyone short of it would: when low, let it have what is a few steps away.
func _help_yourself() -> void:
	if fmod(clock, 1.5) > 0.017:
		return
	var short := int(Game.loadout.reserve.get("rivets", 0)) < 14
	for p: Pickup in Game.level.find_children("*", "Pickup", true, false):
		if p.dropped and p.global_position.distance_to(player_at()) < 6.0 and (short if p.kind == "rivets" else Game.loadout.injectors < 3):
			p.take(Game.level.player)

## A fair shot, not a perfect one: turns towards a duck, leads it, fires three times in two seconds.
func _shoot(player: Player, bot: Bot, level: Level) -> void:
	var g: HeightsGallery = level.get_node("Play/GalleryGame")
	bot.active = false
	var wait := 0.0
	var fired := 0
	while g.playing:
		await _tick()
		wait -= 1.0 / 60.0
		var eye := player.view.aim_origin()
		var pick: HeightsDuck
		for d: HeightsDuck in g._ducks:
			if d.down <= 0.0 and (not pick or d.worth > pick.worth) and absf(d.global_position.x - 32.0) < 4.0:
				pick = d
		if not pick:
			continue
		var v: float = HeightsGallery.LANES[pick.lane].v * 1.25
		var to := pick.global_position + Vector3(v * eye.distance_to(pick.global_position) / 55.0 + randf_range(-0.12, 0.12), 0.12, 0) - eye
		player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		if wait < 0.5 and Input.is_action_pressed(&"fire"):
			Input.action_release(&"fire")
		if wait <= 0.0:
			Input.action_press(&"fire")
			wait = 0.62
			fired += 1
	Input.action_release(&"fire")
	bot.active = true
	print("WALK   gallery: %d points from %d shots" % [g.points, fired])

func player_at() -> Vector3:
	return Game.level.player.global_position
