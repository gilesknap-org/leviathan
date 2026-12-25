class_name NavBake
# Bakes navigation for a region from the static colliders of the whole level.
# Doors are ignored, so paths run through doorways and closed doors simply block.

static func settings() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = Layers.WORLD
	mesh.cell_size = 0.2
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.4
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.4
	mesh.agent_max_slope = 48.0
	mesh.region_min_size = 4.0
	return mesh

static func bake(region: NavigationRegion3D) -> void:
	if not region.navigation_mesh:
		region.navigation_mesh = settings()
	var mesh := region.navigation_mesh
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = Layers.WORLD
	var map := region.get_navigation_map()
	NavigationServer3D.map_set_cell_size(map, mesh.cell_size)
	NavigationServer3D.map_set_cell_height(map, mesh.cell_height)
	var root: Node = region
	while root.get_parent() and not root is Level:
		root = root.get_parent()
	if not root is Level:
		root = region
	var ignored: Array[CollisionObject3D] = []
	for node: Node in region.get_tree().get_nodes_in_group(&"nav_ignore"):
		if node is CollisionObject3D and node.collision_layer & Layers.WORLD:
			ignored.append(node)
			node.collision_layer &= ~Layers.WORLD
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, root)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	for node in ignored:
		node.collision_layer |= Layers.WORLD
	# Setting it again hands the new polygons to the server. Off the main thread, a second bake
	# soon after the first is sometimes lost.
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	region.navigation_mesh = mesh
