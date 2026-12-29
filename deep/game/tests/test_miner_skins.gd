extends Node
# A headless death normally skips the ragdoll entirely. Exercise its construction directly.

func run() -> Array[String]:
	var bad: Array[String] = []
	for kind: String in ["host", "skitter"]:
		var actor: Enemy = load("res://enemies/%s.tscn" % kind).instantiate()
		add_child(actor)
		var model := actor.model
		var rig := model.skeleton
		var parts := BodyMap.parts(actor.id, rig)
		var meshes := rig.find_children("*", "MeshInstance3D", true, false)
		var triangles := 0
		for node: MeshInstance3D in meshes:
			if not node.skin or node.mesh.get_surface_count() != 1:
				bad.append("%s has extra draws or lost its skin" % node.name)
				continue
			triangles += node.mesh.surface_get_array_index_len(0) / 3
		if triangles <= 0 or triangles > (60000 if kind == "host" else 25000):
			bad.append("%s has %d triangles" % [kind, triangles])
		for key: String in model.info:
			if model.info[key] is Dictionary and model.info[key].has("length"):
				if not model.has_clip(key) or absf(model.length(key) - model.info[key].length) > .001:
					bad.append("%s clip duration changed for %s" % [kind, key])
		if not model.part_node(&"weak") or not model.part_node(&"head"):
			bad.append("%s is missing a target" % kind)
		for part: StringName in actor.loose_parts:
			var piece := model.skin_mesh(actor.loose_parts[part])
			model.detach(part, Vector3.UP)
			if not piece or piece.visible:
				bad.append("%s failed to shed %s" % [kind, part])
		var doll := Ragdoll.start(model, Hit.new())
		if not doll or doll.get_child_count() != parts.size():
			bad.append("%s has no matching ragdoll" % kind)
		else:
			for p in parts:
				if p.bone < 0 or not p.box.has_volume() or p.parent >= p.bone:
					bad.append("%s has an invalid physical joint" % kind)
			await get_tree().physics_frame
			doll.physical_bones_stop_simulation()
		actor.free()
	return bad
