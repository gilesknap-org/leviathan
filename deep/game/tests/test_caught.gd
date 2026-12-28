extends Node
# Upright in a gap just as high as the body, nobody is held fast: whoever pushes on ducks and gets out. And nobody ducks elsewhere.

# Gaps found in the levels: roam.gd looks for them
const PLACES := {l3_cisterns = [Vector3(31.6, 9.4, -19.3)]}

var bad: Array[String] = []
var _level: Level
var _player: Player
var _bot: Bot
var _times := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	_level = load("res://tests/arena.tscn").instantiate()
	add_child(_level)
	await ticks(3)
	_player = _level.player
	_player.motor.caught.connect(func() -> void: _times += 1)
	for pad: bool in [false, true]:
		_take(pad)
		await _gaps("with a controller" if pad else "with the keyboard", 2 if pad else 1)
		if not pad:
			await _by_hand()
			await _elsewhere()
		await _let_go()
	_level.queue_free()
	await ticks(2)
	for id: StringName in PLACES:
		await _in_level(id)
	Game.reached = []
	Game.level = null
	return bad

func _take(pad: bool) -> void:
	_bot = PadBot.new() if pad else Bot.new()
	_bot.setup(_player, &"competent")

func _let_go() -> void:
	_bot.release_all()
	_bot.free()
	await ticks(2)

## Wherever one gets out by crouching, one gets out by only pushing on.
func _in_level(id: StringName) -> void:
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.level_id = id
	_level = (load(Game.level_path(id)) as PackedScene).instantiate()
	_level.intro_cutscene = &""
	add_child(_level)
	_player = _level.player
	_player.invulnerable = true
	await ticks(20)
	for at: Vector3 in PLACES[id]:
		_take(false)
		var out: Array[float] = []
		for side in 8:
			out.append(await _pushed(at, side, true))
		await _let_go()
		check(out.max() > 0.5, "%s %s: no way out of it even crouching" % [id, at])
		for pad: bool in [false, true]:
			_take(pad)
			for side in 8:
				var gone := await _pushed(at, side, false)
				check(gone > minf(out[side], 1.0) * 0.6, "%s %s, side %d%s: %.2f m in a second, crouching %.2f" % [id, at, side, " with a controller" if pad else "", gone, out[side]])
			await _let_go()
	_level.queue_free()
	await ticks(2)

func _pushed(at: Vector3, side: int, crouching: bool) -> float:
	await _stand(at)
	_player.view.set_facing(TAU * side / 8.0)
	if crouching:
		Input.action_press(&"crouch")
	await ticks(4)
	var from := _player.global_position
	_bot._key("forward", true)
	await ticks(60)
	if crouching:
		Input.action_release(&"crouch")
	return _player.global_position.distance_to(from)

## A floor like a valley and a roof like a ridge across it, `high` apart in the middle and nearer everywhere else.
func _place(high: float, floor_: float, roof: float) -> Node3D:
	var place := Node3D.new()
	add_child(place)
	place.global_position = Vector3(0, 60, 0)
	for side: float in [-1.0, 1.0]:
		_slab(place, Transform3D(Basis(Vector3.RIGHT, -side * floor_), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -0.5, side * 0.75)), Vector3(3, 1, 1.5))
		_slab(place, Transform3D(Basis(Vector3.BACK, -side * roof), Vector3.UP * high) * Transform3D(Basis.IDENTITY, Vector3(side * 0.75, 0.5, 0)), Vector3(1.5, 1, 3))
	_slab(place, Transform3D(Basis.IDENTITY, Vector3(0, -2.0, 0)), Vector3(40, 1, 40))
	return place

func _slab(place: Node3D, at: Transform3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	place.add_child(body)
	body.transform = at

func _stand(at: Vector3) -> void:
	_bot.release_all()
	_player.place(Transform3D(Basis.IDENTITY, at))
	_player.motor.settle()
	_player.motor.height = PlayerMotor.STAND_HEIGHT
	await ticks(12)

func _gaps(how: String, step: int) -> void:
	for a: Array in [[0.2, 0.2, 1.82], [0.5, 0.5, 1.85]]:
		var place := _place(a[2], a[0], a[1])
		await ticks(2)
		for side in range(0, 8, step):
			await _stand(place.global_position + Vector3.UP * 0.005)
			_player.view.set_facing(TAU * side / 8.0)
			var from := _player.global_position
			var turns := 0
			var was := _player.motor.crouched
			_bot._key("forward", true)
			for i in 60:
				await ticks(1)
				turns += int(_player.motor.crouched != was)
				was = _player.motor.crouched
			var gone := _player.global_position.distance_to(from)
			check(gone > 0.5, "%s, leaning %.1f, side %d: held fast, %.2f m in a second" % [how, a[0], side, gone])
			check(turns <= 2, "%s, leaning %.1f, side %d: up and down %d times" % [how, a[0], side, turns])
		place.free()

## Whoever stands still there is left alone. Ducking by hand gets out too, held or toggled, and out in the open one stands again.
func _by_hand() -> void:
	var before := _times
	for toggled: bool in [false, true]:
		var place := _place(1.82, 0.2, 0.2)
		var was: Variant = Settings.on(&"toggle_crouch")
		Settings.put(&"toggle_crouch", toggled)
		await _stand(place.global_position + Vector3.UP * 0.005)
		await ticks(30)
		check(not _player.motor.crouched and _times == before, "ducked though nobody pushed on")
		Input.action_press(&"crouch")
		await ticks(4)
		if toggled:
			Input.action_release(&"crouch")
		_bot._key("forward", true)
		await ticks(70)
		check(_player.motor.crouched and _times == before, "crouching by hand%s does not hold" % (", toggled," if toggled else ""))
		check(_player.global_position.distance_to(place.global_position) > 1.0, "crouching by hand does not get out")
		if toggled:
			Input.action_press(&"crouch")
			await ticks(2)
		Input.action_release(&"crouch")
		await ticks(120)
		check(not _player.motor.crouched, "out in the open they do not stand up again")
		_bot.release_all()
		Settings.put(&"toggle_crouch", was)
		place.free()

## At a wall under a low roof, or where the roof comes down ahead and the floor comes up, one simply stops, as ever.
func _elsewhere() -> void:
	for high: float in [2.4, 1.86, 1.82, 1.8]:
		await _stops(high, 0.0)
	for lean: float in [0.05, 0.1, 0.2, 0.35]:
		await _stops(1.95, lean)
		await _stops(2.1, lean, 0.15)

func _stops(high: float, lean: float, rise := 0.0) -> void:
	var place := Node3D.new()
	add_child(place)
	place.global_position = Vector3(0, 60, 0)
	_slab(place, Transform3D(Basis(Vector3.RIGHT, rise), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)), Vector3(6, 1, 8))
	_slab(place, Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(0, high, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3(6, 1, 8))
	if not lean:
		_slab(place, Transform3D(Basis.IDENTITY, Vector3(0, 1, -1.5)), Vector3(6, 4, 1))
	await ticks(2)
	var before := _times
	await _stand(place.global_position + Vector3.UP * 0.005)
	_bot._key("forward", true)
	await ticks(100)
	var was := _player.global_position
	await ticks(10)
	check(_times == before and not _player.motor.crouched, "ducked by themselves under a roof at %.2f m, leaning %.2f, floor %.2f" % [high, lean, rise])
	check(_player.motor.on_ground and _player.global_position.distance_to(was) < 0.05, "never came to where it stops: %.2f m, leaning %.2f, floor %.2f, at %s" % [high, lean, rise, _player.global_position - place.global_position])
	place.free()
