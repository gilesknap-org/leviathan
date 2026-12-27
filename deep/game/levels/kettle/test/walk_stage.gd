extends Node
# See walk.gd.

const EXITS: Array[String] = ["ToHeights", "TokenSlot", "Hoist"]
const NEXT: Array[StringName] = [&"heights", &"l2_workings", &"l2_workings"]
const WAY_OUT: Array[Vector3] = [Vector3(10.8, 0.6, -7.0), Vector3(-6.0, 0, 6.7), Vector3(2.6, 0, -2.4)]
## The ways a person takes: x and z.
const ROUTES: Array[Array] = [
	[Vector2(7.7, 7.0), Vector2(7.7, 5.0), Vector2(10.6, 5.0), Vector2(10.8, 0.6), Vector2(10.8, -7.0)],
	[Vector2(10.8, 0.6), Vector2(10.6, 5.0), Vector2(7.7, 5.0), Vector2(7.7, 7.0), Vector2(1.4, 7.3), Vector2(0.6, 6.7), Vector2(-6.0, 6.7)],
	[Vector2(5.6, -1.9), Vector2(6.3, -0.9), Vector2(6.4, 0.9), Vector2(6.9, 2.0), Vector2(7.7, 3.6), Vector2(7.7, 5.0), Vector2(10.6, 5.0),
		Vector2(7.7, 5.0), Vector2(7.7, 3.6), Vector2(6.9, 2.0), Vector2(6.4, 0.9), Vector2(6.3, -0.9), Vector2(5.6, -1.9), Vector2(2.6, -2.5)],
]
const TO_DOBBS: Array[Vector2] = [Vector2(0.9, 4.2), Vector2(0.9, 2.45), Vector2(-0.4, 2.45)]
const FROM_DOBBS: Array[Vector2] = [Vector2(0.9, 2.45), Vector2(0.9, 4.2), Vector2(1.4, 7.0)]

var blocks := 0
var steps := 0.0
var _seconds := 0.0
var _last := Vector3.INF
var _out := false
## Not before the arrival scene has put the player down.
var _watching := false

func play(args: PackedStringArray) -> int:
	var options := {visit = "1", all = "", set = "", jumps = ""}
	for arg in args:
		options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var visit := int(options.visit)
	Settings.volatile = true
	SaveFile.path = "user://kettle_walk_%d.json" % OS.get_process_id()
	Game.flags = {warden_truce = false, revealed = false}
	for flag: String in (options.set as String).split(",", false):
		Game.flags[StringName(flag)] = true
	Game.loadout.give_weapon(&"rivet_gun")
	await _arrive(visit)
	if options.jumps:
		for spot: String in (options.jumps as String).split(";", false):
			await _jump_about(Vector2(float(spot.get_slice(",", 0)), float(spot.get_slice(",", 1))))
	else:
		if options.all:
			await _everything()
			await _walk("to the way out", _way(WAY_OUT[visit - 1]))
		else:
			await _walk("the whole way", ROUTES[visit - 1])
		await _leave(visit)
	SaveFile.erase()
	print("KETTLE visit %d: %d blocks" % [visit, blocks])
	return mini(blocks, 1)

func _arrive(visit: int) -> void:
	if visit == 3:
		Game.start_level(&"l2_workings")
		while Game._busy or not Game.level is Level:
			await get_tree().process_frame
		await _ticks(60)
		var stop := get_tree().get_first_node_in_group(&"checkpoint") as Checkpoint
		Game.go_through(&"kettle", FoodHoist.UP, stop.save_key())
	else:
		Game.start_level(&"kettle", [1, 3][visit - 1])
	while Game._busy or not Game.level is Kettle or not (Game.level as Kettle).settled:
		await get_tree().process_frame
	await _ticks(30)
	_last = _me().global_position
	steps = 0.0
	_seconds = 0.0
	_watching = true
	print("arrived at %s on visit %d: %s" % [_at(), (Game.level as Kettle).visit, Game.objective])

