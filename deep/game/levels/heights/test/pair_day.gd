extends "res://levels/l1_station/test/pair_walk.gd"
# Two games take the Kettle, Halden Heights and the Kettle again together, from Olwen's door to the car down to the
# Workings, with keys and mouse only. Whoever's turn it is uses what is to be used; what needs both, both do.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/heights/test/pair_day.gd delay=40 loss=2 most=1500 rooms=0-2
#   rooms=<from>-<to>   0 the Kettle, 1 the Heights, 2 the Kettle again; and the words of pair_walk.gd: +calm +swap +seed3 +tries9
#   +bare  neither has found the rivet gun in Station Nine
#   +at7   begins the first of them at its step 7

# As in walk_stage.gd, and besides:
#   flag  walk there, look at Play/<extra>, and hold the button until the flag that comes last is set
#   do    call <extra> with the place
const MORNING := [
	["Olwen", "do", Vector3(6.4, 0, 2.6), "_chat", &"olwen"],
	["something hot", "do", Vector3.INF, "_eat"],
	["upstairs", "go", Vector3(10.8, 0.6, -5.6), ""],
	["out", "do", Vector3(10.8, 0.6, -6.9), "_door"],
]
const HEIGHTS := [
	["gate", "go", Vector3(52, 0, 0), ""],
	["promenade", "go", Vector3(28, 0, 0.6), ""],
	["pier", "go", Vector3(18, 0.6, 18), ""],
	["gallery", "do", Vector3(32, 0.6, 27.2), "_ducks"],
	["arcade won", "clear", Vector3(26, 0.6, 30), "FightArcade"],
	["arcade token", "flag", Vector3(20.5, 0.6, 39.4), "TokenArcade", &"heights_token_arcade"],
	["pier back", "go", Vector3(18, 0.6, 18), ""],
	["tea room", "go", Vector3(-7, 0, -9), ""],
	["wheel", "go", Vector3(-37, 0, 3.0), ""],
	["lever", "do", Vector3(-36, 0, 7.6), "_lever"],
	["a turn on it", "do", Vector3(-40.2, 0.4, -1), "_turn_on_the_wheel"],
	["tower", "go", Vector3(-12.2, 1.4, 29), ""],
	["jetty", "go", Vector3(-12, -0.2, 16), ""],
	["lake token", "flag", Vector3(-34, 0.19, 36.2), "TokenLake", &"heights_token_lake"],
	["out by the beach", "go", Vector3(-6, -1.4, 20), ""],
	["back to land", "go", Vector3(-6, 0, 8), ""],
	["golf", "go", Vector3(21, 0.6, -10.6), ""],
	["model village", "do", Vector3(23.6, 0.6, -23.2), "_village"],
	["golf token", "flag", Vector3(26.7, 0.6, -22.0), "RailwayToken", &"heights_token_golf"],
	["parade", "do", Vector3(8, 0, -0.5), "_parade"],
	["slot", "flag", Vector3(3, 3.4, -25.2), "TokenSlot", &"heights_paid"],
	["out", "do", Vector3(6, 3.4, -27.6), "_cable_car"],
]
const EVENING := [
	["the hall", "go", Vector3(7.7, 0, 5), ""],
	["Kit", "do", Vector3.INF, "_chat", &"kit"],
	["something hot", "do", Vector3.INF, "_eat"],
	["out", "do", Vector3(-5.9, 0, 6.7), "_door"],
]
const DAY := [[&"kettle", MORNING, 1], [&"heights", HEIGHTS, 2], [&"kettle", EVENING, 3]]

