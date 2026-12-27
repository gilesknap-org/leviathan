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
## What foot.gd, walk.gd and the like end with: true until the stage has seen what it is there to see.
var fell_short := true
var _deaths_at := {}
var calm := false
## trace=<file>: where the player's feet were, ten times a second
var trace: FileAccess
var player: Player
var level: Level
var bot: Bot
var _last := 100.0

func at(phase: String) -> void:
	print("WALK %5.0fs %s  at %s hp %d  beat %.1f" % [clock, phase, player.global_position.snapped(Vector3.ONE * 0.1), player.health, WorldFx.current.interval])

## pure=1: calm and honest, and the test never puts the player anywhere, opens, presses or strikes anything for them: keys only, no hook and no crawling.
## What cannot be passed so is called a BLOCK and ends the walk. Whatever does move the player a long way in one step is printed as MOVED.
var pure := false
var _was_at := Vector3.INF
## chime=x,y,z: where to stand at the irons, in place of in front of them
var aside := Vector3.INF
var lost := false

## honest=1: only what a player might arrive with, nothing given on the way, and the Brood Mother has to be shot. lance=1 adds the arc lance.
var honest := false
var _dry := false
## This leg on foot, a point every metre, and how far along it we have been.
var _route := PackedVector3Array()
var _along := 0
var _falls := 0
var fight: EncounterZone
var _least := 1 << 20
var _want: Pickup
var _want_time := 0.0
var _passed := {}
var _usual := {}

## Rounds for each gun, those in it included.
func rounds(gun: StringName) -> int:
	return player.arsenal.loaded(gun) + player.arsenal.reserve(gun)

func stock() -> String:
	return "rivets %d shells %d injectors %d" % [rounds(&"rivet_gun"), rounds(&"breacher"), Game.loadout.injectors]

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
	pure = opt.has("pure")
	lost = opt.has("lost")
	if opt.has("chime"):
		var v: PackedFloat64Array = str(opt.chime).split_floats(",")
		aside = Vector3(v[0], v[1], v[2])
	calm = calm or pure
	honest = opt.has("honest") or pure
	if honest:
		# As one may arrive: rounds in the guns are part of the count, and the arc lance lay on only one of three ways through the Cisterns
		var kit := Loadout.new()
		for id: StringName in [&"spanner", &"rivet_gun", &"breacher", &"grapple"] + ([&"arc_lance"] if opt.has("lance") else []):
			kit.give_weapon(id)
		kit.current = &"rivet_gun"
		kit.loaded = {rivet_gun = 12, breacher = 2}
		kit.reserve = {rivets = int(opt.get("rivets", "36")) - 12, shells = int(opt.get("shells", "6")) - 2}
		kit.injectors = 1
		kit.flares = 2
		Game.loadout = kit
	Game.checkpoint_reached.connect(func() -> void:
		if _mercy:
			_mercy = false
			player.invulnerable = calm
		at("SAVED %s, %s" % [Game.checkpoint_id.get_file(), stock()]))
	Game.item_taken.connect(func(_id: StringName, text: String) -> void: at("  took %s, now %s" % [text, stock()]))
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 30:
		await get_tree().physics_frame
	Story.cutscene_started.connect(func(id: StringName) -> void: at("cutscene %s" % id))
	_arm(opt)
	var names: Array = STEPS.map(func(s: Array) -> String: return s[0])
	var first := names.find(opt.from)
	var last := names.find(opt.to)
	var i := -1
	while i < last:
		i += 1
		var step: Array = STEPS[i]
		if i < first:
			_grant(step)
			continue
		if i == first and i > 0 and not deaths:
			var before := i - 1
			while STEPS[before][1] == Vector3.INF:
				before -= 1
			player.global_position = (STEPS[before][1] as Vector3) + Vector3.UP * 0.3
			player.reset_physics_interpolation()
			await _wait(1.0)
		if honest and step[0] == "!wound":
			(bot as CarefulBot).careful = false
		if (step[0] as String).begins_with("!"):
			await call("_" + (step[0] as String).substr(1))
		else:
			await _step(step)
		if _blocked:
			print("WALK stopped: BLOCK at '%s'" % step[0])
			break
		if _dead:
			_deaths_at[Game.checkpoint_id] = _deaths_at.get(Game.checkpoint_id, 0) + 1
			# lives=: so many deaths in all. retry=1: up to six after one save, and nobody is spared any of them
			if _deaths_at[Game.checkpoint_id] > 6 if opt.has("retry") else deaths > int(opt.get("lives", "0")):
				print("WALK stopped: dead at '%s', deaths %s" % [step[0], _deaths_at])
				break
			i = await _again(opt) - 1
			first = 0
			continue
		if step[3] and not Game.flag(step[3]):
			print("WALK   FLAG %s MISSING after %s" % [step[3], step[0]])
	fell_short = _blocked or _dead or last >= STEPS.size() - 1 and not level.finished
	print("WALK end %.0fs, hurt %d, deaths %d, falls put right %d" % [clock, hurt, deaths, _falls])

