@tool
extends EditorScenePostImport
# Reuse the imported PBR material, including its original lights and dials.
# The eight identical glove bakes now resolve to one set of texture resources.
const DIR := "res://models/gear/wear/"

func _post_import(scene: Node) -> Object:
	var item := get_source_file().get_file().get_basename().trim_prefix("fp_")
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if not original:
				continue
			var stem := "arms" if mesh.name.begins_with("arms") else item
			var paint := original.duplicate() as BaseMaterial3D
			paint.albedo_texture = load(DIR + stem + "_color.jpg")
			paint.normal_texture = load(DIR + stem + "_normal.jpg")
			var packed: Texture2D = load(DIR + stem + "_orm.jpg")
			if paint is ORMMaterial3D:
				paint.orm_texture = packed
			elif paint is StandardMaterial3D:
				paint.ao_texture = packed
				paint.roughness_texture = packed
				paint.metallic_texture = packed
			if not paint.albedo_texture or not paint.normal_texture or not packed:
				push_error("Missing first-person maps for " + stem)
				continue
			mesh.mesh.surface_set_material(i, paint)
	return scene
