extends Node
# Every deep drop a player could go over: playthrough.gd -- falls=1
# Finds them along the edges of the walkable mesh (rails and anything else low enough to climb do not count as closed), puts
# the player over each, and wants one of two ends: dead and back at the last checkpoint, or alive with a way out on foot.

const LEVEL := "res://levels/l1_station/l1_station.tscn"
const Stage := preload("res://levels/l1_station/test/walk_stage.gd")
const DEEP := 5.0
const CLIMB := 1.9

var level: Level
var player: Player
var bad := 0

func play(_args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://falls_l1.json"
	SaveFile.erase()
	Game.level_id = &"l1_station"
	Game.loadout = Loadout.new()
	Game.flags["l1_arrived"] = true
	get_tree().change_scene_to_file(LEVEL)
	await _settle()
	(level.find_child("CheckGallery", true, false) as Checkpoint).activate()
	# The navigation map needs a moment; without it nothing counts as walkable and the test would pass on no drops at all
	for i in 1800:
		if _reach(Vector3(2, 0, 0), Vector3(2, 0, -12)):
			break
		await get_tree().physics_frame
	var edges := _edges()
	print("FALLS %d deep edges" % edges.size())
	bad += 0 if edges else 1
	for e: Dictionary in edges:
		await _drop(e)
	print("FALLS %s: %d drops, %d bad" % ["FAILED" if bad else "PASSED", edges.size(), bad])

## A level that is loaded, quiet and empty of enemies.
func _settle() -> void:
	for i in 600:
		await get_tree().physics_frame
		level = Game.level as Level
		if i > 30 and level and level.player and level.player.is_inside_tree() and not Game._busy:
			break
	player = level.player
	level.intro_cutscene = &""
	Story.stop()
	for zone in level.find_children("*", "EncounterZone", true, false):
		zone.queue_free()
	for i in 60:
		await get_tree().physics_frame
	Story.stop()
	player.set_control(true)

func _edges() -> Array[Dictionary]:
	var nav: NavigationMesh = load("res://levels/l1_station/nav.res")
	var points := nav.get_vertices()
	var seen := {}
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var centre := Vector3.ZERO
		for v in poly:
			centre += points[v]
		centre /= poly.size()
		for k in poly.size():
			var key := Vector2i(mini(poly[k], poly[(k + 1) % poly.size()]), maxi(poly[k], poly[(k + 1) % poly.size()]))
			seen[key] = null if seen.has(key) else [points[key.x], points[key.y], centre]
	var out: Array[Dictionary] = []
	var space := player.get_world_3d().direct_space_state
	for key: Vector2i in seen:
		if seen[key] == null:
			continue
		var mid: Vector3 = (seen[key][0] + seen[key][1]) * 0.5
		var way: Vector3 = (seen[key][1] - seen[key][0]).cross(Vector3.UP).normalized()
		if way.dot(mid - seen[key][2]) < 0.0:
			way = -way
		var over := mid + way * 1.5 + Vector3.UP * CLIMB
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP * CLIMB, over, Layers.WORLD)):
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 90.0, Layers.WORLD))
		var depth: float = mid.y - hit.position.y if hit else 90.0
		# Room tops and the like carry mesh too; only where a player can stand counts
		if depth < DEEP or not _on_route(mid) or out.any(func(o: Dictionary) -> bool: return o.at.distance_to(over) < 4.0):
			continue
		out.append({at = over, from = mid, depth = depth})
	return out

func _drop(e: Dictionary) -> void:
	var over: Vector3 = e.at
	var died := [&""]
	player.died.connect(func(hit: Hit) -> void: died[0] = hit.kind)
	player.global_position = over
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var rest := 0.0
	for i in 900:
		await get_tree().physics_frame
		rest = rest + 1.0 / 60.0 if player.is_on_floor() else 0.0
		if died[0] or rest > 1.0:
			break
	var end := player.global_position.snapped(Vector3.ONE * 0.1)
	var place := "from %s, %.0f m" % [e.from.snapped(Vector3.ONE * 0.1), e.depth]
	if not died[0]:
		var good := _way_out(player.global_position)
		bad += 0 if good else 1
		print("FALLS %s %s: alive at %s, %s" % ["ok  " if good else "BAD ", place, end, "can walk or climb out" if good else "NO WAY OUT"])
		return
	# What the button on the death screen does
	Game.retry()
	for i in 5:
		await get_tree().physics_frame
	await _settle()
	var home := (level.find_child("CheckGallery", true, false) as Checkpoint).spawn_transform().origin
	var back := player.alive and player.global_position.distance_to(home) < 2.5 and player.health > 0.0
	bad += 0 if back else 1
	print("FALLS %s %s: killed by '%s' at %s, back at %s on %d health" % ["ok  " if back else "BAD ", place, died[0], end, player.global_position.snapped(Vector3.ONE * 0.1), player.health])

func _route() -> Array:
	return Stage.STEPS.map(func(s: Array) -> Vector3: return s[2]).filter(func(p: Vector3) -> bool: return p != Vector3.INF)

func _on_route(at: Vector3) -> bool:
	return _route().any(func(p: Vector3) -> bool: return _reach(p, at))

## On foot to anywhere on the route, or to the bottom of a ladder that leads there.
func _way_out(from: Vector3) -> bool:
	var route := _route()
	if route.any(func(p: Vector3) -> bool: return _reach(from, p)):
		return true
	for ladder: Ladder in level.find_children("*", "Ladder", true, false):
		var foot := ladder.global_position + ladder.global_basis.z * 0.9
		var top := ladder.global_position - ladder.global_basis.z * 1.4 + Vector3.UP * (ladder.size.y - 0.5)
		if _reach(from, foot) and route.any(func(p: Vector3) -> bool: return _reach(top, p)):
			return true
	return false

func _reach(from: Vector3, to: Vector3) -> bool:
	var path: PackedVector3Array = Stage.Walker.path(player, to, from)
	return path.size() > 0 and path[-1].distance_to(to) < 1.6 and path[0].distance_to(from) < 2.0