## The player and the bot of the level as it stands now: there is a new one of each after a death.
func _arm(opt: Dictionary) -> void:
	level = Game.level
	player = level.player
	fight = level.get_node("Play/BroodFight")
	player.invulnerable = calm or _mercy
	_last = player.health
	_dead = false
	_dry = false
	_want = null
	_passed.clear()
	_route.clear()
	player.health_changed.connect(func(v: float) -> void:
		hurt += maxf(_last - v, 0.0)
		_last = v)
	player.died.connect(func(hit: Hit) -> void:
		deaths += 1
		_dead = true
		at("DIED to %s" % ((hit.source.get("id") if hit.source is Enemy else hit.source.name) if hit and is_instance_valid(hit.source) else "?")))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void:
			_least = 1 << 20
			# unhealed=1: she is met with no injector left
			if zone == fight and opt.has("unhealed"):
				Game.loadout.injectors = 0
			at("  fight %s, %s" % [zone.name, stock()]))
		zone.completed.connect(func() -> void: at("  won %s, %s, lowest in between %d%%" % [zone.name, stock(), _least]))
	bot = load("res://levels/l5_engine/test/careful_bot.gd").new() if honest else Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.seed) + deaths)
	_usual = bot._p
	# On foot, crawling, and the ways that only the player can take
	bot._query.navigation_layers = 7
	if pure:
		(bot as CarefulBot).far = true
		# Its map shows neither the hooks nor the crawlways; the ways themselves are as they are
		for link: Node in level.get_node("Links").get_children():
			if link is NavigationLink3D and link.get_meta(&"kind", &"") in [&"grapple", &"crawl"]:
				(link as NavigationLink3D).enabled = false
	add_child(bot)
	# Only the way itself, with nobody on it
	if opt.has("alone"):
		level._nobody_left()

## What "Try again" does on the death screen. Five deaths on one save and the next stretch is walked unhurt, so that the saves after it are seen too.
func _again(opt: Dictionary) -> int:
	bot.release_all()
	bot.queue_free()
	await get_tree().create_timer(1.0).timeout
	await Game.retry()
	var save := Game.checkpoint_id.get_file()
	_tries = _tries + 1 if save == _save else 1
	_save = save
	if _tries >= 5 and not opt.has("retry"):
		_mercy = true
	_arm(opt)
	at("BACK at %s, try %d%s, %s" % [save, _tries + 1, " UNHURT FROM HERE" if _mercy else "", stock()])
	var next := 0
	for i in STEPS.size():
		if STEPS[i][3] and Game.flag(STEPS[i][3]) or STEPS[i][0] == PICK_UP.get(save, "") and (save != "NorthLedge" or Game.flag(&"l5_feed_3")):
			next = maxi(next, i + (1 if STEPS[i][3] else 0))
	if save == "ControlSafe" and Game.flag(&"l5_feed_1") and not Game.flag(&"l5_feed_3"):
		next = maxi(next, 11)
	return next

const PICK_UP := {"NorthLedge": "north ledge", "RingEdge": "ring"}
var _dead := false
var _blocked := false
var _turned := 0
var _mercy := false
var _tries := 0
var _save := ""

