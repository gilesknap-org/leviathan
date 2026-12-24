extends SceneTree
# Turns the raw kit into res://world/kit/<name>.res meshes, collision shapes and kit.json.

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/kit.json"))
	var raw := RawMesh.new(dir + "/kit.bin")
	var out := {}
	for id: String in table:
		var row: Dictionary = table[id]
		var file := "res://world/kit/" + id.replace("@", "-")
		var mesh := raw.mesh(row.surfaces, true)
		ResourceSaver.save(mesh, file + ".res", ResourceSaver.FLAG_COMPRESS)
		var entry := {lo = row.lo, hi = row.hi, far = row.far, tris = row.tris}
		if row.collide is Array:
			entry.boxes = row.collide
		elif row.collide == "hull" or row.collide == "mesh":
			var faces := mesh.get_faces()
			var shape: Shape3D
			if row.collide == "hull":
				shape = ConvexPolygonShape3D.new()
				var settings := MeshConvexDecompositionSettings.new()
				settings.max_convex_hulls = 1
				shape = mesh.create_convex_shape(true, true)
			else:
				shape = ConcavePolygonShape3D.new()
				shape.set_faces(faces)
			ResourceSaver.save(shape, file + ".shape.res", ResourceSaver.FLAG_COMPRESS)
			entry.shape = true
		out[id] = entry
	var f := FileAccess.open("res://world/kit/kit.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", true))
	print("kit: %d pieces" % out.size())
	quit()
