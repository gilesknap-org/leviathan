extends Node
# A door is something to hide behind for a moment: whatever is hunting opens it, unless it is locked.

var bad: Array[String] = []
var arena: Level

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)
	var steel := StandardMaterial3D.new()
	# Two rooms, each with a doorway, one door sealed.
	var doors: Array[Door] = []
	for i in 2:
		var at := Vector3(100 + i * 20, 0, 0)
		arena.solid(Vector3(14, 1, 16), at + Vector3(0, -0.5, 0), steel)
		for side: float in [-1.0, 1.0]:
			arena.solid(Vector3(5.8, 3, 0.4), at + Vector3(side * 3.9, 1.5, 0), steel)
		arena.solid(Vector3(2, 0.4, 0.4), at + Vector3(0, 2.8, 0), steel)
		var door := Door.new()
		door.size = Vector3(2, 2.6, 0.2)
		door.slide = Vector3(-1.9, 0, 0)
		door.position = at
		arena.add_child(door)
		doors.append(door)
	doors[1].seal(true)
	# A second bake soon after the first can be lost inside the server. No level makes two.
	var map := arena.get_world_3d().navigation_map
	for i in 300:
		if i % 60 == 0:
			NavBake.bake(arena.find_children("*", "NavigationRegion3D", true, false)[0])
		await ticks(1)
		if [100, 120].all(func(x: int) -> bool: return NavigationServer3D.map_get_closest_point(map, Vector3(x, 0, -4)).distance_to(Vector3(x, 0, -4)) < 1.0):
			break
	var player := arena.player
	player.invulnerable = true
	player.place(Transform3D(Basis.IDENTITY, Vector3(100, 0.05, 6)))
	var hosts: Array[Enemy] = []
	for i in 2:
		var e: Enemy = arena.spawn(&"host" if i else &"skitter", Vector3(100 + i * 20, 0.05, -4), false)
		hosts.append(e)
	await ticks(2)
	for i in 2:
		_send(hosts[i], Vector3(100 + i * 20, 0, 6))
	var opened := -1
	var skitter := hosts[0] as Skitter
	for i in 420:
		await get_tree().physics_frame
		# Not up a wall on the way there; once there, wanting to all the time.
		skitter._climb_wait = 0.0 if skitter._door else 1.0
		if doors[0].is_open and opened < 0:
			opened = i
		for k in 2:
			hosts[k].senses.stale = 0.0
		# Up the wall instead of through the door is a fair choice, but not the one on trial.
		hosts[0].set(&"_climb_wait", 5.0)
		if opened >= 0 and i > opened + 150:
			break
	if opened < 0:
		bad.append("a hunter never opened a shut door; it stands at %s, state %d" % [hosts[0].global_position, hosts[0].state])
	elif opened < 60:
		bad.append("a hunter was through a shut door in %d ticks" % opened)
	if doors[1].is_open:
		bad.append("a hunter opened a sealed door")
	doors[1].seal(false)
	doors[1].automatic = true
	if doors[1].yields():
		bad.append("a door that works by itself is not to be opened by hand")
	var safe := Door.new()
	safe.name = &"DoorSafe"
	arena.add_child(safe)
	if safe.yields():
		bad.append("a hunter could open the safe room")
	Game.reached = []
	arena.queue_free()
	return bad

## Set it on something it cannot see.
func _send(e: Enemy, at: Vector3) -> void:
	e.senses.target = arena.player
	e.alert(at, false)
	e.senses.last_known = at
