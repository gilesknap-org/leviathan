extends Node
# Plays the Garden as a person would, and only so: started by the game itself, keys and mouse movements through Input, a player who can die.
# This script never places or turns the player, never uses, takes or solves anything, and never sets a flag. It reads the level to know where to
# look. What cannot be done by hand is a BLOCK, and the walk ends there. Whatever else moves the player is told as a JUMP, every flag as it is set.

var level: Level
var p: Player
var clock := 0.0
var blocked := false
## What calm.gd ends with: true until the walk has been seen to reach the end.
var fell_short := true
var opt := {more = "0", skill = "competent", seed = "1"}
var keys := {}
var pressed := {}
var hops := 0
var _query := NavigationPathQueryParameters3D.new()
var _found := NavigationPathQueryResult3D.new()
var _path := PackedVector3Array()
var _again := 0.0
var _last := Vector3.INF
var climbs := 0
var _climbing := false

func play(args: PackedStringArray) -> void:
	for a in args:
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	seed(int(opt.seed))
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.volatile = true
	SaveFile.path = "user://garden_calm.json"
	SaveFile.erase()
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], current = "rivet_gun", loaded = {rivet_gun = 12, breacher = 2, arc_lance = 100},
		reserve = {rivets = 48, shells = 8}, injectors = 2, flares = 1})
	Game.flag_changed.connect(func(id: StringName, value: Variant) -> void: tell("flag %s = %s" % [id, value]))
	Game.objective_changed.connect(func(text: String) -> void: tell("objective: %s" % text))
	Game.checkpoint_reached.connect(func() -> void: tell("saved at %s" % Game.checkpoint_id))
	Game.item_taken.connect(func(id: StringName, _text: String) -> void: tell("took %s" % id))
	Story.cutscene_started.connect(func(id: StringName) -> void: tell("scene %s begins" % id))
	Story.cutscene_finished.connect(func(id: StringName) -> void: tell("scene %s over" % id))
	Game.start_level(&"garden")
	for i in 60 * 60:
		await step()
		if Game.level and Game.level.level_id == &"garden" and not Game.is_busy() and Game.level.player:
			break
	level = Game.level
	p = level.player
	_last = p.global_position
	p.died.connect(func(hit: Hit) -> void: tell("DIED by %s" % hit.kind))
	tell("the level is open, standing at %s" % at())
	await _all()
	release()
	fell_short = blocked or not is_instance_valid(level) or not level.finished
	tell("%s; keys pressed: %s; hops over something: %d; climbs: %d; finished: %s" % ["BLOCKED" if blocked else "THROUGH", pressed, hops, climbs, level.finished if is_instance_valid(level) else "level gone"])

func _all() -> void:
	var more: bool = opt.more == "1"
	await go("the edge", Vector3(0, 0, -14))
	if more:
		await go("the snails' larder", Vector3(-22.5, 0.3, -14.5))
	await go("the lip", Vector3(-3, 0.6, -44))
	await _turn("DishA", 1)
	await _turn("DishB", 2)
	await wait_flag("the light goes into the cut", &"garden_light", 8.0)
	await go("a cushion", level.mending.pads[0].global_position, 0.5)
	await wait_flag("the water, with Biscuit", &"garden_water", 40.0)
	if more:
		await go("behind the falling water", Vector3(-41, -5.4, -100.5))
	await _duet()
	await wait_flag("all three are healed", &"garden_whole", 5.0)
	var gate: FeverValve = level.find_child("Gate", true, false)
	await go("the ring", Vector3(0, -6, -99))
	await until("the ring opens", gate.passable, 20.0)
	await go("the near shelf", Vector3(0, -4, -132))
	if more:
		await straight("off the shelf", Vector3(-13, 0, -150), 14.0, func() -> bool: return p.global_position.y < -15.0 and p.is_on_floor())
		tell("fell to %s, health %.0f" % [at(), p.health])
		await go("the nest, on the way back up", Vector3(-49, -16.2, -130))
		await go("the near shelf again", Vector3(0, -4, -132))
	await _ride()
	await go("the rope", Vector3(-7, -4, -246))
	await _picnic()
	await go("before the last glade", Vector3(4, -4.9, -268))
	await _fight()
	await until("the wall opens", func() -> bool: return Game.flag(&"garden_open") and level.find_child("PaperWall", true, false).get_child(0).disabled, 20.0)
	await go("the exit", Vector3(2, -5, -314), 1.0, func() -> bool: return level.finished)
	await until("the level is over", func() -> bool: return level.finished, 5.0)

# ---- hands ---------------------------------------------------------------

func at() -> Vector3:
	return p.global_position.snapped(Vector3.ONE * 0.1)

func tell(text: String) -> void:
	print("%6.1f s  %s" % [clock, text])

