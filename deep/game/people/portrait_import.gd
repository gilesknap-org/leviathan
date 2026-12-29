@tool
extends EditorScenePostImport
# Apply to the shared model once, including actors instantiated directly by a cutscene.
func _post_import(scene: Node) -> Object:
	var who := get_source_file().get_file().get_basename()
	var materials := {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var base := node.mesh.surface_get_material(i) as StandardMaterial3D
			if not base:
				continue
			var cloth := base.resource_name in [who, "vance_home"] or (node.name.ends_with("_headgear") and base.resource_name == who + "_3")
			if not cloth and base.resource_name not in [who + "_2", "vance_hands"]:
				continue
			if not materials.has([base, cloth]):
				var paint := ShaderMaterial.new()
				paint.resource_name = base.resource_name
				paint.shader = load("res://people/wardrobe.gdshader" if cloth else "res://people/portrait.gdshader")
				paint.set_shader_parameter(&"pigment", base.albedo_texture)
				paint.set_shader_parameter(&"tint", base.albedo_color)
				paint.set_shader_parameter(&"relief", base.normal_texture)
				paint.set_shader_parameter(&"surface", base.roughness_texture)
				paint.set_shader_parameter(&"rough", base.roughness)
				materials[[base, cloth]] = paint
			node.mesh.surface_set_material(i, materials[[base, cloth]])
	return scene