func _tick() -> void:
	await get_tree().physics_frame
	if pure:
		var now := player.global_position
		if _was_at != Vector3.INF and now.distance_to(_was_at) > 1.5:
			at("  MOVED %.1f m in one step from %s%s" % [now.distance_to(_was_at), _was_at.snapped(Vector3.ONE * 0.1), ", in a scene" if Story.in_cutscene else ""])
		_was_at = now
		_climbs()
	_hop()
	_push()
	if honest:
		_count()
	clock += 1.0 / Engine.physics_ticks_per_second
	if trace and Engine.get_physics_frames() % 6 == 0:
		var at_ := player.global_position
		trace.store_line("%.2f %.2f %.2f %.2f %d" % [clock, at_.x, at_.y, at_.z, int(player.motor.on_ground)])
	# It pressed "use" and got a bench or a note
	if get_tree().paused and is_instance_valid(level.hud._open):
		level.hud._open.queue_free()
	if fmod(clock, 60.0) < 0.016:
		at("  ..%s%s" % [" paused" if get_tree().paused else "", " cutscene" if Story.in_cutscene else ""])

func _lay_route(goal: Vector3) -> void:
	_along = 0
	_route.clear()
	var path := HANDS.path(player, goal, 5 if pure else 1)
	# Off the mapped ground the way begins somewhere above: from here to there, or the same fall counts at every step
	if path and path[0].distance_to(player.global_position) > 3.0:
		_route.append(player.global_position)
	for i in range(1, path.size()):
		for k in ceili(path[i - 1].distance_to(path[i])):
			_route.append(path[i - 1].move_toward(path[i], k))
	_route.append(goal if path.is_empty() or path[-1].distance_to(goal) > 3.0 else path[-1])

## A dodge over an edge: the way down is long, the way back longer, and neither says anything about the rounds. Back to the furthest point reached.
func _keep_to_the_way() -> void:
	if _route.is_empty():
		return
	for i in range(_along, mini(_along + 8, _route.size())):
		if _route[i].distance_to(player.global_position) < 2.0:
			_along = i
	if pure:
		if player.global_position.y < _route[_along].y - 5.0 and player.motor.on_ground:
			_falls += 1
			print("WALK   FELL from about %s to %s; on from there on foot" % [_route[_along].snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1)])
			_lay_route(_route[-1])
		return
	if player.global_position.y < _route[_along].y - 5.0 and not is_instance_valid(_want):
		_falls += 1
		_put_on_the_way(0)

func _put_on_the_way(ahead: int) -> void:
	assert(not pure)
	_along = mini(_along + ahead, _route.size() - 1)
	player.velocity = Vector3.ZERO
	player.global_position = _route[_along] + Vector3.UP * 0.3
	player.reset_physics_interpolation()

## Runs dry, and what a person does then: looks for more, and failing that goes in with the spanner.
func _count() -> void:
	_keep_to_the_way()
	if Engine.get_physics_frames() % 30 == 0 and not pure:
		for door: Door in level.find_children("*", "Door", true, false):
			if not door.is_open and not door.sealed and not door.locked() and door.global_position.distance_to(player.global_position) < 2.4:
				door.open()
	var left := rounds(&"rivet_gun") + rounds(&"breacher")
	# A shell does the work of six rivets or so; full pockets are 72 and 18
	_least = mini(_least, roundi(100.0 * (rounds(&"rivet_gun") + 6.0 * rounds(&"breacher")) / 180.0))
	if (left == 0) != _dry:
		_dry = left == 0
		at("DRY, fighting: %s, %s" % [Game.in_combat(), stock()] if _dry else "no longer dry, %s" % stock())
		bot._p = _usual.duplicate()
		if _dry:
			bot._p.range = 1.0

## People pick up what lies about: turn aside for anything useful within a dozen metres, and further when the guns are empty.
func _errand(goal: Vector3) -> Vector3:
	# A person who sees the last rounds go looks for more before the click
	var low := rounds(&"rivet_gun") + (0 if fight.running else 6 * rounds(&"breacher")) < 12
	if honest:
		(bot as CarefulBot).fetching = is_instance_valid(_want) and _want_time > 0.0 and low
	if not honest or _pressed() and not low:
		return goal
	_want_time -= 1.0 / Engine.physics_ticks_per_second
	if is_instance_valid(_want) and _want_time > 0.0:
		return _want.global_position
	_want = null
	if Engine.get_physics_frames() % 20 and player.global_position.distance_to(goal) > 2.4:
		return goal
	var map := player.get_world_3d().navigation_map
	for p: Pickup in level.find_children("*", "Pickup", true, false):
		if StringName(p.kind) not in Pickup.AUTO or low and p.kind not in ["rivets", "shells"] or _passed.has(p) or p.global_position.distance_to(player.global_position) > (30.0 if low else 12.0):
			continue
		var path := NavigationServer3D.map_get_path(map, player.global_position, p.global_position, true, 5 if low else 1)
		var far := 0.0
		for i in range(1, path.size()):
			far += path[i].distance_to(path[i - 1])
		if path and far < (45.0 if low else 20.0) and path[-1].distance_to(p.global_position) < 2.2:
			_want = p
			_want_time = 12.0 if low else 7.0
			_passed[p] = true
			return p.global_position
	return goal

