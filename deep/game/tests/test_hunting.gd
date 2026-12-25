extends Node
# A hunt goes for the player from its first second, and one that gets nowhere is no fight.

const FAR := Vector3(0, -80, 0)

var bad: Array[String] = []
var arena: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open_arena() -> Enemy:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)
	arena.player.invulnerable = true
	var e: Enemy = load("res://enemies/host.tscn").instantiate()
	arena.add_child(e)
	return e

func close_arena() -> void:
	Game.reached = []
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await ticks(2)

func run() -> Array[String]:
	await _before_the_ways_are_known()
	await _far_off()
	return bad

## A big level's map answers everything with the origin for its first seconds.
func _before_the_ways_are_known() -> void:
	var e := await open_arena()
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_cell_size(map, 0.2)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	NavigationServer3D.map_set_active(map, true)
	e.agent.set_navigation_map(map)
	NavigationServer3D.map_force_update(map)
	var at := Vector3(6, 0, 6)
	check(e.near(at).distance_to(at) < 0.1, "with no ways known yet it goes to %s instead of its prey" % e.near(at))
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.2
	mesh.cell_height = 0.1
	mesh.vertices = PackedVector3Array([Vector3(-5, 0, -5), Vector3(5, 0, -5), Vector3(5, 0, 5), Vector3(-5, 0, 5)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	NavigationServer3D.map_force_update(map)
	await ticks(2)
	NavigationServer3D.map_force_update(map)
	# The prey has not stirred
	check(e.near(at).distance_to(Vector3(5, 0, 5)) < 0.3, "it holds on to what it was told before the ways were known: %s" % e.near(at))
	await close_arena()
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)

## Out of sight, no nearer, and told again and again where the player is, as an encounter does with those who stray.
func _far_off() -> void:
	var e := await open_arena()
	e.global_position = FAR
	var early := false
	Engine.time_scale = 4.0
	for i in 300:
		if i % 30 == 0:
			e.alert(arena.player.global_position)
		if i == 60:
			early = Game.in_combat()
		# On its way, but a long way off yet
		e.global_position = FAR + Vector3.UP * 0.1 * i
		e.velocity = Vector3.ZERO
		await ticks(1)
	Engine.time_scale = 1.0
	check(early, "the hunt never was a fight")
	check(e.is_hunting(), "it has given up")
	check(not Game.in_combat(), "after twenty seconds out of sight and fifty metres off it still counts as a fight")
	e.take_hit(Hit.make(1.0, &"rivet", arena.player, e.global_position, Vector3.UP))
	check(Game.in_combat(), "shot at, it is no fight")
	Engine.time_scale = 4.0
	for i in 200:
		e.global_position = FAR
		e.velocity = Vector3.ZERO
		await ticks(1)
	Engine.time_scale = 1.0
	check(not Game.in_combat(), "the shot is never forgotten")
	e.global_position = arena.player.global_position + arena.player.global_basis.z * -6.0
	e.alert(arena.player.global_position)
	await ticks(5)
	check(Game.in_combat(), "back at close quarters it is no fight")
	await close_arena()