func block(text: String) -> void:
	if not blocked:
		blocked = true
		tell("BLOCK %s, at %s, controlled %s, scene %s, objective '%s'" % [text, at(), p.controlled, Story.in_cutscene, Game.objective])

func step() -> void:
	await get_tree().physics_frame
	clock += 1.0 / Engine.physics_ticks_per_second
	if is_instance_valid(p) and p.is_inside_tree():
		if _last.distance_to(p.global_position) > 1.0:
			tell("JUMP by %.1f m to %s%s" % [_last.distance_to(p.global_position), at(), ", in a scene" if Story.in_cutscene else ""])
		_last = p.global_position
		var up := p.motor.mode in [PlayerMotor.Mode.MANTLE, PlayerMotor.Mode.LADDER]
		if up and not _climbing:
			climbs += 1
			tell("climb at %s to %s" % [at(), p.motor._mantle_to.snapped(Vector3.ONE * 0.1)])
		_climbing = up

func key(id: String, on: bool) -> void:
	if keys.get(id, false) == on:
		return
	keys[id] = on
	if on:
		pressed[id] = pressed.get(id, 0) + 1
	var e := InputEventKey.new()
	e.physical_keycode = Bot.KEYS[id]
	e.keycode = Bot.KEYS[id]
	e.pressed = on
	Input.parse_input_event(e)

func release() -> void:
	for id: String in keys.keys():
		key(id, false)

func tap(id: String) -> void:
	key(id, true)
	for i in 5:
		await step()
	key(id, false)

## Moves the mouse towards it, no faster than a calm hand. Returns how far off the view still is.
func look(to: Vector3) -> float:
	var d := to - p.view.aim_origin()
	var off := Vector2(wrapf(atan2(-d.x, -d.z) - p.view.yaw, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) - p.view.pitch)
	var by := (off * 0.14).limit_length(0.06)
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(-by.x, -by.y) / (PlayerView.MOUSE * Settings.num(&"mouse_sensitivity"))
	e.relative = e.screen_relative
	Input.parse_input_event(e)
	return off.length()

func until(what: String, done: Callable, limit: float) -> bool:
	if blocked:
		return false
	release()
	var began := clock
	while not done.call():
		await step()
		if not p.alive:
			block("dead while waiting for: " + what)
			return false
		if clock - began > limit and not Story.in_cutscene:
			block("nothing came of: " + what)
			return false
	tell("%s (%.0f s)" % [what, clock - began])
	return true

func wait_flag(what: String, flag: StringName, limit: float) -> void:
	await until(what, func() -> bool: return bool(Game.flag(flag)), limit)

# ---- walking -------------------------------------------------------------

func _toward(to: Vector3) -> Vector3:
	_again -= 1.0 / 60.0
	if _again <= 0.0:
		_again = 0.4
		_query.map = p.get_world_3d().navigation_map
		_query.start_position = p.global_position
		_query.target_position = to
		_query.path_search_max_polygons = 0
		_query.navigation_layers = 5
		NavigationServer3D.query_path(_query, _found)
		_path = _found.path
	while _path.size() > 1 and _path[0].distance_to(p.global_position) < 0.8:
		_path.remove_at(0)
	return _path[0] if _path else to

func go(what: String, to: Vector3, near := 1.0, done := Callable()) -> void:
	await _walk(what, to, near, done, true, 120.0)

func straight(what: String, to: Vector3, limit: float, done := Callable()) -> void:
	await _walk(what, to, 0.5, done, false, limit)

## One foot before the other: the forward key and the mouse. A hop when something is in the way, as anybody would.
func _walk(what: String, to: Vector3, near: float, done: Callable, mapped: bool, limit: float) -> void:
	if blocked:
		return
	_again = 0.0
	var began := clock
	var best := INF
	var held := 0.0
	var hopped := 0.0
	while true:
		if done and done.call():
			break
		if not p.alive:
			block("dead on the way to " + what)
			return
		if not p.controlled:
			release()
			began += 1.0 / 60.0
			await step()
			continue
		var flat := (to - p.global_position) * Vector3(1, 0, 1)
		if flat.length() < near and absf(to.y - p.global_position.y) < 2.0 and not done:
			break
		var next := _toward(to) if mapped else to
		var left := flat.length()
		if mapped:
			left = p.global_position.distance_to(next)
			for i in range(1, _path.size()):
				left += _path[i].distance_to(_path[i - 1])
		var level_eye := Vector3(next.x, p.view.aim_origin().y - 0.4, next.z)
		var off := look(level_eye)
		key("forward", off < 0.7)
		await step()
		if left < best - 0.25:
			best = left
			held = 0.0
		else:
			held += 1.0 / 60.0
		hopped -= 1.0 / 60.0
		if held > 2.0 and hopped <= 0.0:
			hopped = 2.0
			hops += 1
			tell("hop at %s, on the way to %s" % [at(), what])
			await tap("jump")
		if held > 15.0 or clock - began > limit:
			block("no way on to %s (%.1f m left)" % [what, left])
			return
	release()
	tell("at %s: %s (%.0f s)" % [what, at(), clock - began])

