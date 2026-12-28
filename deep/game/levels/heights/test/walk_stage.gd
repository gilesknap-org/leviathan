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
	["out by the beach", Vector3(-6, -1.4, 20), "", "", ""],
	["back to land", Vector3(-6, 0, 8), "", "", ""],
	["golf", Vector3(21, 0.6, -10.6), "", "", ""],
	["model village", Vector3(23.6, 0.6, -23.2), "", "puzzle_railway", "room"],
	["golf token", Vector3(26.7, 0.6, -22.3), "RailwayToken", "heights_token_golf", ""],
	["parade", Vector3(8, 0, -0.5), "", "heights_parade_done", "wait"],
	["back to the turnstile", Vector3(56, 0, 0), "", "", "gate"],
	["way out", Vector3(70, 0, 0), "", "", "finish"],
]

var clock := 0.0
var hurt := 0.0
var deaths := 0
## What foot.gd, walk.gd and the like end with: true until the stage has seen what it is there to see.
var fell_short := true
var _last := 100.0
## retry=1: a death is told and the walk goes on from the last save. More than so many at one save is a failure.
const LIVES := 6
## The step that was on its way when a save was made, and how often somebody died who had come from there.
var _step_at := {"": 0}
var _deaths_at := {}
var _doing := 0
var _dead := false
## honest=1: nothing moves the player, frees it, uses things for it or hands it anything. Keys and aim only; it stops where it sticks.
var honest := false
var failed := false

var _last_at := Vector3.INF
var _moved := 0

## Tells of anything that moves the player further in a frame than legs, a fall, a step up or a boat could: the level's own put-back rule, too.
func _physics_process(_delta: float) -> void:
	if not honest or not is_instance_valid(Game.level) or not is_instance_valid(Game.level.player):
		return
	if _dead:
		_last_at = Vector3.INF
		return
	var at := player_at()
	if _last_at != Vector3.INF and at.distance_to(_last_at) > 0.7:
		_moved += 1
		print("WALK   MOVED %.2f m in one frame, from %s to %s" % [at.distance_to(_last_at), _last_at.snapped(Vector3.ONE * 0.01), at.snapped(Vector3.ONE * 0.01)])
	_last_at = at

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1", level = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	honest = opt.has("honest")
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
	if opt.has("dry"):
		kit.loaded = {rivet_gun = int(opt.dry)}
		kit.reserve = {rivets = 0}
	kit.flares = 2
	kit.current = &"rivet_gun"
	# bare=1: whoever never found the gun in Station Nine
	if opt.has("bare"):
		kit.weapons.erase(&"rivet_gun")
		kit.loaded = {}
		kit.reserve = {rivets = 0}
		kit.current = &"spanner"
	Game.loadout = kit
	get_tree().change_scene_to_file("res://levels/heights/heights.tscn")
	for i in 20:
		await get_tree().physics_frame
	Game.checkpoint_reached.connect(func() -> void:
		_step_at[Game.checkpoint_id] = _doing
		print("WALK   %5.0fs saved %s, %s" % [clock, Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: print("WALK   %5.0fs cutscene %s" % [clock, id]))
	var bot := _into_the_level(opt)
	var level: Level = Game.level
	var player := level.player
	if opt.has("tour"):
		Game.set_flag(&"heights_seen_sea")
		player.global_position = Vector3(57, 0.1, 0)
		await tour(player, bot, level)
		fell_short = false
		return
	var i := -1
	while i < mini(int(opt.to), STEPS.size() - 1):
		i += 1
		var step: Array = STEPS[i]
		if i < int(opt.from):
			if step[3]:
				Game.set_flag(StringName(step[3]))
			if i == 11:
				for id: String in ["FightUnder", "FightLove"]:
					(level.get_node("Play/" + id) as EncounterZone).load_state(true)
			continue
		if step[0] == opt.get("skip", ""):
			continue
		if i == int(opt.from) and i > 0 and not deaths:
			player.global_position = (STEPS[i - 1][1] as Vector3) + Vector3.UP * 0.2
			_step_at[""] = i
		_doing = i
		await _step(step, player, bot, level)
		if _dead and opt.has("retry"):
			bot = await _back_to_the_save(step[0], bot, opt)
			if not bot:
				return
			level = Game.level
			player = level.player
			i = _step_at.get(Game.checkpoint_id, _step_at[""])
			while STEPS[i][3] and Game.flag(STEPS[i][3]):
				i += 1
			print("WALK   %5.0fs BACK at the save '%s' after death %d, on to '%s', %s" % [clock, Game.checkpoint_id, deaths, STEPS[i][0], _state()])
			i -= 1
			continue
		if _dead or failed:
			print("WALK stopped at step %d, %s" % [i, "dead" if _dead else "honestly stuck"])
			return
	if honest:
		print("WALK   moved by something else %d times" % _moved)
	fell_short = int(opt.to) >= STEPS.size() - 1 and not level.finished
	print("WALK end %.0fs, hurt %d, deaths %d %s, finished %s" % [clock, hurt, deaths, _deaths_at, level.finished])

func _state() -> String:
	return "hp %d, rivets %s, injectors %d" % [Game.level.player.health, Game.loadout.reserve.get("rivets", 0), Game.loadout.injectors]

## This level's player, and a new bot for them: at the start, and after each death.
func _into_the_level(opt: Dictionary) -> Bot:
	var level: Level = Game.level
	var player := level.player
	player.invulnerable = opt.has("calm")
	_last = player.health
	_last_at = Vector3.INF
	_dead = false
	failed = false
	player.health_changed.connect(func(v: float) -> void: _note_health(v))
	player.died.connect(func(hit: Hit) -> void:
		_dead = true
		deaths += 1
		print("WALK   %5.0fs DIED at %s to %s" % [clock, player.global_position.snapped(Vector3.ONE * 0.1), (hit.source.get("id") if hit.source is Enemy else hit.source.name) if is_instance_valid(hit.source) else str(hit.kind)]))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: print("WALK   %5.0fs fight %s, %s" % [clock, zone.name, _state()]))
		zone.completed.connect(func() -> void: print("WALK   %5.0fs won %s, %s" % [clock, zone.name, _state()]))
	var bot := Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.seed) + deaths)
	add_child(bot)
	return bot