## What is awake on the far side of the heart does not keep anybody from walking on.
func _fighting() -> bool:
	return _pressed() if honest else Game.in_combat()

## Somebody close enough to matter.
func _pressed() -> bool:
	return get_tree().get_nodes_in_group(&"enemy").any(func(e: Enemy) -> bool: return e.alive and e.is_hunting() and e.hostile_to_player() and e.global_position.distance_to(player.global_position) < 16.0)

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

## Goes up to it, looks at it and holds the key.
func _press(node: Node3D, done: Callable, limit := 8.0) -> bool:
	var was := bot.active
	bot.active = false
	bot.release_all()
	var until := clock + limit
	var pressing := 0.0
	while not done.call() and clock < until and not _dead:
		await _tick()
		_face(node.call(&"use_point"))
		if player.interact.target == node:
			Input.action_release(&"move_forward")
			# A tap for what needs a tap, held on for the rest
			pressing += 1.0 / 60.0
			if pressing > 0.1:
				Input.action_press(&"interact")
			if pressing > float(node.get("hold_time")) + 0.6:
				Input.action_release(&"interact")
				pressing = 0.0
		else:
			pressing = 0.0
			Input.action_release(&"interact")
			var gap: Vector3 = (node.call(&"use_point") as Vector3) - player.global_position
			if Vector2(gap.x, gap.z).length() > 1.0:
				Input.action_press(&"move_forward")
			else:
				Input.action_release(&"move_forward")
	Input.action_release(&"interact")
	Input.action_release(&"move_forward")
	bot.active = was
	return done.call()

## Through the next corners of the way with forward, sprint and jump alone.
func _hands_on(goal: Vector3, limit := 30.0) -> bool:
	var path := Array(HANDS.path(player, goal, 5))
	var corners: Array = []
	for p: Vector3 in path.slice(1):
		if corners.is_empty() or p.distance_to(corners[-1]) > 0.8:
			corners.append(p)
	corners = corners.slice(0, 40)
	var from := player.global_position
	# Where no way is known, or it begins out of reach or behind a wall (in an aisle too narrow for the map the nearest floor may be next door), off the edge of it: away from the heart, then towards it (up a ledge one stands behind), then all round
	if path.is_empty() or (path[0] as Vector3).distance_to(from) > 3.0 or _walled(from, path[0]) or (path[-1] as Vector3).distance_to(goal) > 2.5 and (path[-1] as Vector3).distance_to(from) < 3.0:
		var out := (from * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, [0, 4, 3, 5, 2, 6, 1, 7][_turned % 8] * PI / 4.0)
		_turned += 1
		corners = [from + out * 9.0]
		limit = 5.0
	bot.active = false
	bot.release_all()
	var made: int = await HANDS.run(_tick, player, corners, false, false, limit)
	bot.active = true
	print("WALK   hands from %s: %d of %d corners, now at %s" % [from.snapped(Vector3.ONE * 0.1), made, corners.size(), player.global_position.snapped(Vector3.ONE * 0.1)])
	return made == corners.size()

func _walled(from: Vector3, to: Vector3) -> bool:
	return not player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.6, to + Vector3.UP * 0.6, Layers.WORLD)).is_empty()