var part := 0
var bare := false
## The next level is to come, and is no accident.
var leaving := false

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var words := args[2].split("+")
	var from := int(words[0].get_slice("-", 0))
	var to := int(words[0].get_slice("-", 1))
	var first := 0
	swapped = int("swap" in words)
	trace = "trace" in words
	calm = "calm" in words
	bare = "bare" in words
	for w in words:
		if w.begins_with("seed"):
			number = int(w.trim_prefix("seed"))
		elif w.begins_with("tries"):
			most_retries = int(w.trim_prefix("tries"))
		elif w.begins_with("at"):
			first = int(w.trim_prefix("at"))
	seed(number * 2 + int(host))
	Settings.volatile = true
	part = from
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.start_level(DAY[from][0], DAY[from][2])
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	Game.entering.connect(func(_id: StringName) -> void: dead = not leaving)
	Game.checkpoint_reached.connect(func() -> void:
		if Game.checkpoint_id and not reached.has(Game.checkpoint_id):
			reached[Game.checkpoint_id] = at_step
		if is_instance_valid(_player):
			_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	_skip_scenes()
	while part <= to:
		if not await _play_part(first if part == from else 0):
			return
		part += 1

func _what_station_nine_gave() -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	var kit := Loadout.new()
	kit.weapons.append_array([&"spanner", &"rivet_gun"])
	kit.loaded = {rivet_gun = 12}
	kit.reserve = {rivets = 36}
	kit.injectors = 1
	kit.flares = 2
	kit.current = &"rivet_gun"
	if bare:
		kit.weapons.erase(&"rivet_gun")
		kit.loaded = {}
		kit.reserve = {rivets = 0}
		kit.current = &"spanner"
	Game.loadout = kit
	Game.reached = ["l1_station"]
	Game.flags[String(CoopTools.HAVE_LINE)] = true

func _play_part(first: int) -> bool:
	var id: StringName = DAY[part][0]
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == id and Game.step == DAY[part][2], 90.0), "both are in %s, %s" % [id, Game.step]):
		return false
	leaving = false
	dead = false
	steps = DAY[part][1]
	reached = {"": 0}
	_take_over()
	await _until(func() -> bool: return not Story.in_cutscene and (not _level is Kettle or (_level as Kettle).settled), 60.0)
	for i in 30:
		await get_tree().physics_frame
	await _meet("start")
	at_step = first
	if first > 0:
		await _begin_at(first)
	_say("%s begins, %s" % [id, _state()])
	await _all_steps(steps.size() - 2)
	if at_step != steps.size() - 1:
		return _good(false, "%s came no further than '%s'" % [id, steps[at_step][0]])
	leaving = true
	_bot.set_physics_process(true)
	await _step(steps[-1])
	return true

## For working on a late part: what the steps before would have left, and both beside the last of them.
func _begin_at(first: int) -> void:
	if host:
		for i in first:
			if steps[i][1] == "flag":
				Game.set_flag(steps[i][4])
			for zone: String in {"arcade won": ["FightArcade"], "lever": ["FightLove", "FightUnder"], "gate": []}.get(steps[i][0], []):
				(_find(zone) as EncounterZone).load_state(true)
			if steps[i][0] == "lever":
				Game.set_flag(&"saved_dobbs")
			elif steps[i][0] == "arcade won":
				Game.set_flag(&"heights_arcade_done")
			elif steps[i][0] == "model village":
				Game.set_flag(&"puzzle_railway")
			elif steps[i][0] == "parade":
				Game.set_flag(&"heights_parade_done")
	for k in range(first - 1, -1, -1):
		if steps[k][2] != Vector3.INF:
			_player.global_position = steps[k][2] + Vector3(0.4 if host else -0.4, 0.3, 0)
			break
	for i in 60:
		await get_tree().physics_frame

func _base(what: String) -> String:
	return super("%d_%s" % [part, what])

func _step(s: Array) -> void:
	match s[1]:
		"flag": await _until_flag(s)
		"do": await call(s[3], s)
		_: await super(s)

## One uses it, the other stands by.
func _until_flag(s: Array) -> void:
	var node := _find(s[3]) as Interactable
	if not _my_turn():
		await _walk(s[2], s[0], 2.5)
		_good(await _ticks_until(func() -> bool: return bool(Game.flag(s[4])), 60.0), "%s has come of it" % s[4])
		return
	await _walk(s[2], s[0], 0.9)
	_hands(false)
	var point := node.use_point()
	if not _good(await _press(point, func() -> bool: return bool(Game.flag(s[4])), node.hold_time), "%s used from %s" % [s[3], _here()]):
		stuck += 1
		_say("   in view is %s" % _player.interact.target)
	_hands(true)

# ---- in the Kettle -----------------------------------------------------

