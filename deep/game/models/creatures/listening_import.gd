@tool
extends EditorScenePostImport
# Bare GLBs are also instantiated by the grazers and the silhouette camera.
# They get the plain version even when EnemyModel isn't present to dress them.
func _post_import(scene: Node) -> Object:
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with("body__"):
			mesh.hide()
	return scene
