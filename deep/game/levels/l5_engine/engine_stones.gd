class_name EngineStones extends RefCounted
## The kit's stones have one colour for a whole level (L.settings["kit"]), here the brown of the Engine's rock. On the shore they lie on grey-green ground.

const SHORE := 150.0
const OWN := "res://levels/l5_engine/materials/"

static func dress(level: Node) -> void:
	for node: MultiMeshInstance3D in level.get_node("Geo").find_children("*", "MultiMeshInstance3D", true, false):
		if node.global_position.y < SHORE or not node.material_override:
			continue
		var stone := node.material_override.resource_path.get_file()
		if stone.begins_with("stone_"):
			node.material_override = load(OWN + stone.replace("stone_", "shore_"))
