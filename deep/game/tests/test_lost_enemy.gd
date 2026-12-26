extends Node
# An enemy that falls out of the world must not hold an encounter open.

var bad: Array[String] = []
var arena: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open_arena() -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)

func close_arena() -> void:
	Game.reached = []
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await ticks(2)

func run() -> Array[String]:
	await open_arena()
	arena.player.invulnerable = true
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	fight.position = Vector3(0, 0, -10)
	var e: Enemy = load("res://enemies/warden.tscn").instantiate()
	fight.add_child(e)
	arena.add_child(fight)
	fight.start()
	e.global_position = Vector3(0, -600, 0)
	await ticks(5)
	check(not e.alive if is_instance_valid(e) else true, "it falls for ever")
	check(fight.done, "the encounter never ends")
	await close_arena()
	await _through_the_floor()
	await _inside_the_rock()
	await _behind_a_wall()
	await _a_long_way_round()
	await _in_plain_sight()
	return bad

## Dead within seconds of falling through, not when it has fallen half a kilometre.
func _through_the_floor() -> void:
	await open_arena()
	arena.player.invulnerable = true
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	var e: Enemy = load("res://enemies/skitter.tscn").instantiate()
	fight.add_child(e)
	arena.add_child(fight)
	fight.start()
	e.global_position = Vector3(0, -8, 0)
	await ticks(200)
	check(fight.done, "one who fell through the floor still holds its fight open after three seconds")
	await close_arena()

## An entrance with nothing under it is not used while there is another.
func _inside_the_rock() -> void:
	await open_arena()
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	for at: Vector3 in [Vector3(0, -1.5, 0), Vector3(4, 0.2, 4)]:
		var spot := SpawnPoint.new()
		spot.position = at
		fight.add_child(spot)
	arena.add_child(fight)
	await ticks(2)
	for i in 20:
		check(fight._entrance(&"host").global_position.y > 0.0, "an enemy comes in below the floor")
	await close_arena()

## Shut in where nobody sees it, it comes in again by an entrance; twice, and then it is let go.
func _behind_a_wall() -> void:
	await open_arena()
	arena.player.invulnerable = true
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	fight.flag_on_complete = &"test_astray"
	var door := Marker3D.new()
	door.position = Vector3(4, 0.2, 4)
	fight.add_child(door)
	var e: Enemy = load("res://enemies/host.tscn").instantiate()
	fight.add_child(e)
	arena.add_child(fight)
	fight.start()
	var deep := Vector3(0, -80, 0)
	var came := 0
	Engine.time_scale = 8.0
	for i in 3000:
		if not is_instance_valid(e) or e.is_queued_for_deletion() or fight.done:
			break
		if e.global_position.y > -60.0:
			if i:
				came += 1
			e.global_position = deep
		e.velocity = Vector3.ZERO
		await ticks(1)
	Engine.time_scale = 1.0
	await ticks(3)
	check(came == 2, "one who is lost came back %d times, not twice" % came)
	check(fight.done, "one who is lost for good holds the fight open")
	await close_arena()

## Whoever is on the way is left to walk it, however long nobody sees them.
func _a_long_way_round() -> void:
	await open_arena()
	arena.player.invulnerable = true
	var floor := StaticBody3D.new()
	floor.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 6)
	floor.add_child(shape)
	floor.position = Vector3(80, -80.5, 0)
	arena.add_child(floor)
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_cell_size(map, 0.2)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	NavigationServer3D.map_set_active(map, true)
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.2
	mesh.cell_height = 0.1
	mesh.vertices = PackedVector3Array([Vector3(-15, -80, -2), Vector3(175, -80, -2), Vector3(175, -80, 2), Vector3(-15, -80, 2)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	NavigationServer3D.map_force_update(map)
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	fight.flag_on_complete = &"test_way_round"
	var door := Marker3D.new()
	door.position = Vector3(4, 0.2, 4)
	fight.add_child(door)
	var e: Enemy = load("res://enemies/host.tscn").instantiate()
	fight.add_child(e)
	arena.add_child(fight)
	e.agent.set_navigation_map(map)
	e.global_position = Vector3(170, -79.9, 0)
	fight.start()
	fight._point_at_player(e, 0.0)
	var seconds := 0.0
	Engine.time_scale = 4.0
	while seconds < 80.0 and e.global_position.y < -60.0 and e.global_position.x > 12.0:
		await ticks(1)
		seconds += 4.0 / Engine.physics_ticks_per_second
	Engine.time_scale = 1.0
	check(e.global_position.y < -60.0, "on its way for %.0f s, it is put back" % seconds)
	check(e.global_position.x <= 12.0 or e.global_position.y > -60.0, "it never arrives: at %s after %.0f s" % [e.global_position, seconds])
	await close_arena()
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)

## Topside takes away whoever is lost on another hill, but not while the player looks at them.
func _in_plain_sight() -> void:
	Game.checkpoint_id = "none"
	arena = load("res://levels/topside/topside.tscn").instantiate()
	add_child(arena)
	await ticks(4)
	arena.player.invulnerable = true
	arena.player.place(Transform3D(Basis.IDENTITY, Vector3(0, 300, 0)))
	arena.set_physics_process(false)
	arena.player.set_physics_process(false)
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	var e: Enemy = load("res://enemies/host.tscn").instantiate()
	e.process_mode = Node.PROCESS_MODE_DISABLED
	fight.add_child(e)
	arena.add_child(fight)
	fight.start()
	for ahead: float in [-30.0, 30.0]:
		e.global_position = Vector3(0, 300, ahead)
		await ticks(3)
		for i in 20:
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				arena._lost_wait = 0.0
				arena._mind_the_lost(0.1)
		var there := is_instance_valid(e) and not e.is_queued_for_deletion()
		check(there == (ahead < 0.0), "an enemy %s" % ("vanishes before the player's eyes" if ahead < 0.0 else "lost out of sight holds its fight open"))
	Game.checkpoint_id = ""
	Game.objective = ""
	Story.stop()
	await close_arena()
