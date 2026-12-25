class_name EngineStones extends RefCounted
## The shared scanned boulders are red desert stone. Here they take the colour of the ground they lie on: grey-green on the shore, the Engine's brown inside.

const SHORE := 150.0
const KINDS: Array[StringName] = [&"scan_boulder_b", &"scan_boulder_d", &"scan_boulder_e"]

static func dress(level: Node) -> void:
	var inside := {}
	var shore := {}
	for id in KINDS:
		var was := WorldMaterials.find(id)
		inside[was] = _like(was, Color("a89a92"), 0.25, 0.85)
		shore[was] = _like(was, Color("8d9a8c"), 0.12, 0.95)
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var many := (node as MultiMeshInstance3D).multimesh if node is MultiMeshInstance3D else null
		var shape: Mesh = many.mesh if many else ((node as MeshInstance3D).mesh if node is MeshInstance3D else null)
		if not shape or shape.get_surface_count() == 0 or not inside.has(shape.surface_get_material(0)):
			continue
		var high := (node.global_transform * node.get_aabb()).get_center().y > SHORE
		node.material_override = (shore if high else inside)[shape.surface_get_material(0)]

static func _like(was: Material, tint: Color, colour: float, brightness: float) -> ShaderMaterial:
	var stone: ShaderMaterial = was.duplicate()
	stone.set_shader_parameter("tint", tint)
	stone.set_shader_parameter("colour", colour)
	stone.set_shader_parameter("brightness", brightness)
	return stone
