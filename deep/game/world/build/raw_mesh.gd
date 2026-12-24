class_name RawMesh
# Reads the meshes written by deep/tools/world: a JSON table of offsets and one binary file.

var file: FileAccess

func _init(path: String) -> void:
	file = FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("Cannot open " + path)

func _bytes(at: Array) -> PackedByteArray:
	file.seek(int(at[0]))
	return file.get_buffer(int(at[1]))

func arrays(s: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _bytes(s.v).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = _bytes(s.n).to_vector3_array()
	var raw := _bytes(s.c)
	var colors := PackedColorArray()
	colors.resize(raw.size() / 4)
	for i in colors.size():
		colors[i] = Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3])
	a[Mesh.ARRAY_COLOR] = colors
	if s.has("uv"):
		a[Mesh.ARRAY_TEX_UV] = _bytes(s.uv).to_vector2_array()
	a[Mesh.ARRAY_INDEX] = _bytes(s.i).to_int32_array()
	return a

## Surfaces with material names. auto_lod asks Godot for LODs, for meshes made of separate pieces.
func mesh(surfaces: Array, auto_lod: bool, swap := {}) -> ArrayMesh:
	var maker := ImporterMesh.new()
	for s: Dictionary in surfaces:
		var lods := {}
		for l: Array in s.get("lods", []):
			lods[float(l[0])] = _bytes(l[1]).to_int32_array()
		var id: String = swap.get(s.m, s.m)
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays(s), [], lods, WorldMaterials.find(id), id)
	if auto_lod:
		maker.generate_lods(40.0, 60.0, [])
	return maker.get_mesh()

func faces(v: Array, i: Array) -> PackedVector3Array:
	var points := _bytes(v).to_vector3_array()
	var index := _bytes(i).to_int32_array()
	var out := PackedVector3Array()
	out.resize(index.size())
	for k in index.size():
		out[k] = points[index[k]]
	return out

func points(v: Array) -> PackedVector3Array:
	return _bytes(v).to_vector3_array()

func ints(i: Array) -> PackedInt32Array:
	return _bytes(i).to_int32_array()

func floats(f: Array) -> PackedFloat32Array:
	return _bytes(f).to_float32_array()
