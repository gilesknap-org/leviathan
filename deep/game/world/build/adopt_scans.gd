extends SceneTree
# Puts the scanned pieces (deep/tools/world/scan_models.py) over the kit's of the same name. Runs after bake_kit.gd and adopt_kit.gd.
# Only the look changes: kit.json and the collision shapes stay as they are, so levels need no new build. A name of its own (wall_panel_b)
# gets the entry of the piece it is a variant of, as does rubble_rock.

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

## What stays of the artist's model. above: whatever stood on it higher than this, `within` so far from the middle (a desk's typewriter and
## cups, a table's trays). label: its printed labels. of: only what is made of these. but: all except what lies in this box (the bench's drill).
const STAYS := {
	"desk": {above = 0.783, within = 9.0}, "table_mess": {above = 0.7635, within = 0.95},
	"locker_open": {of = ["mat_home", "mat_rubber", "mat_steel_painted_red", "mat_steel_painted_cream"]},
	"crate_wood": {label = true}, "crate_wood_small": {label = true}, "crate_stack": {label = true}, "crate_steel": {label = true},
	"barrel_teal": {of = ["mat_sign"]}, "barrel_group": {of = ["mat_sign"]}, "gas_bottles": {of = ["mat_sign"]},
	"workbench": {but = AABB(Vector3(-0.90, 0.915, -0.20), Vector3(0.35, 0.80, 0.45))}, "pump_four_dismantled": {label = true},
}
const LAMPS := {"mat_emissive_warm": "lamp_glass", "mat_emissive_green": "lamp_green"}

func _keep(id: String, maker: ImporterMesh) -> void:
	var row: Dictionary = STAYS[id]
	var top := (load("res://models/props/%s.glb" % id) as PackedScene).instantiate()
	for node: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		var xf := node.transform
		var up := node.get_parent()
		while up != top and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		for s in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(s)
			if mat == null or (row.has("label") and not mat.resource_name.begins_with("own_")) or (row.has("of") and mat.resource_name not in row.of):
				continue
			var from := MeshDataTool.new()
			from.create_from_surface(node.mesh, s)
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var found := false
			for f in from.get_face_count():
				if row.has("above") and range(3).any(func(k: int) -> bool:
						var p := xf * from.get_vertex(from.get_face_vertex(f, k))
						return p.y < row.above or absf(p.x) > row.within):
					continue
				if row.has("but") and (row.but as AABB).has_point(xf * ((from.get_vertex(from.get_face_vertex(f, 0)) + from.get_vertex(from.get_face_vertex(f, 1)) + from.get_vertex(from.get_face_vertex(f, 2))) / 3.0)):
					continue
				found = true
				for k in 3:
					var i := from.get_face_vertex(f, k)
					tool.set_normal((xf.basis * from.get_vertex_normal(i)).normalized())
					tool.set_color(from.get_vertex_color(i))
					tool.set_uv(from.get_vertex_uv(i))
					tool.add_vertex(xf * from.get_vertex(i))
			var look := _printed(mat) if mat.resource_name.begins_with("own_") else WorldMaterials.find(LAMPS.get(mat.resource_name, mat.resource_name))
			if found and look:
				tool.index()
				tool.generate_tangents()
				maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, look, mat.resource_name)
	top.free()

## A label with its own picture, as adopt_kit.gd makes it.
func _printed(from: Material) -> Material:
	var m := (from as BaseMaterial3D).duplicate() as BaseMaterial3D
	m.vertex_color_use_as_albedo = false
	m.resource_name = from.resource_name
	return m

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/kit.json"))
	var raw := RawMesh.new(dir + "/kit.bin")
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/kit/kit.json"))
	var added := false
	for id: String in table:
		var maker := ImporterMesh.new()
		var tris := 0
		for s: Dictionary in table[id]:
			var tool := SurfaceTool.new()
			tool.create_from_arrays(raw.arrays(s))
			if s.m.get_file().begins_with("scan_") or s.m.begins_with("mat_"):
				tool.generate_tangents()
			var a := tool.commit_to_arrays()
			tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, WorldMaterials.find(s.m), s.m)
		if STAYS.has(id):
			_keep(id, maker)
		if not id.begins_with("wall_tile") and id != "floor_white":  # single tiles on mortar: thinned out, the mortar comes through
			maker.generate_lods(40.0, 60.0, [])
		# A name with a level in it is that level's own dressing
		var mesh := maker.get_mesh()
		ResourceSaver.save(mesh, ("res://levels/" if "/" in id else "res://world/kit/") + id.replace("@", "-") + ".res", ResourceSaver.FLAG_COMPRESS)
		var model := RegEx.create_from_string("_([b-e]|(?<=rubble_)rock)(?=@|$)").sub(id, "")
		if model != id and kit.has(model):
			var entry: Dictionary = kit[model].duplicate()
			entry.merge({lo = _list(mesh.get_aabb().position), hi = _list(mesh.get_aabb().end), tris = tris}, true)
			added = added or not kit.has(id)
			kit[id] = entry
		if id.get_file().begins_with("crags"):
			_shape(maker, "res://levels/%s_shape.res" % id)
		print("scan %-14s %6d tris" % [id, tris])
	if added:
		FileAccess.open("res://world/kit/kit.json", FileAccess.WRITE).store_string(JSON.stringify(kit, "", true))
	quit()

func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]
