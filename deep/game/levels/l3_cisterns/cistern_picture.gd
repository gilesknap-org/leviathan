class_name CisternPicture extends Node3D
# A sheet of paper with one of our own pictures on it (pictures.py). Faces its own -Z; plain paper behind.

@export var picture := ""
@export var width := 0.3
@export var height := 0.42
@export var curl := 0.02

func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	for j in n + 1:
		for i in n + 1:
			var u := float(i) / n
			var v := float(j) / n
			var lift := curl * (pow(absf(u * 2.0 - 1.0), 3.0) * 0.6 + pow(v, 4.0))
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3((0.5 - u) * width, (0.5 - v) * height, -lift))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://levels/l3_cisterns/textures/%s.webp" % picture)
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.material_override = mat
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.visibility_range_end = 40.0
	add_child(m)
	var back := m.duplicate() as MeshInstance3D
	var plain := Build.paint("a59a7c", 0.0, 0.95).duplicate() as StandardMaterial3D
	plain.cull_mode = BaseMaterial3D.CULL_FRONT
	back.material_override = plain
	add_child(back)