## What "Try again" does on the death screen. Null if this was the end of the walk.
func _back_to_the_save(title: String, bot: Bot, opt: Dictionary) -> Bot:
	var save := Game.checkpoint_id
	_deaths_at[save] = _deaths_at.get(save, 0) + 1
	if _deaths_at[save] > LIVES:
		print("WALK FAILED: died %d times after the save %s, the last time on the way to '%s'" % [_deaths_at[save], save, title])
		return null
	bot.release_all()
	bot.queue_free()
	await get_tree().create_timer(2.0).timeout
	await Game.retry()
	for i in 20:
		await get_tree().physics_frame
	return _into_the_level(opt)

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
	var shortest := INF
	var stuck := 0.0
	var still := 0.0
	var aside := 0
	var was := player_at()
	while true:
		await _tick()
		var delta := 1.0 / Engine.physics_ticks_per_second
		if _dead:
			return
		if Story.in_cutscene:
			continue
		time += delta
		var left := player.global_position.distance_to(goal)
		# Round a corner it goes away from there for a while
		var along := _way_left(player, bot) if honest else left
		if honest and along < shortest - 0.3:
			shortest = along
			stuck = 0.0
		if left < best - 0.3 or Game.in_combat():
			best = minf(best, left)
			stuck = 0.0
		stuck += delta
		# In the lake a jump only keeps it afloat, off the path along the bottom
		if honest:
			# Nobody after it: it walks on past the ones it only hears below the floor or sees across the water, as anyone would. The bot's own
			# rule is to keep its distance from them, and out of rivets it did that for ever.
			if not Game.in_combat():
				bot._known.clear()
				bot._target = null
			_hop(player, bot)
			if HeightsGround.RANGE.has_point(player_at()) and not Game.in_combat():
				await _over_the_counter(player, bot)
				if failed or _dead:
					return
			still += delta
			if player_at().distance_to(was) > 0.4 or Game.in_combat():
				was = player_at()
				still = 0.0
			elif still > 1.5:
				aside += 1
				still = 0.0
				await _step_aside(bot, aside)
			if stuck > 20.0 or time > 300.0:
				print("WALK   STUCK at %s, %.1f m from '%s', path %s" % [player.global_position.snapped(Vector3.ONE * 0.01), left, step[0], bot._path.slice(0, 4)])
				print("WALK   %s, in combat %s, rivets %d, minding %s, swan %.1f m off, keys %s" % ["time up" if time > 300.0 else "no nearer for 20 s", Game.in_combat(), int(Game.loadout.reserve.get("rivets", 0)), "%s at %s, hunting %s" % [bot._target.id, bot._target.global_position.snapped(Vector3.ONE * 0.1), bot._target.is_hunting()] if is_instance_valid(bot._target) else "nobody", (get_tree().get_first_node_in_group(&"heights_swans") as HeightsSwans).nearest(player.global_position).global_position.distance_to(player.global_position), bot._down.keys()])
				failed = true
				return
		elif stuck > 0.7 and fmod(stuck, 0.8) < 0.017 and (not player.motor.water or fmod(stuck, 8.0) > 5.0):
			bot.tap("jump")
		if left < 1.7 and not Game.in_combat():
			break
		if stuck > 14.0 and not honest:
			print("WALK   STUCK at %s, %.1f m from '%s'; moved there" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0]])
			player.global_position = goal + Vector3.UP * 0.3
			best = INF
			stuck = 0.0
		if time > 240.0 and not honest:
			print("WALK   gave up on '%s' after 240 s, at %s, in combat %s" % [step[0], player.global_position.snapped(Vector3.ONE * 0.1), Game.in_combat()])
			break
	if step[4] == "room":
		await _railway(player, bot, level)
	if step[0] == "gallery" and not Game.loadout.has_weapon(&"rivet_gun"):
		if not await _press(player, bot, level.get_node("Play/GalleryGun") as Interactable):
			failed = true
			return
		print("WALK   the gun from the counter, loaded %d, rivets %d" % [player.arsenal.loaded(&"rivet_gun"), Game.loadout.reserve.rivets])
	if step[2]:
		var node := level.get_node_or_null("Play/" + step[2])
		if honest:
			if not await _press(player, bot, node as Interactable):
				failed = true
				return
		elif node is Interactable and (node as Interactable).can_use(player):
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
		"gate":
			var gate := level.get_node("Play/Gate") as HeightsGate
			var t := 0.0
			while not gate.open and t < 20.0:
				await _tick()
				t += 1.0 / 60.0
			print("WALK   the gate is %s after another %.1f s" % ["open" if gate.open else "STILL SHUT", t])
		"finish":
			await _straight(player, bot, Vector3(82, 0, 0))
			print("WALK   on foot as far as %s" % player_at().snapped(Vector3.ONE * 0.1))
			bot.goal = Vector3.INF
			var t := 0.0
			while not level.finished and t < 40.0:
				await _tick()
				t += 1.0 / 60.0
			print("WALK %5.0fs %s, at %s" % [clock, "LEVEL FINISHED" if level.finished else "the level did not end", player.global_position.snapped(Vector3.ONE * 0.1)])
	for i in 10:
		await _tick()
	if _dead:
		return
	print("WALK %5.0fs reached %-13s in %3.0f s  hp %3d%s" % [clock, step[0], time, player.health, "" if not step[3] or Game.flag(step[3]) else "  FLAG %s MISSING" % step[3]])

