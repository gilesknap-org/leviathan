class_name Ore
# Loose ore: how it looks, and the heaps it lies in.

const CELLS := 14

static var _look: StandardMaterial3D

static func look() -> StandardMaterial3D:
	if not _look:
		_look = StandardMaterial3D.new()
		_look.albedo_texture = load("res://world/textures/scan_pebbles/albedo.webp")
		_look.albedo_color = Color("c49a72")
		_look.uv1_triplanar = true
		_look.uv1_scale = Vector3.ONE * 0.8
		_look.roughness = 0.95
	return _look

## Lies on y = 0. `edge` high at the sides, which go straight down as in a tub, and `crown` in the middle; without an edge
## it is a round heap that runs out on the floor.
static func heap(half: Vector2, edge: float, crown: float, seed_ := 1) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var at := PackedVector3Array()
	for i in CELLS + 1:
		for k in CELLS + 1:
			var u := Vector2(i, k) / CELLS * 2.0 - Vector2.ONE
			var side := maxf(absf(u.x), absf(u.y)) > 0.99
			var middle := (1.0 - u.x * u.x) * (1.0 - u.y * u.y) if edge > 0.0 else 1.0 - u.length()
			var y := maxf(edge + (crown - edge) * middle, -0.03) + (0.0 if side else rng.randf_range(-0.07, 0.07) * crown)
			if not side:
				u += Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * 2.0 / CELLS
			at.append(Vector3(u.x * half.x, y, u.y * half.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var row := CELLS + 1
	for i in CELLS:
		for k in CELLS:
			var a := i * row + k
			for v: int in [a, a + row, a + 1, a + 1, a + row, a + row + 1]:
				st.add_vertex(at[v])
	if edge > 0.0:
		for i in CELLS:
			_side(st, at[i + 1], at[i])
			_side(st, at[CELLS * row + i], at[CELLS * row + i + 1])
			_side(st, at[i * row], at[(i + 1) * row])
			_side(st, at[(i + 1) * row + CELLS], at[i * row + CELLS])
	st.generate_normals()
	return st.commit()

static func _side(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var flat := Vector3(1, 0, 1)
	for v: Vector3 in [b, a, b * flat, a, a * flat, b * flat]:
		st.add_vertex(v)
