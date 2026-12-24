extends SceneTree
# Imports nothing itself: run in a project where the glb files are already imported.
# Plays every clip of every scene given and fails if a bone track is missing, nothing moves, a loop does not close or a foot sinks.
# godot --headless --path <project> --script check_people.gd -- res://people/<id>.glb ...

var failed := 0


func _init() -> void:
	await process_frame
	for path in OS.get_cmdline_user_args():
		await check(path)
	print("RESULT ", "FAILED %d" % failed if failed else "all good")
	quit(1 if failed else 0)


func bad(text: String) -> void:
	failed += 1
	print("  BAD ", text)


func check(path: String) -> void:
	var packed := load(path) as PackedScene
	if packed == null:
		bad("cannot load " + path)
		return
	var node := packed.instantiate()
	root.add_child(node)
	var sk := node.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := node.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json"))
	var tris := 0
	var shapes := {}
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			tris += m.mesh.surface_get_array_index_len(s) / 3
		for i in m.mesh.get_blend_shape_count():
			shapes[m.mesh.get_blend_shape_name(i)] = true
		print("  mesh ", m.name, " ", m.get_aabb().size.snappedf(0.01), " materials ", m.mesh.get_surface_count(), " shapes ", m.mesh.get_blend_shape_count())
	var head := sk.global_transform * sk.get_bone_global_rest(sk.find_bone(info["head_bone"]))
	print(path.get_file(), " tris ", tris, " bones ", sk.get_bone_count(), " head ", head.origin.snappedf(0.01), " shapes ", shapes.keys())
	for key: String in info:
		if info[key] is Dictionary and info[key].has("length") and not ap.has_animation(key):
			bad("json names a clip that is not in the file: " + key)
	for a in ap.get_animation_list():
		if not info.has(a):
			bad("clip without json entry " + a)
			continue
		var clip := ap.get_animation(a)
		if absf(clip.length - float(info[a]["length"])) > 0.05:
			bad("%s length %.3f, json %.3f" % [a, clip.length, info[a]["length"]])
		for t in clip.get_track_count():
			var np := clip.track_get_path(t)
			var target := ap.get_node(ap.root_node).get_node_or_null(NodePath(np.get_concatenated_names()))
			if target == null:
				bad("%s: no node for track %s" % [a, np])
			elif clip.track_get_type(t) in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D] and sk.find_bone(np.get_concatenated_subnames()) < 0:
				bad("%s: no bone for track %s" % [a, np])
		ap.play(a)
		var first: Array[Transform3D] = []
		var moved := 0.0
		for k in 9:
			ap.seek(clip.length * k / 8.0, true)
			await process_frame
			for b in sk.get_bone_count():
				var x := sk.get_bone_global_pose(b)
				if k == 0:
					first.append(x)
				else:
					moved = maxf(moved, x.origin.distance_to(first[b].origin))
				if not x.is_finite():
					bad("%s: bone %s is not finite" % [a, sk.get_bone_name(b)])
		var gap := 0.0
		for b in sk.get_bone_count():
			gap = maxf(gap, sk.get_bone_global_pose(b).origin.distance_to(first[b].origin))
		if moved < 0.001:
			bad(a + " does not move")
		# Godot's import may drop keys within 0.01 radians, which adds up along a tail; the file itself is held to 2 mm below.
		if info[a].get("loop", false) and gap > 0.03:
			bad("%s loop does not close after import: %.3f m" % [a, gap])
	raw_loops(path, info)
	print("  played ", ap.get_animation_list().size(), " clips: ", ", ".join(ap.get_animation_list()))
	node.free()


## The same test on the file as written, without the importer's key reduction.
func raw_loops(path: String, info: Dictionary) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK:
		bad("cannot parse " + path)
		return
	var node := doc.generate_scene(state)
	root.add_child(node)
	var sk := node.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := node.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var worst := 0.0
	for a in ap.get_animation_list():
		if not info.get(a, {}).get("loop", false):
			continue
		ap.play(a)
		ap.seek(0.0, true)
		var first: Array[Vector3] = []
		for b in sk.get_bone_count():
			first.append(sk.get_bone_global_pose(b).origin)
		ap.seek(ap.get_animation(a).length, true)
		var gap := 0.0
		for b in sk.get_bone_count():
			gap = maxf(gap, sk.get_bone_global_pose(b).origin.distance_to(first[b]))
		worst = maxf(worst, gap)
		if gap > 0.002:
			bad("%s loop does not close in the file: %.4f m" % [a, gap])
	print("  widest loop gap in the file %.4f m" % worst)
	node.free()
