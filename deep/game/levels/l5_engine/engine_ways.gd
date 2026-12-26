class_name EngineWays
# Whoever asks for a way, or only for the nearest floor, has the whole walking map gone through, and half of this one is the shaft, the island
# and the shore. Between the first sight of the heart and the answer, when all the fighting is done, nobody is there: for that long only
# the cave is on the map, and a question costs half as much.

## Between the crown, which ends at 60, and the shaft, which begins at 80.
const HEIGHT := 70.0

static func cave(whole: NavigationMesh) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = whole.cell_size
	mesh.cell_height = whole.cell_height
	mesh.agent_radius = whole.agent_radius
	var points := whole.get_vertices()
	mesh.set_vertices(points)
	for i in whole.get_polygon_count():
		var piece := whole.get_polygon(i)
		if points[piece[0]].y < HEIGHT:
			mesh.add_polygon(piece)
	return mesh