## Held at the real door until the next level is there.
func _leave(visit: int) -> void:
	var seconds := _seconds
	var walked := steps
	var door := Game.level.find_child(EXITS[visit - 1], true, false) as Interactable
	if not await _look(door):
		return _block("%s is not offered from %s" % [door.name, _at()])
	print("offered: %s" % door.prompt(_me()))
	_last = Vector3.INF
	await _hold([&"interact"], int(door.hold_time * 60) + 14)
	if visit == 2:
		var car := Game.level.find_child("CableCar", true, false) as HeightsCableCar
		for i in 400:
			if car.open:
				break
			await get_tree().physics_frame
		_last = _me().global_position
		await _walk("through the door and into the car", [Vector2(-6.0, 6.7), Vector2(-8.4, 6.7), Vector2(-11.0, 6.7)])
		_watching = false
		if not car.away:
			_block("the car does not leave")
	for i in 3600:
		await get_tree().process_frame
		if Game.level_id == NEXT[visit - 1] and is_instance_valid(Game.level) and not Game._busy:
			print("EXIT to %s after %.0f s and %.0f m" % [Game.level_id, seconds, walked])
			return
	_block("%s leads to %s" % [door.name, Game.level_id])

func _everything() -> void:
	for node: Node in Game.level.find_children("*", "Survivor", true, false):
		var who := node as Survivor
		if who.is_visible_in_tree():
			await _talk(who)
	for thing: String in ["Soup", "Jukebox", "Darts", "Dominoes", "Measure"]:
		await _use(Game.level.find_child(thing, true, false) as Interactable)

func _talk(who: Survivor) -> void:
	var talk := who.find_children("*", "TalkPoint", true, false)[0] as Interactable
	if who.who == &"dobbs":
		# The navigation stops at his curtain.
		await _walk("to the cupboard", _way(Vector3(1.4, 0, 7.0)))
		await _walk("into the cupboard", TO_DOBBS)
	if not await _look(talk) and not await _reach(talk):
		return _block("%s cannot be talked to" % who.who)
	var had := 0
	while who.left_to_say() > 0 and had < 12:
		await _look(talk)
		await _hold([&"interact"], 4)
		if not Chat.busy():
			break
		had += 1
		for i in 60:
			if Chat.busy():
				await _hold([&"interact"], 4)
				await _ticks(12)
		await _ticks(20)
	print("%s: %d conversations, %d left" % [who.who, had, who.left_to_say()])
	if who.left_to_say() > 0:
		_block("%s has more to say and does not" % who.who)
	if who.who == &"dobbs":
		await _walk("out of the cupboard", FROM_DOBBS)

func _use(thing: Interactable) -> void:
	if not await _reach(thing):
		if thing is DominoTable and not thing.can_use(_me()):
			print("%s: not yet" % thing.name)
			return
		return _block("%s is not offered" % thing.name)
	print("%s: %s" % [thing.name, thing.prompt(_me())])
	_last = Vector3.INF
	await _hold([&"interact"], int(thing.hold_time * 60) + 6)
	await _ticks(60)
	for i in 400:
		if not TableGame.playing() and _me().controlled:
			break
		# Mr Lamb takes his time, and leaving would be a person's choice.
		if not thing is MeasureDoor:
			await _hold([&"interact"], 4)
		await _ticks(12)
	if TableGame.playing() or not _me().controlled:
		_block("%s does not let go" % thing.name)

## Walk to places round a thing, in front of it first, until the game offers it.
func _reach(thing: Interactable) -> bool:
	for far: float in [0.9, 1.4, 1.9, 2.3]:
		for i in 8:
			var spot := thing.use_point() - thing.global_basis.z.rotated(Vector3.UP, i * TAU / 8) * far
			for floor_: float in [0.0, 0.6]:
				spot.y = floor_
				var there := NavigationServer3D.map_get_closest_point(_me().get_world_3d().navigation_map, spot)
				if there.distance_to(spot) < 0.35 and await _walk("", _way(there)) and await _look(thing):
					return true
	return false