## On foot to that very spot, and room to stand there: the map does not know the furniture the level brings itself.
func _all_the_way(spot: Vector3) -> bool:
	var way := Walker.path(_player, spot)
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.4
	var there := PhysicsShapeQueryParameters3D.new()
	there.shape = body
	there.transform.origin = spot + Vector3.UP
	there.exclude = [_player.get_rid()]
	return way.size() > 0 and way[-1].distance_to(spot) < 0.35 and not _player.get_world_3d().direct_space_state.intersect_shape(there, 1)

## Walk to where the game offers it.
func _up_to(thing: Interactable, title: String) -> bool:
	var at := thing.use_point()
	var map := _player.get_world_3d().navigation_map
	for far: float in [0.9, 1.4, 1.9]:
		for i in 8:
			var want := at + (-thing.global_basis.z).rotated(Vector3.UP, i * TAU / 8.0) * far
			var spot := NavigationServer3D.map_get_closest_point(map, Vector3(want.x, at.y - 1.0, want.z))
			if Vector2(spot.x - want.x, spot.z - want.z).length() > 0.35 or absf(spot.y - at.y + 1.0) > 1.0 or not _all_the_way(spot) or _pal().global_position.distance_to(spot) < 0.7:
				continue
			await _walk(spot, title, 0.45)
			_hands(false)
			await _look_until(func() -> Vector3: return at, func() -> bool: return _player.interact.target == thing, 1.0)
			_hands(true)
			if _player.interact.target == thing:
				return true
	return false

## One conversation, heard to its end; the other one stays and reads along.
func _chat(s: Array) -> void:
	var who := People.find(get_tree(), s[4])
	var read := [0]
	var count := func(_id: StringName) -> void: read[0] += 1
	Story.line_started.connect(count)
	var had := int(Game.flag(who._heard_flag()))
	if _my_turn():
		if not await _up_to(who.talk_point, s[0]):
			stuck += 1
			_good(false, "%s cannot be talked to" % s[0])
		_hands(false)
		_good(await _press(who.talk_point.use_point(), func() -> bool: return int(Game.flag(who._heard_flag())) > had, 0.0), "%s talks" % s[0])
		_bot.release_all()
		_note("talked")
	await _ticks_until(func() -> bool: return _noted("talked") or _my_turn(), 60.0)
	_good(await _ticks_until(func() -> bool: return int(Game.flag(who._heard_flag())) > had, 3.0), "and both know it")
	var quiet := [0.0]
	await _ticks_until(func() -> bool:
		quiet[0] = 0.0 if who.speaking() or Story._speaking else quiet[0] + 1.0 / 60.0
		return quiet[0] > 1.5, 60.0)
	Story.line_started.disconnect(count)
	var theirs: Variant = await _swap("read", read[0])
	_good(read[0] > 0 and theirs == read[0], "both have read %s lines: %d" % [theirs, read[0]])
	_hands(true)

## Soup for each, one after the other.
func _eat(s: Array) -> void:
	var table := StringName("ate_k%d" % (_level as Kettle).visit)
	var mine := Meals.whose(table, 0 if host else 1)
	for turn in 2:
		if _my_turn() == (turn == 0):
			var meals := get_tree().get_nodes_in_group(&"meal").filter(func(m: Meal) -> bool: return m.meal == "soup" and m.is_visible_in_tree())
			if not _good(meals.size() == 1 and await _up_to(meals[0], s[0]), "there is soup"):
				stuck += 1
				return
			_hands(false)
			_good(await _press(meals[0].use_point(), func() -> bool: return bool(Game.flag(mine)), 0.0), "and it is eaten")
			_hands(true)
		_good(await _ticks_until(func() -> bool: return bool(Game.flag(Meals.whose(table, 0 if host == (_my_turn() == (turn == 0)) else 1))), 60.0), "by whoever's turn it was")
	_good(await _ticks_until(func() -> bool: return Meals.eaten(0) == &"soup" and Meals.eaten(1) == &"soup" and get_tree().get_nodes_in_group(&"meal").all(func(m: Meal) -> bool: return not m.is_visible_in_tree()), 60.0), "the table is cleared for both")