## Looks at it, waits for the game to offer it, then presses the key.
func use(it: Node, what: String) -> bool:
	if blocked:
		return false
	release()
	for i in 60 * 4:
		look(it.use_point())
		await step()
		if p.interact.target == it and i > 20:
			tell("%s: offered '%s' from %.1f m" % [what, p.interact._text, p.view.aim_origin().distance_to(it.use_point())])
			await tap("use")
			return true
	block("%s is not offered from %.1f m (offered: %s)" % [what, p.view.aim_origin().distance_to(it.use_point()), p.interact.target])
	return false

func _turn(id: String, times: int) -> void:
	var it: GardenDish = level.find_child(id, true, false)
	await go("the flower " + id, it.global_position, 1.9)
	for i in times:
		if blocked:
			return
		var was := it.value
		await use(it, id)
		for k in 60:
			await step()
		if it.value == was and not blocked:
			block("%s did not turn" % id)

func _duet() -> void:
	var room: Node3D = level.find_child("Puzzle_duet", true, false)
	var duet := room.get_child(0) as QuietPuzzle
	await go("the duet's door", Vector3(-33, -6, -74))
	await straight("the stone in the duet", room.to_global(Vector3(0, 0, -7.4)), 12.0)
	var began := clock
	var played := 0
	while not blocked and not duet.is_solved:
		if clock - began > 200.0:
			block("the duet is not solved")
			return
		var move := duet.next_move()          # what one would hear and see; the hand is ours
		if move.is_empty():
			await step()
			continue
		if not await use(move[0], String(move[0].name)):
			return
		played += 1
		for i in 20:
			await step()
	tell("the duet is solved, %d flowers played" % played)
	for i in 60 * 5:
		await step()
	await straight("the duet's door again", room.to_global(Vector3(0, 0, 3.0)), 12.0)

func _ride() -> void:
	if blocked:
		return
	var s: GardenStrider = level.strider
	await until("the strider waits here", func() -> bool: return not s.moving and not s.at_far, 90.0)
	await _walk("the strider's back", Vector3(s.global_position.x, p.global_position.y, s.global_position.z), 0.8, Callable(), false, 15.0)
	await until("it sets off", func() -> bool: return s.moving and s.riding(), 6.0)
	var off := 0
	var began := clock
	while not blocked and s.moving:             # hands in the lap
		off += int(not s.riding())
		await step()
		if clock - began > 120.0:
			block("the ride does not end")
	tell("ridden %.0f s, off its back for %d ticks, at the far side: %s, at %s" % [clock - began, off, s.at_far, at()])
	await straight("the far shelf", Vector3(0, -4, -221), 12.0)

func _picnic() -> void:
	var note: Node3D = level.find_child("OlwensNote", true, false)
	var had: int = Game.loadout.injectors
	var flask: Node3D = level.find_child("Flask", true, false)
	await go("the basket", note.global_position, 1.6)
	if await use(note, "the note"):
		await until("the page is up", func() -> bool: return get_tree().paused or not p.controlled, 2.0)
		for i in 60 * 3:
			await step()
		await tap("use")
		await until("the page is down", func() -> bool: return p.controlled and not get_tree().paused, 2.0)
	if is_instance_valid(flask) and had < Loadout.MAX_INJECTORS:
		await _walk("the flask", flask.global_position, 1.0, func() -> bool: return not is_instance_valid(flask), false, 10.0)
	tell("injectors %d, were %d" % [Game.loadout.injectors, had])

## The bot fights: it too has only keys and a mouse, and can die.
func _fight() -> void:
	if blocked:
		return
	var zone: EncounterZone = level.find_child("Defend", true, false)
	await go("the last glade", Vector3(2, -5, -287), 1.0, func() -> bool: return zone.running)
	if blocked:
		return
	release()
	var bot := Bot.new()
	bot.setup(p, StringName(opt.skill), int(opt.seed))
	add_child(bot)
	var began := clock
	while p.alive and not zone.done and clock - began < 200.0:
		var goal := Vector3(2, -5, -287)
		var near := INF
		for e: Enemy in zone._alive:
			if is_instance_valid(e) and e.alive and e.global_position.distance_to(p.global_position) < near:
				near = e.global_position.distance_to(p.global_position)
				goal = e.global_position
		bot.goal = goal
		await step()
	bot.queue_free()
	if zone.done and p.alive:
		tell("the fight is won in %.0f s, health %.0f, injectors %d" % [clock - began, p.health, Game.loadout.injectors])
	else:
		block("the last fight is lost" if not p.alive else "the last fight does not end")