## What had been done before the step the walk starts at.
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
	if honest:
		_lay_route(goal)
	bot.goal = goal
	var time := 0.0
	var spot := player.global_position
	var stuck := 0.0
	var shoves := 0
	var nearest := INF
	var since := 0.0
	var far := 0.0
	while not _dead:
		await _tick()
		if Story.in_cutscene:
			continue
		var delta := 1.0 / Engine.physics_ticks_per_second
		time += delta
		bot.goal = _errand(goal)
		if bot.goal != goal:
			continue
		var left := player.global_position.distance_to(goal)
		# Stuck is not getting anywhere at all; a way round may lead away from the goal
		if player.global_position.distance_to(spot) > 2.0 or _fighting():
			spot = player.global_position
			stuck = 0.0
		stuck += delta
		if left < 2.4 and not _fighting() or fight.running:
			break
		if pure:
			var there := HANDS.path(player, goal, 5) if Engine.get_physics_frames() % 30 == 0 else PackedVector3Array()
			if there:
				far = 0.0
			for i in range(1, there.size()):
				far += there[i].distance_to(there[i - 1])
			if there and far < nearest - 1.0:
				nearest = far
				since = 0.0
			since = 0.0 if _fighting() else since + delta
			for door: Door in level.find_children("*", "Door", true, false) if Engine.get_physics_frames() % 30 == 0 else []:
				if not door.is_open and not door.locked() and not door.automatic and door.global_position.distance_to(player.global_position) < 2.4:
					var handle: Node3D = door._handles[0] if door._handles[0].global_position.distance_to(player.global_position) < door._handles[1].global_position.distance_to(player.global_position) else door._handles[1]
					at("  opens %s by hand: %s" % [door.name, await _press(handle, func() -> bool: return door.is_open, 4.0)])
			if since > (8.0 if shoves == 0 else 15.0):
				shoves += 1
				if shoves > 10:
					_blocked = true
					print("WALK   BLOCK at %s, %.1f m from '%s'" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0]])
					return
				print("WALK   no headway at %s towards '%s', %.0f m of way left" % [player.global_position.snapped(Vector3.ONE * 0.1), step[0], far])
				await _hands_on(goal)
				since = 0.0
				nearest = INF
			if time > 400.0:
				_blocked = true
				print("WALK   BLOCK? 400 s on '%s', at %s" % [step[0], player.global_position.snapped(Vector3.ONE * 0.1)])
				return
			continue
		# Moving, and getting no nearer: the bot jumps where the way turns and slides off sideways, again and again. By hand, then
		if honest:
			since = 0.0 if _fighting() else since + delta
			if Engine.get_physics_frames() % 30 == 0:
				var there := HANDS.path(player, goal, 1)
				far = 0.0
				for i in range(1, there.size()):
					far += there[i].distance_to(there[i - 1])
				if there and far < nearest - 1.0:
					nearest = far
					since = 0.0
			if since > 20.0 and player.motor.on_ground:
				print("WALK   no headway at %s towards '%s', %.0f m of way left" % [player.global_position.snapped(Vector3.ONE * 0.1), step[0], far])
				await _hands_on(goal)
				since = 0.0
				nearest = INF
				continue
		if stuck > 8.0:
			# On to the next corner, so that one bad step does not hide the rest of the way; three on one leg and it is given up
			shoves += 1
			if honest:
				print("WALK   held up at %s, %.1f m from '%s'" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0]])
				_put_on_the_way(3)
				stuck = 0.0
				continue
			var on: Vector3 = goal if shoves > 3 or bot._path.is_empty() else bot._path[mini(2, bot._path.size() - 1)]
			print("WALK   STUCK at %s, %.1f m from '%s'; moved to %s" % [player.global_position.snapped(Vector3.ONE * 0.1), left, step[0], on.snapped(Vector3.ONE * 0.1)])
			player.global_position = on + Vector3.UP * 0.4
			stuck = 0.0
		if time > (150.0 if honest else 240.0):
			print("WALK   gave up on '%s' after %.0f s; hunting: %s" % [step[0], time, get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s %s" % [e.name, e.global_position.snapped(Vector3.ONE)])])
			break
	_route.clear()
	if _dead:
		return
	if pure:
		if step[2]:
			var node: Node3D = level.get_node("Play/" + step[2])
			if not await _press(node, func() -> bool: return Game.flag(step[3]), 15.0):
				_blocked = true
				at("  BLOCK: cannot press %s" % step[2])
	else:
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
	var until := clock + (1200.0 if pure else 600.0)
	var said := 0.0
	var up := false
	var climbing := 0.0
	bot.goal = Vector3(0, 0, 23.5)
	# The bridge to the drill deck is away until she is dead
	_bridges(false)
	while clock < until and not _dead and not Game.flag(&"l5_brood_dead"):
		await _tick()
		bot.goal = _errand(Vector3(0, 0, 23.5) if not up else Vector3(22.3, 17, 9.4))
		if pure:
			# Up the ladder with eyes on the ladder, not on her
			up = is_instance_valid(Game.boss) and (Game.boss as Boss).phase == 3 and not (Game.boss as Brood)._moving
			var on_deck: bool = player.global_position.y > 16.8 and player.motor.on_ground and player.global_position.distance_to(Vector3(22.3, 17, 9.4)) < 14.0
			# Up there only with both feet on it, and off it only once well below it: not one and then the other on the last rung
			var below := up and (not on_deck if _below else player.global_position.y < 15.5 or player.global_position.distance_to(Vector3(22.3, 17, 9.4)) > 14.0)
			(bot as CarefulBot).fetching = below or (bot as CarefulBot).fetching
			if below != _below:
				_below = below
				at("  %s, %s" % ["on the way up to the drill deck" if below else "on the drill deck", stock()])
				climbing = 0.0
			# Standing where one means to stand, and she is not in view: a person turns their head to what is roaring at them
			bot.stare = Vector3.INF
			if is_instance_valid(Game.boss) and not is_instance_valid(bot._target) and not (bot as CarefulBot).fetching and player.global_position.distance_to(bot.goal) < 2.5:
				bot.stare = (Game.boss as Enemy).aim_point()
			climbing += 1.0 / 60.0
			if below and climbing > 40.0:
				climbing = 0.0
				await _hands_on(Vector3(22.3, 17, 9.4), 40.0)
		if honest and not pure and not up and is_instance_valid(Game.boss) and (Game.boss as Boss).phase == 3 and not (Game.boss as Brood)._moving:
			# Ladder and hooks are for hands. A person needs some ten seconds for them
			up = true
			await _wait(10.0)
			player.global_position = Vector3(22.3, 17.3, 9.4)
			at("  up on the drill deck, %s" % stock())
		elif not pure and up and player.motor.on_ground and player.global_position.y < 12.0:
			# Knocked off it: up again
			at("  off the deck, %s" % stock())
			await _wait(8.0)
			player.global_position = Vector3(24.0, 17.3, 14.0)
		if calm and not honest and fight.running and is_instance_valid(Game.boss) and clock > said + 12.0:
			# Not a fight, only the order of things: knock a phase off her now and then
			(Game.boss as Enemy).take_hit(Hit.make(400.0, &"bullet", player, (Game.boss as Enemy).global_position, Vector3.UP, 1.0))
		if clock > said + 12.0:
			said = clock
			at("  brood %s phase %s" % [str(snappedf(Game.boss.health, 1.0)) if is_instance_valid(Game.boss) else "-", str((Game.boss as Brood).phase) if is_instance_valid(Game.boss) and Game.boss is Brood else "-"])
			if honest and is_instance_valid(Game.boss) and Game.boss is Brood:
				at("    sacs %d, she is %.0f m off, she moves %s, %s" % [(Game.boss as Brood)._sacs_left(), player.global_position.distance_to(Game.boss.global_position), (Game.boss as Brood)._moving, stock()])
				var to := (Game.boss as Enemy).aim_point() - player.view.aim_origin()
				at("    she stands at %s, %.0f degrees off the eye, clear line %s, target %s" % [Game.boss.global_position.snapped(Vector3.ONE * 0.1), rad_to_deg(player.view.forward().angle_to(to)), AimAssist._clear(player, player.view.aim_origin(), (Game.boss as Enemy).aim_point()), is_instance_valid(bot._target)])
	bot.stare = Vector3.INF
	_bridges(true)
	at("brood over")

var _climbed := {}

## Every climb made, and every one that is refused only because there is a ceiling below the ledge. One line for each place.
func _climbs() -> void:
	var m := player.motor
	var here := str(player.global_position.snapped(Vector3.ONE * 2.0))
	if m.mode == PlayerMotor.Mode.MANTLE:
		if not _climbed.has("c" + here):
			_climbed["c" + here] = true
			print("WALK   climbs from %s to %s" % [m._mantle_from.snapped(Vector3.ONE * 0.1), m._mantle_to.snapped(Vector3.ONE * 0.1)])
		return
	if m.mode != PlayerMotor.Mode.WALK or not (m.held(&"jump") or m._buffer > 0.0) or _climbed.has("r" + here):
		return
	var dir := player.view.forward() * Vector3(1, 0, 1)
	if dir.length() < 0.1 or m._find_ledge(dir.normalized()) != Vector3.INF:
		return
	dir = dir.normalized()
	# As PlayerMotor._find_ledge was before it looked for ceilings
	var space := player.get_world_3d().direct_space_state
	var feet := player.global_position
	var wall := {}
	for y: float in [0.55, 1.1, 1.6]:
		wall = space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * y, feet + Vector3.UP * y + dir * (PlayerMotor.RADIUS + PlayerMotor.MANTLE_REACH), Layers.WORLD))
		if wall:
			break
	if not wall or absf((wall.normal as Vector3).y) > 0.35:
		return
	var over: Vector3 = wall.position + dir * 0.28
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, feet.y + PlayerMotor.MANTLE_MAX + 0.1, over.z), Vector3(over.x, feet.y + 0.45, over.z), Layers.WORLD))
	if not top or (top.normal as Vector3).y < 0.7:
		return
	var ledge: Vector3 = top.position + Vector3.UP * 0.02
	if m._fits(ledge, PlayerMotor.CROUCH_HEIGHT) and m._fits(Vector3(feet.x, ledge.y, feet.z), PlayerMotor.CROUCH_HEIGHT):
		_climbed["r" + here] = true
		print("WALK   REFUSED now: the climb from %s to %s, a ceiling between" % [feet.snapped(Vector3.ONE * 0.1), ledge.snapped(Vector3.ONE * 0.1)])