## Both to the door, and one of them opens it.
func _door(s: Array) -> void:
	if part == DAY.size() - 1:
		await _ride_down(s)
		return
	var door: KettleExit = _level.find_children("*", "KettleExit", true, false).filter(func(d: KettleExit) -> bool: return d.is_the_way())[0]
	await _walk(s[2] - door.global_basis.z * (0.0 if _my_turn() else 1.1), s[0], 0.7)
	await _meet("at the door")
	_hands(false)
	if _my_turn():
		_good(await _press(door.use_point(), func() -> bool: return Game.is_busy() or _level.hud._open != null, door.hold_time), "the door is opened: %s" % door.prompt(_player))
	_bot.release_all()

## In the evening: three tokens into the slot, unless that is done, and both into the car behind the door.
func _ride_down(s: Array) -> void:
	var slot := _find("TokenSlot") as KettleSlot
	var car := _find("CableCar") as HeightsCableCar
	await _walk(s[2] + Vector3(0.0 if _my_turn() else 1.3, 0, 0), s[0], 0.5)
	await _meet("at the slot")
	_hands(false)
	if _my_turn() and not Game.flag(KettleSlot.PAID):
		_good(await _press(slot.use_point(), func() -> bool: return bool(Game.flag(KettleSlot.PAID)), slot.hold_time), "the tokens go in")
	_bot.release_all()
	_good(await _ticks_until(func() -> bool: return car.open, 8.0), "the car is open")
	await _ticks_until(func() -> bool: return false, 1.5)
	await _into(car, Vector3(-0.5, 0, 0.5 if host else -0.5))
	_good(await _until(func() -> bool: return car.away, 20.0), "it leaves with both, from %s" % _here())
	await _the_end()

func _the_end() -> void:
	_good(await _until(func() -> bool: return Game.level_id == &"l2_workings" and _both(), 90.0), "the car takes both to the Workings")
	_note("told")
	await _until(func() -> bool: return _noted("told"), 30.0)
	_bot.free()
	if host:
		Coop.tale.go_home()
	_good(await _until(func() -> bool: return Game.level == null and not Game.is_busy(), 30.0), "both have left")
	_note("home")
	await _until(func() -> bool: return _noted("home"), 30.0)

# ---- in Halden Heights -------------------------------------------------

## Both shoot for the same card, as often as it takes.
func _ducks(s: Array) -> void:
	var stall := _find("GalleryGame") as HeightsGallery
	var side := 0.7 if host else -0.7
	if not Game.loadout.has_weapon(&"rivet_gun"):
		await _walk(s[2] + Vector3(side, 0, 0), s[0], 0.5)
		_hands(false)
		await _meet("gun")
		if _my_turn():
			var gun := _find("GalleryGun") as Interactable
			_good(await _press(gun.use_point(), func() -> bool: return Game.loadout.has_weapon(&"rivet_gun"), 0.0), "the gun on the counter is taken")
		_good(await _ticks_until(func() -> bool: return Game.loadout.has_weapon(&"rivet_gun") and _level.get_node_or_null("Play/GalleryGun") == null, 5.0), "and both have one, with %d rivets" % Game.loadout.reserve.rivets)
	for turn in 6:
		await _walk(s[2] + Vector3(side, 0, 0), s[0], 0.5)
		_hands(false)
		await _meet("ducks%d" % turn)
		if _my_turn():
			_good(await _press(stall.use_point(), func() -> bool: return stall.playing, 0.0), "the ducks are off")
		if not _good(await _ticks_until(func() -> bool: return stall.playing and stall._lent, 10.0), "and this one has the house's rivets"):
			stuck += 1
			return
		await _shoot(stall)
		await _ticks_until(func() -> bool: return not stall.playing, 5.0)
		await _ticks_until(func() -> bool: return false, 0.5)
		var theirs: Variant = await _swap("points%d" % turn, stall.points)
		_good(theirs == stall.points, "%d points on both cards: %s" % [stall.points, theirs])
		if stall.points >= HeightsGallery.TARGET:
			break
	_good(stall.points >= HeightsGallery.TARGET, "they have won")
	_hands(true)

