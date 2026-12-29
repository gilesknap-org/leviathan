extends Node
# Verify what a fresh import put in the scenes, including the less frequent
# ladder, flare and injector hands. Their glow still comes from the old bake.

func run() -> Array[String]:
	var bad: Array[String] = []
	var shared: Array = []
	for item: String in ["arms", "rivet", "breacher", "spanner", "arc", "grapple", "flare", "injector"]:
		var scene: Node = load("res://models/gear/fp_%s.glb" % item).instantiate()
		var seen := {}
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var stem := "arms" if mesh.name.begins_with("arms") else item
			seen[stem] = true
			var m := mesh.get_active_material(0) as StandardMaterial3D
			if not m or not m.normal_enabled or not m.ao_enabled or m.metallic_texture != m.roughness_texture or m.metallic_texture != m.ao_texture:
				bad.append(item + " lost the packed surface response on " + stem)
				continue
			var maps := [m.albedo_texture, m.normal_texture, m.ao_texture]
			for i in 3:
				var expected := "res://models/gear/wear/%s_%s.jpg" % [stem, ["color", "normal", "orm"][i]]
				if not maps[i] or maps[i].resource_path != expected:
					bad.append(item + " missing " + expected)
			if stem == "arms":
				if shared and shared != maps:
					bad.append(item + " duplicated the gloves")
				shared = maps
			elif item in ["rivet", "arc", "grapple", "flare", "injector"]:
				var source := "res://models/gear/fp_%s_fp_%s_emit.jpg" % [item, item]
				if not m.emission_enabled or not m.emission_texture or m.emission_texture.resource_path != source:
					bad.append(item + " changed the light map")
		if not seen.has(item) or not seen.has("arms"):
			bad.append(item + " missing a mesh")
		scene.free()
	return bad