var _below := false

func _bridges(there: bool) -> void:
	if pure:
		for link: Node in level.get_node("Links").get_children():
			if link is NavigationLink3D and link.get_meta(&"kind", &"") == &"bridge":
				(link as NavigationLink3D).enabled = there

func _wound() -> void:
	bot.goal = Vector3(12.6, 17, 7.3)
	if not pure:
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
	if pure:
		await HANDS.run(_tick, player, [Vector3(12.9, 17.05, 7.45)])
		at("  walked up to the bore")
	else:
		player.global_position = Vector3(12.9, 17.05, 7.45)
	var were := _alive()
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
		if pure:
			_blocked = true
			at("  BLOCK: the bore does not come out")
			return
		pull.done = 1.0
	while not rhythm.active and clock < t0 + 60.0:
		await _tick()
	at("silence lasted %.1f s, beating %s" % [clock - t0, WorldFx.current.beating])
	at("  alive in the silence: %d, before the pull: %d" % [_alive(), were])
	for i in 3:
		if pure:
			var before := rhythm.count
			var struck := await _press(rhythm._touch, func() -> bool: return rhythm.count > before, 6.0)
			if not struck:
				_blocked = true
				at("  BLOCK: cannot strike the collar")
				return
		else:
			rhythm.strike(rhythm.global_position)
		at("  stroke %d counted %d" % [i + 1, rhythm.count])
		if i < 2:
			await _wait(9.0 if pure else 9.3)
	t0 = clock
	while words.at < 0 and clock < t0 + 30.0:
		await _tick()
	if pure:
		at("  walks to the chime: %s" % (await HANDS.run(_tick, player, [chime.to_global(Vector3(0.0, 0.1, 1.5))]) == 1))
		if aside != Vector3.INF:
			at("  and on to one side: %s" % (await HANDS.run(_tick, player, [aside]) == 1))
	else:
		player.global_position = chime.to_global(Vector3(0.0, 0.1, 1.5))
	var rung: Array[StringName] = []
	chime.struck.connect(func(note: StringName) -> void: rung.append(note))
	await _wait(0.5)
	for note: StringName in EngineVoice.NOTES + ([&"D"] as Array[StringName]):
		await _ring(chime, note)
	at("  rang by hand, from where one stands: %s" % [rung])
	for k in 6 if not pure else 12:
		if words.at < 0:
			break
		var word: StringName = EngineWords.ORDER[words.at]
		for note in Phrases.notes(word):
			if pure:
				await _ring(chime, note)
			else:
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