func _shoot(stall: HeightsGallery) -> void:
	var wait := 0.5
	var side := 1.3 if host else -1.3
	while stall.playing:
		await _tick()
		wait -= 1.0 / 60.0
		var eye := _player.view.aim_origin()
		var pick: HeightsDuck
		for d: HeightsDuck in stall._ducks:
			if d.down <= 0.0 and (not pick or d.worth > pick.worth) and absf(d.global_position.x - 32.0 - side) < 2.4:
				pick = d
		if not pick:
			continue
		var v: float = HeightsGallery.LANES[pick.lane].v * 1.25
		var to := pick.global_position + Vector3(v * eye.distance_to(pick.global_position) / 55.0 + randf_range(-0.12, 0.12), 0.12, 0) - eye
		_player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		if wait <= 0.0:
			_bot._mouse(MOUSE_BUTTON_LEFT, true)
			wait = 0.62
		elif wait < 0.5:
			_bot._mouse(MOUSE_BUTTON_LEFT, false)
	_bot._mouse(MOUSE_BUTTON_LEFT, false)

## One pulls, and both keep off what comes until he is down.
func _lever(s: Array) -> void:
	var wheel := _level.get_node("Play/Wheel") as HeightsWheel
	await _walk(s[2] + Vector3(0.0 if _my_turn() else 1.6, 0, 0), s[0], 0.7)
	var time := 0.0
	while not Game.flag(&"saved_dobbs") and time < 300.0 and not dead:
		if not wheel.holding and _my_turn() and wheel._lever.enabled:
			await _walk(s[2], s[0], 0.7)
			_hands(false)
			_good(await _press(wheel._lever.use_point(), func() -> bool: return wheel.holding, 0.0), "the lever is pulled")
			_hands(true)
		_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else s[2] + Vector3(0.0 if _my_turn() else 1.6, 0, 0)
		await _tick()
		time += 1.0 / 60.0
	if not _good(bool(Game.flag(&"saved_dobbs")), "he is down after %.0f s" % time):
		stuck += 1
	for zone: String in ["FightLove", "FightUnder", "FightDinner"]:
		if (_find(zone) as EncounterZone).running:
			await _clear(s[2], _find(zone), zone)
	await _ticks_until(func() -> bool: return wheel.free, 10.0)

## A ledge in the way, higher than a step: they jump, as the walker for one player does.
var _hop_wait := 0.0
func _tick() -> void:
	await super()
	_hop_wait -= 1.0 / 60.0
	if _hop_wait > 0.0 or dead or not is_instance_valid(_player) or not _bot.is_physics_processing() or _bot.goal == Vector3.INF or not _player.motor.on_ground:
		return
	for p in _bot._path.slice(0, 2):
		var off := p - _player.global_position
		if off.y > 0.45 and Vector2(off.x, off.z).length() < 1.3:
			_bot.tap("jump", 0.25)
			_hop_wait = 0.8
			return

## Round once in the same car, on their own feet: in as it passes the boarding step, out where they came in.
func _turn_on_the_wheel(s: Array) -> void:
	var wheel := _level.get_node("Play/Wheel") as HeightsWheel
	# A car goes by towards -Z at 0.8 m/s, and its way in is just wide enough for one: one after the other, straight at it
	await _walk(s[2] + Vector3(0, 0, 0.25 if host else -0.25), s[0], 0.3)
	_hands(false)
	var next := 0
	for i in wheel._cars.size():
		# Where it is on its way round, from the bottom: the next but one to come
		var to_go := fposmod(-atan2(wheel._cars[i].position.z, -wheel._cars[i].position.y), TAU)
		if to_go > 0.5 and to_go < 0.5 + TAU / HeightsWheel.CARS + 0.01:
			next = i
	var theirs: Variant = await _swap("car", next)
	var car := wheel._cars[next if host else int(theirs)]
	var low := func() -> bool: return absf(car.position.z) < 0.3 and car.position.y < 0.0
	if not _good(await _ticks_until(low, 90.0), "%s comes by" % car.name):
		stuck += 1
		return
	var in_it := func(who: Node3D) -> bool:
		var at := car.global_transform.affine_inverse() * who.global_position
		return absf(at.x) < 0.95 and absf(at.z) < 0.9 and absf(at.y + HeightsWheel.HANG) < 0.5
	var time := 0.0
	var deep := func(who: Node3D) -> float: return (car.global_transform.affine_inverse() * who.global_position).x
	if host:
		await _ticks_until(func() -> bool: return deep.call(_pal()) < 0.7, 1.5)
	while time < 3.0 and deep.call(_player) > 0.25:
		_look(car.global_transform * Vector3(0.7 if deep.call(_player) > 1.1 else -1.0, -0.5, 0.0))
		_bot._key("forward", true)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	await _ticks_until(func() -> bool: return false, 2.0)
	if not _good(in_it.call(_player) and in_it.call(_pal()), "both are in the car: %s, %s" % [car.global_transform.affine_inverse() * _player.global_position, car.global_transform.affine_inverse() * _pal().global_position]):
		stuck += 1
		return
	var out := [0]
	var top := [-INF]
	_good(await _ticks_until(func() -> bool:
		out[0] += int(not in_it.call(_player) or not in_it.call(_pal()))
		top[0] = maxf(top[0], _player.global_position.y)
		return top[0] > 15.0 and low.call(), 120.0), "once round, %.0f m up" % top[0])
	_good(out[0] < 10, "and both stood in it all the way (%d frames not)" % out[0])
	time = 0.0
	while time < 3.0 and _player.global_position.x < wheel.global_position.x + 1.7:
		_look(car.global_transform * Vector3(2.5, -0.5, 0.0))
		_bot._key("forward", true)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	await _ticks_until(func() -> bool: return false, 1.0)
	if not _good(_player.global_position.y < 1.0 and not in_it.call(_player), "and out again, at %s" % _here()):
		stuck += 1
	_hands(true)

