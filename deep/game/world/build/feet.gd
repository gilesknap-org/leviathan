extends SceneTree
# Some of the kit's furniture stops short of the floor. This gives it a plinth, feet or the missing post, as a surface of its own.
# Runs last of the kit's builders (build.sh kit, adopt); a piece that has it already is left alone. Collision stays as it was.

const FEET := {
	"desk": [[[-0.70, 0.0, -0.33], [-0.38, 0.09, 0.33]]],
	"counter": [[[-0.93, 0.0, -0.27], [0.93, 0.09, 0.32]]],
	"stove": [[[-0.93, 0.0, -0.27], [0.93, 0.09, 0.32]]],
	"fridge": [[[-0.38, 0.0, -0.36], [0.38, 0.07, 0.32]]],
	"fence": [[[1.975, 0.0, -0.025], [2.025, 2.49, 0.025]]],
}

func _init() -> void:
	for piece: String in FEET:
		var path := "res://world/kit/%s.res" % piece
		var mesh := load(path) as ArrayMesh
		if range(mesh.get_surface_count()).any(func(s: int) -> bool: return mesh.surface_get_name(s) == "feet"):
			continue
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: Array in FEET[piece]:
			var lo := Vector3(b[0][0], b[0][1], b[0][2])
			var hi := Vector3(b[1][0], b[1][1], b[1][2])
			var box := BoxMesh.new()
			box.size = hi - lo
			made.append_from(box, 0, Transform3D(Basis.IDENTITY, (lo + hi) * 0.5))
		var a := made.commit_to_arrays()
		var paint := PackedColorArray()
		paint.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		paint.fill(Color(0.15, 0.35, 0.0, 1.0))
		a[Mesh.ARRAY_COLOR] = paint
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var s := mesh.get_surface_count() - 1
		mesh.surface_set_name(s, "feet")
		mesh.surface_set_material(s, WorldMaterials.find("steel_dark"))
		ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		print("feet: ", piece)
	quit()