func _alive() -> int:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.hostile_to_player()).size()

func _ring(chime: EngineChime, note: StringName) -> void:
	var heard: Array[StringName] = []
	var hear := func(n: StringName) -> void: heard.append(n)
	chime.struck.connect(hear)
	for go in 2:
		_face((chime.get_node("Lug%d" % EngineVoice.NOTES.find(note)) as Node3D).global_position)
		await _wait(0.2)
		Input.action_press(&"interact")
		await _wait(0.1)
		Input.action_release(&"interact")
		await _wait(0.3)
		if heard or not pure or go:
			break
		# No sound: whoever stands too far to one side sees no prompt, and steps back in front of the irons
		var from := player.global_position
		var near: Array = get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.global_position.distance_to(from) < 8.0).map(func(e: Enemy) -> String: return "%s %s %s" % [e.name, e.global_position.snapped(Vector3.ONE * 0.1), "alive" if e.alive else "dead"])
		var made: int = await HANDS.run(_tick, player, [chime.to_global(Vector3(0.0, 0.1, 1.5))])
		at("  %s out of reach from %s, steps back in front of the irons: %s; near by: %s" % [note, from.snapped(Vector3.ONE * 0.1), made == 1, near])
	chime.struck.disconnect(hear)

func _face(point: Vector3) -> void:
	var to: Vector3 = point - player.view.aim_origin()
	player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

