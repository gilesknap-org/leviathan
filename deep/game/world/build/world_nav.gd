class_name WorldNav
# Puts a baked mesh on the navigation map, for the builder and the checker. Everything is synchronous from the first
# moment: switching that on later, on a busy machine, throws away the build in flight and the map stays empty.

static func add(stage: Node3D, mesh: NavigationMesh) -> RID:
	var map := stage.get_world_3d().navigation_map
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_cell_size(map, 0.2)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	var region := NavigationRegion3D.new()
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	region.navigation_mesh = mesh
	stage.add_child(region)
	return map

## Returns once the map can answer.
static func ready(map: RID, mesh: NavigationMesh, tree: SceneTree) -> void:
	var known := mesh.get_vertices()[0]
	for i in 1800:
		await tree.physics_frame
		if i < 6 or NavigationServer3D.map_get_iteration_id(map) == 0:
			continue
		if NavigationServer3D.map_get_closest_point(map, known).distance_to(known) < 1.0:
			return
	push_error("The navigation mesh never reached the map")