func _look(thing: Interactable) -> bool:
	var to := thing.use_point() - _me().eye_position()
	_me().view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await _ticks(12)
	return _me().interact.target == thing

## The level's own navigation, only to steer by.
func _way(to: Vector3) -> Array:
	var path := NavigationServer3D.map_get_path(_me().get_world_3d().navigation_map, _me().global_position, to, true)
	return Array(path.slice(1)).map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z))

## Straight at each place with the forward key. Where that sticks for 2 s it says so, then tries a sidestep and a jump,
## as a person would, and counts a block only if none of them helps. Unnamed walks are attempts, and give up quietly.
func _walk(what: String, places: Array) -> bool:
	for to: Vector2 in places:
		if await _towards(to):
			continue
		if not what:
			return false
		print("STUCK %s at %s towards %s" % [what, _at(), to])
		var past := ""
		for keys: Array in [[&"move_left"], [&"move_right"], [&"move_forward", &"jump"], [&"move_back"]]:
			await _hold(keys, 35)
			if await _towards(to):
				past = " and ".join(keys)
				break
		if not past:
			_block("%s, at %s towards %s" % [what, _at(), to])
			return false
		print("  past it with %s" % past)
	return true

func _towards(to: Vector2) -> bool:
	var best := INF
	var patience := 120
	_key(&"move_forward", true)
	while patience > 0:
		var gap := to - Vector2(_me().global_position.x, _me().global_position.z)
		if gap.length() < 0.35:
			break
		patience -= 1
		if gap.length() < best - 0.03:
			best = gap.length()
			patience = 120
		_me().view.set_facing(atan2(-gap.x, -gap.y))
		await get_tree().physics_frame
	_key(&"move_forward", false)
	return patience > 0

func _jump_about(spot: Vector2) -> void:
	await _walk("to %s" % spot, _way(Vector3(spot.x, 0.6 if spot.x > 9.0 else 0.0, spot.y)))
	var top := 0.0
	for i in 120:
		var to := spot - Vector2(_me().global_position.x, _me().global_position.z)
		_me().view.set_facing(atan2(-to.x, -to.y) if i % 3 == 0 else i * TAU / 24 + i * 0.002)
		_key(&"jump", true)
		_key(&"move_forward", true)
		for k in 40:
			await get_tree().physics_frame
			top = maxf(top, _me().global_position.y)
		_key(&"jump", false)
		_key(&"move_forward", false)
		await _ticks(2)
		if _out:
			return
	print("jumped about %s: highest %.2f" % [spot, top])
	await _walk("on from %s" % spot, _way(Vector3(7.7, 0, 5.0)))

func _physics_process(delta: float) -> void:
	if not _watching or not is_instance_valid(Game.level) or not Game.level is Kettle:
		return
	var now := _me().global_position
	if _last == Vector3.INF:
		_last = now
	_seconds += delta
	steps += now.distance_to(_last)
	if now.distance_to(_last) > 1.0 and not TableGame.playing():
		_block("moved %.1f m at once, to %s" % [now.distance_to(_last), _at()])
	_last = now
	if not _out and (now.y < -0.3 or now.y > 2.4):
		_out = true
		_block("out of the room at %s" % _at())

func _block(what: String) -> void:
	blocks += 1
	print("BLOCK ", what)

func _hold(keys: Array, ticks: int) -> void:
	for key: StringName in keys:
		_key(key, true)
	await _ticks(ticks)
	for key: StringName in keys:
		_key(key, false)

func _key(action: StringName, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	event.strength = 1.0 if down else 0.0
	Input.parse_input_event(event)

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _me() -> Player:
	return (Game.level as Level).player

func _at() -> Vector3:
	return _me().global_position.snapped(Vector3.ONE * 0.01)
