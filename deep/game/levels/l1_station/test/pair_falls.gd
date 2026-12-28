extends Node
# Every way into the open shaft of two, and that nobody is left standing on a ledge in it: playthrough.gd -- pair_falls=1
#   falls=500    how many, turn about from the balcony, the overlook's lip, the landings and off the Line
#   seed=1
#   show=1       where each of them came to rest that was too long about it
# The host alone in the layout for two: each machine catches its own player, so one is enough. Whoever hangs on the Line is let
# go somewhere below the lip with some swing left, as after a cut.

const LEVEL := &"l1_station"
## After this long on a ledge that leads nowhere anybody jumps, and as long as they may be left on ledges in all.
const PATIENCE := 1.0
const SECONDS := 3.0
## And as long as the whole fall may take.
const LONGEST := 9.0
const FROM := ["balcony", "lip", "landing", "line"]

var level: Level
var player: CoopPlayer
var room: PairShaft
var clock := 0.0
var bad := {}
var worst := {}
## How often a rail held somebody at first.
var held := {}

func play(args: PackedStringArray) -> void:
	var many := 500
	var show := false
	var seed_ := 1
	for a in args:
		if a.begins_with("falls="):
			many = int(a.trim_prefix("falls="))
		show = show or a == "show=1"
		if a.begins_with("seed="):
			seed_ = int(a.trim_prefix("seed="))
	seed(seed_)
	Settings.volatile = true
	Coop.open_game(20000 + OS.get_process_id() % 9000)
	SaveFile.path = "user://pair_falls.json"
	SaveFile.erase()
	Game.flags["l1_arrived"] = true
	for flag: StringName in [&"l1_inside", &"l1_armed", &"l1_hub", &"l1_sump", &"puzzle_boiler", &"l1_shaft"]:
		Game.set_flag(flag)
	Game.level_id = LEVEL
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"]})
	Game.openings[String(LEVEL)] = true
	Game.enter_level(LEVEL)
	for i in 1200:
		await _tick()
		if Game.level is Level and Game.level.player and not Game.is_busy():
			break
	level = Game.level
	level.intro_cutscene = &""
	player = level.player
	room = level.get_node_or_null(^"Play/PairShaft")
	for zone in level.find_children("*", "EncounterZone", true, false):
		zone.queue_free()
	for i in 60:
		await _tick()
	Story.stop()
	player.set_control(true)
	if not room:
		print("FALLS FAILED: not the level for two")
		return
	await _places()
	await _shrine()
	var least := player.health
	for n in many:
		var from: String = FROM[n % FROM.size()]
		# Half of them with the cradle still down
		if n == many / 2:
			for l in room.latches:
				l.take(true, true)
			room.cradle.take([true, 1.0], true)
		await _fall(from, show)
		least = minf(least, player.health)
	var all := 0
	for from: String in FROM:
		print("FALLS from the %s: %d of %d left on a ledge, at most %.1f s on one; %d put over the rail that held them" % [from, bad.get(from, 0), many / FROM.size(), worst.get(from, 0.0), held.get(from, 0)])
		all += bad.get(from, 0)
	print("FALLS %s: %d falls, %d left on a ledge, %d caught where they had every right to be, %d places without room" % [
		"FAILED" if all or bad.get("shrine", 0) or bad.get("places", 0) else "PASSED", many, all, bad.get("shrine", 0), bad.get("places", 0)])
	SaveFile.erase()

func _tick() -> void:
	await get_tree().physics_frame
	clock += 1.0 / 60.0
	# Nobody comes, and the room is not to open for that
	Coop.tale._alone = 0.0

## Where the two are put back, a step to either side: each has room there, and a floor.
func _places() -> void:
	for spot: Vector3 in room.catchers[0].spots:
		for side: float in [-0.45, 0.45]:
			var at := spot + Vector3(side, 0.05, 0)
			_put(at)
			for i in 12:
				await _tick()
			var off := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
			if off > 0.03 or not player.is_on_floor():
				bad["places"] = bad.get("places", 0) + 1
				print("FALLS no room at %s: pushed %.2f m, %s" % [at, off, "on the floor" if player.is_on_floor() else "no floor"])

func _put(at: Vector3) -> void:
	player.place(Transform3D(Basis(Vector3.UP, randf() * TAU), at))

## Somewhere firm to go over the edge from, and the way over.
func _edge(from: String) -> Array:
	match from:
		"balcony":
			return [Vector3(randf_range(-0.4, 4.4), -23.95, randf_range(-91.4, -87.3)), [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK].pick_random()]
		"lip":
			return [Vector3(randf_range(-3.2, 7.0), 0.05, -65.5), Vector3.FORWARD]
		"landing":
			return [[Vector3(-8.6, -3.95, -72.4), Vector3.RIGHT], [Vector3(-8.6, -7.95, -82.0), Vector3.RIGHT], [Vector3(-9.4, -7.95, -82.8), Vector3.FORWARD]].pick_random()
	return [Vector3(randf_range(-3.2, 7.0), 0.05, -65.5), Vector3.FORWARD]

## Up to 24 m of it, and with 15 m/s at the lowest point nobody swings more than 7 m above that.
func _off_the_line() -> Vector3:
	var long := randf_range(3.0, 24.0)
	var lean := randf() * acos(maxf(1.0 - 7.0 / long, 0.0))
	var side := Vector3.FORWARD.rotated(Vector3.UP, randf_range(-1.4, 1.4)) * sin(lean) * long
	return Vector3(randf_range(-3.2, 7.0), -cos(lean) * long, -66.5) + side