const HANDS := preload("res://levels/l5_engine/test/hands.gd")
## On the way out, from which point on it is played by hand: {point: [the one after, where to go]}
const BY_HAND := {
	0: [2, [Vector3(17.5, 17, 2.9), Vector3(8, 40, 3.2), Vector3(4, 40, 4)]],
	15: [17, [Vector3(-29, 58, -128), Vector3(-43, 84, -129.6), Vector3(-46, 84, -130)]],
	19: [21, [Vector3(-71.9, 85.1, -132.6), Vector3(-72.6, 108, -138.5)]],
}

func _escape() -> void:
	var escape: EngineEscape = level.get_node("Play/TheEscape")
	var t0 := clock
	while not escape.running and clock < t0 + 20.0:
		await _tick()
	var way := escape._path
	var next := 0
	# After a death on the way out: on from the save
	for k in way.size():
		if way[k].distance_to(player.global_position) < way[next].distance_to(player.global_position):
			next = k
	t0 = clock
	var since := clock
	while next < way.size() and not _dead and not Game.flag(&"l5_out") and clock < t0 + 420.0:
		if BY_HAND.has(next):
			# Up her breath and on the slab a bot that walks towards a point overhead only walks out from under it
			bot.active = false
			bot.release_all()
			var points: Array = BY_HAND[next][1]
			var made: int = await HANDS.run(_tick, player, points, true, false, 25.0)
			bot.active = true
			at("  by hand from way %d: %s" % [next, "there" if made == points.size() else "NOT THERE, %d of %d" % [made, points.size()]])
			if made == points.size():
				next = BY_HAND[next][0]
				since = clock
				continue
		bot.goal = way[next]
		await _tick()
		var gap := player.global_position - way[next]
		if Vector2(gap.x, gap.z).length() < 3.2 and absf(gap.y) < 4.5:
			at("  way %2d after %3.0f s, water %.0f m below" % [next, clock - t0, player.global_position.y - escape.sea])
			next += 1
			since = clock
		elif pure and clock > since + 16.0:
			_blocked = true
			print("WALK   BLOCK at %s on the way out, to %d %s" % [player.global_position.snapped(Vector3.ONE * 0.1), next, way[next]])
			return
		elif clock > since + 16.0:
			print("WALK   STUCK at %s on the way to %d %s" % [player.global_position.snapped(Vector3.ONE * 0.1), next, way[next]])
			player.global_position = way[next] + Vector3.UP * 0.4
			since = clock
	if _dead:
		return
	at("escape took %.0f s, out %s" % [clock - t0, Game.flag(&"l5_out")])

func _aboard() -> void:
	bot.goal = Vector3(-107, 157, -174)
	for i in 60 * 60:
		await _tick()
		if player.global_position.distance_to(bot.goal) < 3.0:
			break
	at("at the rope")
	# lost=1: one of those who came to help did not live
	if lost:
		(level.get("_allies")[0] as Enemy).queue_free()
		await _wait(0.2)
	var t0 := clock
	if pure:
		var rope: Interactable = level.get_node("Play/RopeUse")
		at("  takes the rope by hand: %s" % await _press(rope, func() -> bool: return rope.spent, 10.0))
	else:
		(level.get_node("Play/RopeUse") as Interactable).use(player)
	while not level.finished and clock < t0 + 150.0:
		await _tick()
	at("LEVEL FINISHED %s, %.0f s after the rope" % [level.finished, clock - t0])
	at("  wardens saved: %s of %d who came" % [Game.flag(&"wardens_saved"), level.get("_allies").size()])