## A ledge in the way, higher than a step: press jump, as anyone would who sees it. Every such place is printed once.
var _hops: Array[Vector3] = []
var _hop_wait := 0.0
func _hop(player: Player, bot: Bot) -> void:
	_hop_wait -= 1.0 / 60.0
	if _hop_wait > 0.0 or not player.motor.on_ground:
		return
	for p in bot._path.slice(0, 2):
		var off := p - player.global_position
		if off.y > 0.45 and Vector2(off.x, off.z).length() < 1.3:
			bot.tap("jump", 0.25)
			_hop_wait = 0.8
			if _hops.all(func(q: Vector3) -> bool: return q.distance_to(player.global_position) > 2.0):
				_hops.append(player.global_position)
				print("WALK   jumps at %s for a ledge %.2f m up at %s" % [player.global_position.snapped(Vector3.ONE * 0.01), off.y, p.snapped(Vector3.ONE * 0.01)])
			return

## How far it is still along the bot's own path.
func _way_left(player: Player, bot: Bot) -> float:
	if bot._path.is_empty():
		return INF
	var out := player.global_position.distance_to(bot._path[0])
	for i in range(1, bot._path.size()):
		out += bot._path[i].distance_to(bot._path[i - 1])
	return out + bot._path[-1].distance_to(bot.goal)

