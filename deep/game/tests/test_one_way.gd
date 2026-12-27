extends Node
# What is there for one player only, or for two only, and can be walked on: a stair has to be in that game's walking map from
# its foot to its head, or whoever stands above is safe from everything on foot; and in the other game nobody walks where it is not.
#   run.sh test one_way

func run() -> Array[String]:
	var bad: Array[String] = []
	var seen := 0
	for id in DirAccess.get_directories_at("res://levels"):
		var folder := "res://levels/%s/" % id
		if not ResourceLoader.exists(folder + "geo.scn"):
			continue
		var geo := (load(folder + "geo.scn") as PackedScene).instantiate() as Node3D
		for body: Node in geo.find_children("*", "StaticBody3D", true, false):
			var layer := &"solo_only" if body.is_in_group(&"solo_only") else &"coop_only" if body.is_in_group(&"coop_only") else &""
			if not layer:
				continue
			var steps := _steps(body as StaticBody3D)
			if steps.is_empty():
				continue
			seen += 1
			var one := load(folder + "nav.res") as NavigationMesh
			var two := load(folder + "nav_two.res") as NavigationMesh if ResourceLoader.exists(folder + "nav_two.res") else one
			var here := one if layer == &"solo_only" else two
			var there := two if layer == &"solo_only" else one
			var up := await _climb(here, steps)
			if up != "":
				bad.append("%s: %s is not in the walking map it belongs to: %s" % [id, body.name, up])
			if await _climb(there, steps) == "":
				bad.append("%s: %s is walked on in the game that does not have it" % [id, body.name])
		geo.free()
	if seen == 0:
		bad.append("no level has a stair for one or for two only: is it built otherwise now?")
	return bad

## Points on what can be trodden of it, every half metre or so, from the lowest to the highest; nothing if it does not go up.
## What is walked on is often a plain slope under the treads that are seen.
func _steps(body: StaticBody3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for owner_ in body.get_shape_owners():
		for i in body.shape_owner_get_shape_count(owner_):
			var shape := body.shape_owner_get_shape(owner_, i) as ConcavePolygonShape3D
			if not shape:
				continue
			var at := body.transform * body.shape_owner_get_transform(owner_)
			var f := shape.get_faces()
			for k in range(0, f.size(), 3):
				var n := (f[k + 2] - f[k]).cross(f[k + 1] - f[k])
				if n.length() < 0.2 or n.normalized().y < 0.72:
					continue
				var parts := ceili(maxf(maxf(f[k].distance_to(f[k + 1]), f[k + 1].distance_to(f[k + 2])), f[k].distance_to(f[k + 2])) / 0.6)
				for u in parts:
					for v in parts - u:
						var a := (u + 1.0 / 3.0) / parts
						var b := (v + 1.0 / 3.0) / parts
						out.append(at * (f[k] + (f[k + 1] - f[k]) * a + (f[k + 2] - f[k]) * b))
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	return out if out.size() > 3 and out[-1].y - out[0].y > 1.0 else ([] as Array[Vector3])

## Nothing if the map has it under foot and a way over them from the lowest to the highest; else what is missing.
func _climb(mesh: NavigationMesh, steps: Array[Vector3]) -> String:
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, mesh.cell_size)
	NavigationServer3D.map_set_cell_height(map, mesh.cell_height)
	NavigationServer3D.map_set_active(map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	for i in 600:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, steps[0]).is_valid():
			break
	var said := ""
	var off := 0
	for at in steps:
		var on := NavigationServer3D.map_get_closest_point(map, at)
		if absf(on.y - at.y) > 0.45 or Vector2(on.x - at.x, on.z - at.z).length() > 0.6:
			off += 1
	if off > steps.size() / 4:
		said = "%d of %d points on it are missing" % [off, steps.size()]
	else:
		var way := NavigationServer3D.map_get_path(map, steps[0], steps[-1], true)
		var long := 0.0
		for i in way.size() - 1:
			long += way[i].distance_to(way[i + 1])
		if way.is_empty() or way[-1].distance_to(steps[-1]) > 1.0 or long > steps[0].distance_to(steps[-1]) * 1.5:
			said = "no way up it, %.1f m walked for %.1f" % [long, steps[0].distance_to(steps[-1])]
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
	return said