## The first free place that way with nothing underfoot.
func _past(from: Vector3, way: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	for k in range(4, 40):
		var at := from + way * k * 0.25 + Vector3.UP
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, Layers.WORLD)).is_empty():
			return at + way * 0.4
	return from

## Not in the rock, nor behind it: somebody on the lip sees the whole of whoever hangs there.
func _open(at: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.4
	body.shape.height = 1.8
	body.transform.origin = at + Vector3.UP * 0.9
	body.collision_mask = Layers.WORLD
	var ray := PhysicsRayQueryParameters3D.create(Vector3(clampf(at.x, -3.2, 7.0), 1.0, -66.4), at + Vector3.UP * 0.9, Layers.WORLD)
	return space.intersect_shape(body, 1).is_empty() and space.intersect_ray(ray).is_empty()

func _fall(from: String, show: bool) -> void:
	player.alive = true
	player.health = 100.0
	var edge := _edge(from)
	_put(edge[0])
	for i in 40:
		await _tick()
	var way: Vector3 = (edge[1] as Vector3).rotated(Vector3.UP, randf_range(-0.6, 0.6))
	if from == "line":
		var over := _off_the_line()
		while not _open(over):
			over = _off_the_line()
		_put(over)
		player.velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
		for c in room.catchers:
			c._hung[player.get_instance_id()] = 0.0
	else:
		# Past the rail, if there is one, at a walk, a run or a dash
		_put((edge[0] as Vector3) + way * 1.2 + Vector3.UP * 1.1 if from == "landing" else edge[0])
		for i in 90:
			var v: Vector3 = way * [3.0, 5.5, 9.0][randi() % 3]
			player.velocity = Vector3(v.x, 6.0 if i == 0 else player.velocity.y, v.z)
			await _tick()
			if player.global_position.y < edge[0].y - 1.0:
				break
		if player.global_position.y > edge[0].y - 1.0 and player.is_on_floor():
			# Held by a rail. Over it, then, as with a jump off the cart
			_put(_past(edge[0], way))
			player.velocity = way * 3.0
			held[from] = held.get(from, 0) + 1
	var stood := 0.0
	var sprung := 0
	var most := 0.0
	var at := Vector3.ZERO
	var began := clock
	while clock - began < LONGEST + 3.0:
		await _tick()
		if player.is_on_floor() and _home():
			break
		if player.is_on_floor():
			most += 1.0 / 60.0
			stood += 1.0 / 60.0
			at = player.global_position
		if stood > PATIENCE:
			# For the middle of the shaft, where there is nothing
			stood = 0.0
			player.velocity = (Vector3(2, 0, -76) - at).slide(Vector3.UP).normalized() * 5.5 + Vector3.UP * 6.9
			sprung = 90
		if sprung > 0:
			sprung -= 1
			var on := (Vector3(2, 0, -76) - player.global_position).slide(Vector3.UP).normalized() * 5.5
			player.velocity = Vector3(on.x, player.velocity.y, on.z)
		if most > SECONDS:
			break
	var late := most > SECONDS or clock - began > LONGEST
	worst[from] = maxf(worst.get(from, 0.0), most)
	if late:
		bad[from] = bad.get(from, 0) + 1
		if show:
			print("FALLS from the %s %s: %.1f s, stood %.1f s at %s, ends at %s" % [from, (edge[0] as Vector3).snapped(Vector3.ONE * 0.1), clock - began, most, at.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1)])

## Where one can go on from: the overlook, the landings, the cradle and its flap, the shrine and the balcony.
func _home() -> bool:
	var p := player.global_position
	for spot: Array in [[Vector3(-6, -0.7, -66.4), Vector3(8, 1, -60)], [Vector3(-11.2, -4.3, -74.6), Vector3(-7.4, -3, -70)], [Vector3(-12.6, -8.3, -84), Vector3(-7.4, 0, -73.8)], [Vector3(-7.8, -4.4, -74.2), Vector3(2.7, -2.5, -68.2)], [Vector3(0.3, -4.4, -68.5), Vector3(2.1, -2.5, -65.8)],
			[Vector3(-8.4, -12.9, -72.2), Vector3(-2.4, -9, -62)], [Vector3(-1.2, -24.6, -96.2), Vector3(5.2, -22, -86.4)], [Vector3(-4.2, -24.3, -104), Vector3(4.2, -22, -95.8)]]:
		if AABB(spot[0], spot[1] - spot[0]).has_point(p):
			return true
	return false

## The shrine and its ladder lie just under the first landing: whoever is there, jumps there or climbs, is not falling.
func _shrine() -> void:
	var caught := [0]
	for c in room.catchers:
		c.caught.connect(func(_p: Player) -> void: caught[0] += 1)
	var from := Vector3.ZERO
	for x: float in [-7.8, -7.2, -6.6, -6.2, -5.4, -4.8, -4.2, -3.6, -3.0]:
		for z: float in [-71.4, -70.6, -69.8, -69.0, -68.2, -67.4, -66.6, -65.8, -65.0, -64.2, -63.4]:
			from = Vector3(x, -12.5, z)
			_put(from)
			for i in 12:
				await _tick()
			if not player.is_on_floor() or absf(player.global_position.y + 12.6) > 0.25 or Vector2(player.global_position.x - x, player.global_position.z - z).length() > 0.5:
				continue
			var was: int = caught[0]
			player.velocity.y = 7.0
			for i in 60:
				await _tick()
			if caught[0] > was:
				bad["shrine"] = bad.get("shrine", 0) + 1
				print("FALLS caught at the shrine, jumping at %s" % from)
	print("FALLS at the shrine: caught %d times" % bad.get("shrine", 0))
	for c in room.catchers:
		for link in c.caught.get_connections():
			c.caught.disconnect(link.callable)