## Behind the gallery's counter after a fight: the walking map knows no way out of there, and anyone climbs back over it.
func _over_the_counter(player: Player, bot: Bot) -> void:
	var from := player_at()
	bot.active = false
	bot.release_all()
	var t := 0.0
	while player_at().z > HeightsGround.COUNTER and t < 15.0 and not _dead:
		# To the middle of it first, over the shelves
		var way := Vector3(31.0, 0, 29.8) - player_at() if player_at().z > 31.0 else Vector3.FORWARD
		player.view.set_facing(atan2(-way.x, -way.z), 0.0)
		if fmod(t, 1.0) < 0.017:
			Input.action_press(&"jump")
		Input.action_press(&"move_forward")
		if fmod(t, 1.0) > 0.3:
			Input.action_release(&"jump")
		await _tick()
		t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	failed = failed or t >= 15.0
	print("WALK   back over the counter: from %s to %s in %.1f s%s" % [from.snapped(Vector3.ONE * 0.1), player_at().snapped(Vector3.ONE * 0.1), t, ", COULD NOT" if t >= 15.0 else ""])
	bot.active = true

## Up against something and not a step further: one to the side, then a longer one to the other, by the keys like all the rest.
func _step_aside(bot: Bot, times: int) -> void:
	var key := &"move_left" if times % 2 else &"move_right"
	print("WALK   steps aside at %s, %s" % [player_at().snapped(Vector3.ONE * 0.01), key])
	bot.active = false
	bot.release_all()
	Input.action_press(key)
	for i in mini(20 + 15 * times, 90):
		await _tick()
	Input.action_release(key)
	bot.active = true

## tour=1: on foot to everything the level lays out, nearest first, by the same rules. Where it sticks it says so and starts again from the
## last place it reached.
func tour(player: Player, bot: Bot, level: Level) -> void:
	var left: Array = JSON.parse_string(FileAccess.get_file_as_string("user://heights_marks.json"))
	var back := player.global_position
	while left:
		left.sort_custom(func(a: Array, b: Array) -> bool: return Vector3(a[1], a[2] * 3.0, a[3]).distance_to(back * Vector3(1, 3, 1)) < Vector3(b[1], b[2] * 3.0, b[3]).distance_to(back * Vector3(1, 3, 1)))
		var m: Array = left.pop_front()
		var goal := Vector3(m[1], m[2], m[3])
		bot.goal = goal
		var t := 0.0
		var ok := false
		while t < 45.0:
			await _tick()
			t += 1.0 / 60.0
			_hop(player, bot)
			var off := goal - player.global_position
			if Vector2(off.x, off.z).length() < 1.6 and off.y > -1.0 and off.y < 2.0 and not Game.in_combat():
				ok = true
				break
		print("WALK   %s '%s' %s in %.0f s%s" % ["on foot to" if ok else "DID NOT REACH", m[0], goal, t, "" if ok else ", stopped at %s, path %s" % [player.global_position.snapped(Vector3.ONE * 0.01), bot._path.slice(0, 3)]])
		if ok:
			back = player.global_position
		else:
			player.global_position = back + Vector3.UP * 0.1

func _face(player: Player, at: Vector3) -> void:
	var to := at - player.view.aim_origin()
	player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

## Look at it, step up until the game offers it, and hold the use key until it has been used.
func _press(player: Player, bot: Bot, node: Interactable, step_up := true) -> bool:
	bot.active = false
	bot.release_all()
	var done := [false]
	var mark := func(_p: Player) -> void: done[0] = true
	if node:
		node.used.connect(mark)
	var t := 0.0
	var walked := 0.0
	while node and not done[0] and t < 10.0:
		_face(player, node.global_position if node is PuzzlePiece else node.use_point())
		var offered := player.interact.target == node
		if offered:
			Input.action_release(&"move_forward")
			Input.action_press(&"interact")
		else:
			Input.action_release(&"interact")
			if step_up and t > 0.4:
				Input.action_press(&"move_forward")
				walked += 1.0 / 60.0
		await _tick()
		t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	Input.action_release(&"interact")
	if is_instance_valid(node):
		node.used.disconnect(mark)
	for i in 6:
		await _tick()
	bot.active = true
	print("WALK   use key on %s: %s after %.1f s, %.1f s of walking up to it, at %s" % [node.name if is_instance_valid(node) else &"?", "worked" if done[0] else "NEVER OFFERED (%s)" % player.interact.target, t, walked, player_at().snapped(Vector3.ONE * 0.1)])
	return done[0]

