extends Node
# Exercise the imported rigs through the real enemy setup, including severable meshes and ragdolls.
func run() -> Array[String]:
	var problems: Array[String] = []
	for id: String in ["skitter", "host"]:
		var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
		add_child(e)
		# Headless enemy setup skips materials. Exercise the same assignment as the renderer.
		if e.model._silent:
			e.model._own_light()
		var model := e.model
		var sk := model.skeleton
		var errors: Array[String] = []
		var surfaces := 0
		for node: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
			if not node.skin:
				continue
			for slot in node.mesh.get_surface_count():
				surfaces += 1
				var mat := node.get_active_material(slot) as ShaderMaterial
				if id == "skitter" and (not mat or not mat.get_shader_parameter(&"mapped") or not mat.get_shader_parameter(&"living")):
					errors.append("missing tissue mask on " + node.name)
		if surfaces != (1 if id == "skitter" else 3):
			errors.append("draw surface count")
		for key: String in model.info:
			var spec: Variant = model.info[key]
			if spec is Dictionary and "length" in spec:
				if not model.has_clip(key) or absf(model.length(key) - spec.length) > .001:
					errors.append("clip " + key)
		for bone: String in model.info.weak_bones:
			if RigHitboxes.find_bone(sk, [bone]) < 0:
				errors.append("bone " + bone)
		for name: String in model.info.get("dismember", {}):
			if not model.skin_mesh(name):
				errors.append("mesh " + name)
		for key: StringName in [&"body", &"head", &"weak"]:
			if not model.part_node(key):
				errors.append("hitbox " + key)
		var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://enemies/body_sizes.json"))
		var saved := {}
		for entry: Array in reference[id].outline:
			saved[entry[0]] = entry.slice(1)
		var parts := BodyMap.parts(id, sk)
		if parts.size() != 20 or parts.size() != saved.size():
			errors.append("bone count")
		for p in parts:
			var bone := sk.get_bone_name(p.bone)
			var row: Array = saved[bone]
			if (p.parent >= 0 and sk.get_bone_name(p.parent) != row[0]) or (p.parent < 0 and row[0] != ""):
				errors.append("parent " + bone)
			if p.box != AABB(Vector3(row[1],row[2],row[3]), Vector3(row[4],row[5],row[6])):
				errors.append("bounds " + bone)
		var doll := Ragdoll.start(model, Hit.make(50., &"rivet", null, e.aim_point(), Vector3.FORWARD))
		if not doll or doll.get_child_count() != parts.size():
			errors.append("physics bones")
		print("SKIN ", id, " bones ", sk.get_bone_count(), " physical ", parts.size(), " hitboxes ", model.hitboxes.size(), " errors ", errors)
		for problem in errors:
			problems.append(id + " " + problem)
		e.queue_free()
		await get_tree().process_frame
	return problems
