# A mesh whose outline is not a number is never drawn, and nobody is told: a workbench was gone for a morning.

## What is wrong with it, or nothing.
static func fault(mesh: Mesh) -> String:
	if mesh.get_surface_count() == 0:
		return "has no surface"
	var box := mesh.get_aabb()
	if not box.is_finite():
		return "has an outline that is not a number"
	if box.size == Vector3.ZERO:
		return "is empty"
	return ""

## The same for everything built into a scene, by path.
static func faults(top: Node) -> Array[String]:
	var bad: Array[String] = []
	for node in [top] + top.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		if mesh is ArrayMesh and fault(mesh):
			bad.append("%s (%s) %s" % [top.get_path_to(node), mesh.resource_path.get_file(), fault(mesh)])
	return bad