## One at the turntable, the other at the levers: every train is sent by both.
func _village(s: Array) -> void:
	await _walk(s[2] + Vector3(0.8 if host else -0.8, 0, 0), s[0], 0.9)
	var room := _find("Puzzle_railway") as PuzzleRoom
	var puzzle := room.get_child(0) as RailwayPuzzle
	var frame := puzzle.frame
	if not _good(frame != null and not frame.one, "the railway is laid out for two"):
		stuck += 1
		return
	var driving := _my_turn()
	_hands(false)
	# The door is for one at a time, and whoever goes round to the back goes first
	if driving:
		await _ticks_until(func() -> bool: return _noted("behind the table"), 60.0)
		await _on_foot([Vector3(0, 0, 1.4), Vector3(0, 0, -1.6), Vector3(-1.9, 0, -2.9)], room)
	else:
		await _on_foot([Vector3(0, 0, 1.4), Vector3(0, 0, -1.6), Vector3(5.0, 0, -2.3), Vector3(5.0, 0, -8.5), Vector3(-0.8, 0, -8.6)], room)
		_note("behind the table")
	await _meet("at the table")
	for t: int in [RailwayPuzzle.FLOUR, RailwayPuzzle.BOOKS, RailwayPuzzle.FISH]:
		for turn in 3:
			await _train(puzzle, room, t, driving, turn)
			if await _swap("arrived%d_%d" % [t, turn], puzzle.sent.any(func(one: Array) -> bool: return one[0] == t)):
				break
		_good(puzzle.sent.any(func(one: Array) -> bool: return one[0] == t and one[1] == RailwayPuzzle.HOME_OF[t]), "train %d is where it belongs: %s" % [t, puzzle.sent])
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(&"puzzle_railway")), 8.0), "the village has all it wants"):
		stuck += 1
	if driving:
		await _on_foot([Vector3(0, 0, -1.6), Vector3(0, 0, 1.4), Vector3(2.4, 0, 2.4)], room)
		_note("out of the room")
	else:
		await _ticks_until(func() -> bool: return _noted("out of the room"), 60.0)
		await _on_foot([Vector3(5.0, 0, -8.5), Vector3(5.0, 0, -2.3), Vector3(0, 0, -1.6), Vector3(0, 0, 1.4)], room)
	_hands(true)

## Straight at each place, inside a room that the navigation does not know.
func _on_foot(places: Array, room: Node3D) -> void:
	for p: Vector3 in places:
		var to := room.to_global(p)
		var time := 0.0
		while time < 9.0 and Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z).length() > 0.35:
			_look(Vector3(to.x, _player.view.aim_origin().y, to.z))
			_bot._key("forward", time > 0.3)
			await _tick()
			time += 1.0 / 60.0
		_bot._key("forward", false)
		if time >= 9.0:
			stuck += 1
			_good(false, "walks to %s, came to %s" % [p, room.to_local(_player.global_position)])
			return