## The railway as a player does it: stand at the table, look at the thing next_move() names, tap the use key.
func _solve_by_hand(player: Player, bot: Bot, room: Node3D, puzzle: QuietPuzzle) -> void:
	await _straight(player, bot, room.to_global(Vector3(-0.9, 0, -2.6)))
	bot.active = false
	for i in 60:
		if puzzle.is_solved:
			break
		await puzzle._until_still()
		var move := puzzle.next_move()
		if not move:
			for k in 20:
				await _tick()
			continue
		if not await _press(player, bot, move[0], false):
			failed = true
			return
		bot.active = false
	bot.active = true

## With real fights nobody waits for the last six.
func _short() -> bool:
	return int(Game.loadout.reserve.get("rivets", 0)) < (6 if Game.level.player.invulnerable else 20)

## Out of rivets, and none about: up to them with the spanner, instead of away from them for ever.
func _spanner(player: Player, bot: Bot) -> void:
	var dry := player.arsenal.loaded(&"rivet_gun") + int(Game.loadout.reserve.get("rivets", 0)) == 0
	bot._p = Bot.SKILLS[bot.skill].merged({range = 1.0}, true) if dry else Bot.SKILLS[bot.skill]

## Short of rivets: walk to what has been dropped, as anyone would. Whoever can be hurt does not leave an injector lying either.
func _fetch(bot: Bot) -> void:
	var near: Pickup
	var kinds: Array[StringName] = []
	if _short():
		kinds.append(&"rivets")
	if not Game.level.player.invulnerable and Game.loadout.injectors < 3:
		kinds.append(&"injector")
	for p: Pickup in Game.level.find_children("*", "Pickup", true, false):
		if StringName(p.kind) in kinds and absf(p.global_position.y - player_at().y) < 1.0 and p.global_position.distance_to(player_at()) < (near.global_position.distance_to(player_at()) if near else 14.0):
			near = p
	if not near:
		return
	bot.active = false
	bot.release_all()
	var t := 0.0
	while is_instance_valid(near) and t < 4.0:
		_face(Game.level.player, near.global_position + Vector3.UP)
		Input.action_press(&"move_forward")
		await _tick()
		t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	bot.active = true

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
	if honest:
		await _solve_by_hand(player, bot, room, puzzle)
	else:
		puzzle.solve()
	await _until("puzzle_railway", 150.0)
	print("WALK   solved %s; token shown after: %s" % [puzzle.is_solved, token.is_visible_in_tree()])

## Into a room the navigation mesh does not know: face it and walk.
func _straight(player: Player, bot: Bot, to: Vector3) -> void:
	bot.active = false
	bot.release_all()
	var t := 0.0
	while player.global_position.distance_to(to) > 1.0 and t < 12.0 and not Game.level.finished:
		var way := to - player.global_position
		player.view.set_facing(atan2(-way.x, -way.z), 0.0)
		Input.action_press(&"move_forward")
		await _tick()
		t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	if t >= 12.0:
		failed = honest
		print("WALK   could not walk straight to %s, stopped at %s" % [to, player.global_position.snapped(Vector3.ONE * 0.1)])
	bot.active = true

func _until(flag: String, limit: float) -> void:
	var t := 0.0
	var bot := get_children().filter(func(n: Node) -> bool: return n is Bot)[0] as Bot
	var still := 0.0
	var was := player_at()
	while not Game.flag(flag) and t < limit and not _dead:
		await _tick()
		if honest and bot.active and fmod(t, 2.0) < 0.017:
			await _fetch(bot)
			if not Game.level.player.invulnerable:
				_spanner(Game.level.player, bot)
		t += 1.0 / 60.0
		still += 1.0 / 60.0
		if not honest:
			_help_yourself()
		if player_at().distance_to(was) > 1.0:
			was = player_at()
			still = 0.0
		if not honest and still > 1.5 and bot.active and fmod(still, 0.8) < 0.017:
			bot.tap("jump")
		if fmod(t, 40.0) < 0.017 and t > 1.0:
			print("WALK     %3.0f s: player %s hp %d, hunting: %s" % [t, player_at().snapped(Vector3.ONE * 0.1), Game.level.player.health, get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s %s hp %d" % [e.name, e.global_position.snapped(Vector3.ONE * 0.1), e.health])])
	print("WALK   waited %.0f s for %s" % [t, flag])
	if honest and not Game.flag(flag):
		failed = true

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
