extends Node
# Everything that can be used or picked up, in every level, has a place to stand where the game offers it: floor, room for the player,
# within arm's reach and nothing solid between. Walks that take things by script do not notice one that is sunk in a desk.
#   IN_REACH=l2_workings run.sh test in_reach   one level only, and every thing in it is printed

const STEP := 0.3
## A place counts when the navigation comes this close to it.
const FROM_NAV := 1.0
## This many are as good as any number.
const ENOUGH := 40
## Fewer than this many places, 0.3 m apart, and it is luck to find one.
const FEW := 5
## Level / part of a node's path, and why nobody can use it as the level starts.
const LATER := {
	"induction/Room1/Latch2": "reached hanging on the rope",
	"kettle/Play/Dobbs/Talk": "behind his curtain until he is saved",
}

var bad: Array[String] = []
var _only := OS.get_environment("IN_REACH").split(",", false)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://in_reach_%d.json" % OS.get_process_id()
	SaveFile.erase()
	var done := {}
	for entry: Dictionary in Game.LEVELS + [Game.COURSE]:
		if done.has(entry.id) or not Game.has_level(entry.id) or _only and String(entry.id) not in _only:
			continue
		done[entry.id] = true
		await _level(entry.id)
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _level(id: StringName) -> void:
	Game.loadout = Loadout.new()
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.level_id = id
	var level: Level = (load(Game.level_path(id)) as PackedScene).instantiate()
	level.intro_cutscene = &""
	add_child(level)
	level.player.invulnerable = true
	var map := level.get_world_3d().navigation_map
	for i in 600:
		await get_tree().physics_frame
		if i > 8 and NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, level.player.global_position).distance_to(level.player.global_position) < 5.0:
			break
	# On a busy machine that is over before the map is there, and nothing would have a way. Whatever comes first was then called out of reach
	var late := 0
	while not _mapped(level, map) and late < 6000:
		await get_tree().physics_frame
		late += 1
	if late == 6000:
		bad.append("%s: its map of ways never came" % id)
	var things: Array[Node3D] = []
	# A puzzle's pieces are looked for by their boxes, not by a point (PuzzlePiece.miss); test_garden_hands and the puzzles' own tests work them
	things.assign(get_tree().get_nodes_in_group(&"interactable").filter(func(n: Node) -> bool: return level.is_ancestor_of(n) and not n is PuzzlePiece))
	for p: Pickup in level.find_children("*", "Pickup", true, false):
		if p not in things:
			things.append(p)
	var count := 0
	for thing in things:
		await get_tree().physics_frame
		var found := _places(level, thing, map)
		var path := String(level.get_path_to(thing))
		# No enemy goes into the puzzles' rooms or the course for two, so no way is known there
		var fine := found.x >= FEW and (found.y > 0 or "Puzzle_" in path or id == Game.COURSE.id)
		if _only:
			print("  %s %-60s at %s  places %d, by a way %d" % ["   " if fine else "!! ", path, _point(thing).snapped(Vector3.ONE * 0.1), found.x, found.y])
		if fine:
			count += 1
		elif not _later(id, path):
			bad.append("%s: %s at %s can be had from %d places, %d of them by a way" % [id, path, _point(thing).snapped(Vector3.ONE * 0.1), found.x, found.y])
	print("     %-12s %d of %d things in reach" % [id, count, things.size()])
	level.queue_free()
	Game.level = null
	for i in 4:
		await get_tree().process_frame

## Every part of the level that has ways is on the map.
func _mapped(level: Level, map: RID) -> bool:
	for region: NavigationRegion3D in level.find_children("*", "NavigationRegion3D", true, false):
		var mesh := region.navigation_mesh
		if not region.enabled or not mesh or not mesh.get_polygon_count():
			continue
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return false
		for i: int in [0, mesh.get_polygon_count() / 2, mesh.get_polygon_count() - 1]:
			var at := region.global_transform * mesh.get_vertices()[mesh.get_polygon(i)[0]]
			if NavigationServer3D.map_get_closest_point(map, at).distance_to(at) > 0.5:
				return false
	return true

func _later(id: StringName, path: String) -> bool:
	return LATER.keys().any(func(k: String) -> bool: return k.get_slice("/", 0) == id and k.trim_prefix(String(id) + "/") in path)

func _walked_over(thing: Node3D) -> bool:
	return thing is Pickup and StringName((thing as Pickup).kind) in Pickup.AUTO

func _point(thing: Node3D) -> Vector3:
	return thing.global_position if _walked_over(thing) else thing.use_point()

## x: places to stand from which it can be had. y: those of them that the navigation comes near.
func _places(level: Level, thing: Node3D, map: RID) -> Vector2i:
	var space := level.get_world_3d().direct_space_state
	var point := _point(thing)
	var auto := _walked_over(thing)
	var extra: Variant = thing.get("extra_reach")
	var reach := 1.15 if auto else PlayerInteract.REACH + (float(extra) if extra else 0.0)
	var out := Vector2i.ZERO
	var n := ceili(reach / STEP)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var side := Vector3(x, 0, z) * STEP
			if side.length() > reach:
				continue
			var top := point + side + Vector3.UP * 1.4
			for layer in 4:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, point + side + Vector3.DOWN * (reach + 1.8), Layers.WORLD))
				if not hit:
					break
				var feet: Vector3 = hit.position
				top = feet + Vector3.DOWN * 0.05
				if hit.normal.y < 0.6 or not _had_from(space, thing, point, feet, reach, auto):
					continue
				out.x += 1
				if NavigationServer3D.map_get_closest_point(map, feet).distance_to(feet) < FROM_NAV:
					out.y += 1
					if out.y >= ENOUGH:
						return out
	return out

func _had_from(space: PhysicsDirectSpaceState3D, thing: Node3D, point: Vector3, feet: Vector3, reach: float, auto: bool) -> bool:
	for tall: float in [PlayerMotor.STAND_HEIGHT, PlayerMotor.CROUCH_HEIGHT]:
		if auto:
			if not Pickup.within(point, feet):
				return false
		else:
			var eye := feet + Vector3.UP * (PlayerMotor.EYE if tall == PlayerMotor.STAND_HEIGHT else PlayerMotor.EYE_CROUCHED)
			if eye.distance_to(point) > reach:
				continue
			var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, Layers.WORLD))
			# The game forgives 0.35 m. What is to be taken has to be seen as well.
			var gap := 0.12 if thing is Pickup else 0.35
			if ray and ray.position.distance_to(point) > gap and not (thing.is_ancestor_of(ray.collider) or ray.collider == thing):
				continue
		var body := CapsuleShape3D.new()
		body.radius = PlayerMotor.RADIUS * 0.95
		body.height = tall - 0.06
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = body
		room.transform.origin = feet + Vector3.UP * (tall * 0.5 + 0.06)
		room.collision_mask = Layers.WORLD
		if space.intersect_shape(room, 1).is_empty():
			return true
	return false
