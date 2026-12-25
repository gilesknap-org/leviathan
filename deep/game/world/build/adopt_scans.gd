extends SceneTree
# Puts the scanned pieces (deep/tools/world/scan_models.py) over the kit's of the same name. Runs after bake_kit.gd and adopt_kit.gd.
# Only the look changes: kit.json and the collision shapes stay as they are, so levels need no new build.

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/kit.json"))
	var raw := RawMesh.new(dir + "/kit.bin")
	for id: String in table:
		var maker := ImporterMesh.new()
		var tris := 0
		for s: Dictionary in table[id]:
			var tool := SurfaceTool.new()
			tool.create_from_arrays(raw.arrays(s))
			tool.generate_tangents()
			var a := tool.commit_to_arrays()
			tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, WorldMaterials.find(s.m), s.m)
		maker.generate_lods(40.0, 60.0, [])
		# A name with a level in it is that level's own dressing
		ResourceSaver.save(maker.get_mesh(), ("res://levels/" if "/" in id else "res://world/kit/") + id + ".res", ResourceSaver.FLAG_COMPRESS)
		print("scan %-14s %6d tris" % [id, tris])
	quit()
