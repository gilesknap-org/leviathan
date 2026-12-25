extends SceneTree
# Puts the scanned pieces (deep/tools/world/scan_models.py) over the kit's of the same name. Runs after bake_kit.gd and adopt_kit.gd.
# Only the look changes: kit.json and the collision shapes stay as they are, so levels need no new build.

## What stops a boot or a bullet: the coarsest detail level that still follows the rock to a few centimetres.
func _shape(maker: ImporterMesh, path: String) -> void:
	var faces := PackedVector3Array()
	for s in maker.get_surface_count():
		var v: PackedVector3Array = maker.get_surface_arrays(s)[Mesh.ARRAY_VERTEX]
		var use: PackedInt32Array = maker.get_surface_arrays(s)[Mesh.ARRAY_INDEX]
		for k in maker.get_surface_lod_count(s):
			if maker.get_surface_lod_size(s, k) < 0.10:
				use = maker.get_surface_lod_indices(s, k)
		for i in use:
			faces.append(v[i])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	print("shape %s %d tris" % [path.get_file(), faces.size() / 3])
	ResourceSaver.save(shape, path, ResourceSaver.FLAG_COMPRESS)

## What stood on the artist's model, above this height, and stays on the scan: the desk's typewriter, tray and cups.
const TOPS := {"desk": 0.783}

func _keep(id: String, maker: ImporterMesh) -> void:
	var top := (load("res://models/props/%s.glb" % id) as PackedScene).instantiate()
	for node: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		var xf := node.transform
		var up := node.get_parent()
		while up != top and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		for s in node.mesh.get_surface_count():
			var from := MeshDataTool.new()
			from.create_from_surface(node.mesh, s)
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var found := false
			for f in from.get_face_count():
				if range(3).any(func(k: int) -> bool: return (xf * from.get_vertex(from.get_face_vertex(f, k))).y < TOPS[id]):
					continue
				found = true
				for k in 3:
					var i := from.get_face_vertex(f, k)
					tool.set_normal((xf.basis * from.get_vertex_normal(i)).normalized())
					tool.set_color(from.get_vertex_color(i))
					tool.set_uv(from.get_vertex_uv(i))
					tool.add_vertex(xf * from.get_vertex(i))
			var mat := node.mesh.surface_get_material(s)
			if found and WorldMaterials.find(mat.resource_name):
				tool.index()
				tool.generate_tangents()
				maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, WorldMaterials.find(mat.resource_name), mat.resource_name)
	top.free()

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
			if s.m.get_file().begins_with("scan_"):
				tool.generate_tangents()
			var a := tool.commit_to_arrays()
			tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, WorldMaterials.find(s.m), s.m)
		if TOPS.has(id):
			_keep(id, maker)
		maker.generate_lods(40.0, 60.0, [])
		# A name with a level in it is that level's own dressing
		ResourceSaver.save(maker.get_mesh(), ("res://levels/" if "/" in id else "res://world/kit/") + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if id.get_file().begins_with("crags"):
			_shape(maker, "res://levels/%s_shape.res" % id)
		print("scan %-14s %6d tris" % [id, tris])
	quit()