func _train(puzzle: RailwayPuzzle, room: PuzzleRoom, t: int, driving: bool, turn: int) -> void:
	var frame := puzzle.frame
	var to: int = RailwayPuzzle.HOME_OF[t]
	if driving:
		var wheel := puzzle.piece("Turntable")
		for i in 8:
			if wheel.value == RailwayPuzzle.STALLS.find(t):
				break
			var was := wheel.value
			await _press(wheel.global_position, func() -> bool: return wheel.value != was, 0.0)
			await _ticks_until(func() -> bool: return false, 0.5)
	_good(await _ticks_until(func() -> bool: return puzzle.at("Turntable") == RailwayPuzzle.STALLS.find(t), 25.0), "both see train %d on the turntable" % t)
	await _meet("train%d_%d" % [t, turn])
	var set_off := false
	var time := 0.0
	while time < 60.0:
		set_off = set_off or frame.train == t
		if set_off and frame.train < 0:
			break
		if driving:
			var stop := frame.side >= 0 and frame.inner < 0 and frame.u > SignalFrame.TURN + 1.2 and frame.lies(1 + frame.side) != to % 2 \
				or frame.side < 0 and frame.lies(0) != to / 2
			_look(frame._go.use_point())
			_bot._key("use", not stop and not frame.home and _player.interact.target == frame._go)
		elif frame.inner < 0:
			var which := 0 if frame.side < 0 else 1 + frame.side
			var need: bool = int(frame.rest[which]) != (to / 2 if which == 0 else to % 2)
			var spot := Vector3(SignalFrame.LEVERS[which] + 0.25, 0, -8.6)
			var off := room.to_local(_player.global_position) - spot
			if need and Vector2(off.x, off.z).length() > 0.6:
				_bot._key("use", false)
				await _on_foot([spot], room)
			_look(frame._handles[which].use_point())
			_bot._key("use", need and _player.interact.target == frame._handles[which])
		await _tick()
		time += 1.0 / 60.0
	_bot._key("use", false)
	_good(set_off and frame.train < 0, "train %d has been out, %.0f s" % [t, time])
	await _meet("train%d_%d over" % [t, turn])
	await _ticks_until(func() -> bool: return false, 0.5)

func _parade(s: Array) -> void:
	await _walk(s[2] + Vector3(1.2 if host else -1.2, 0, 0), s[0], 2.0)
	var time := 0.0
	while not Game.flag(&"heights_parade_done") and time < 420.0 and not dead:
		_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else _nearest_foe(s[2])
		await _tick()
		time += 1.0 / 60.0
		if not Game.in_combat() and int(Game.loadout.reserve.get("rivets", 0)) < 12:
			await _gather()
		if fmod(time, 40.0) < 1.0 / 60.0:
			var boss: Variant = Game.boss
			_say("   %3.0f s: %s, he has %d" % [time, _state(), boss.health if is_instance_valid(boss) else -1])
	if not _good(bool(Game.flag(&"heights_parade_done")), "the parade is over after %.0f s" % time):
		stuck += 1

func _into(car: HeightsCableCar, at: Vector3) -> void:
	var to := car.global_position + at
	var time := 0.0
	while time < 12.0 and _player.global_position.distance_to(to) > 0.6:
		_look(Vector3(to.x, _player.view.aim_origin().y, to.z))
		_bot._key("forward", true)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()

## Both in, and away; then the page that says how it went, and on.
func _cable_car(s: Array) -> void:
	var car := _find("CableCar") as HeightsCableCar
	await _walk(s[2] + Vector3(0.5 if host else -0.5, 0, 0), s[0], 0.9)
	_good(await _ticks_until(func() -> bool: return car.open, 5.0), "the gate is open")
	_hands(false)
	await _into(car, Vector3(0.5 if host else -0.5, 0, -0.5))
	_good(await _until(func() -> bool: return car.away, 20.0), "it leaves with both, from %s" % _here())
	_good(await _until(func() -> bool: return _level.finished and _level.hud._open is Summary, 90.0), "both see how it went")
	_good((car._car.global_position - _player.global_position).length() < 4.0, "and are still in it")
	await _meet("summary")
	await get_tree().create_timer(2.0).timeout
	(_level.hud._open as Summary)._go_on()
