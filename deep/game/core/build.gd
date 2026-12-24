class_name Build
# Small meshes and materials made in code, for placeholders and simple props.

static var _materials := {}
static var _grain: NoiseTexture2D

## A box with bevelled edges, so it catches light like something machined.
static func block(size: Vector3, bevel := 0.0) -> Mesh:
	if bevel <= 0.0:
		bevel = minf(size.x, minf(size.y, size.z)) * 0.12
	var h := size * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for axis in 3:
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			# Face.
			var face: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[axis] = h[axis] * side
				p[a] = c.x * (h[a] - bevel)
				p[b] = c.y * (h[b] - bevel)
				face.append(p)
			_quad(st, face, side < 0.0)
			# Edge strips between this axis' faces and the next axis' faces.
			for side_a: float in [-1.0, 1.0]:
				var strip: Array[Vector3] = []
				for end: float in [-1.0, 1.0]:
					var p := Vector3.ZERO
					p[axis] = h[axis] * side
					p[a] = side_a * (h[a] - bevel)
					p[b] = end * (h[b] - bevel)
					strip.append(p)
				for end: float in [1.0, -1.0]:
					var p := Vector3.ZERO
					p[axis] = side * (h[axis] - bevel)
					p[a] = side_a * h[a]
					p[b] = end * (h[b] - bevel)
					strip.append(p)
				_quad(st, strip, side * side_a > 0.0)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				var i := h - Vector3.ONE * bevel
				var tri: Array[Vector3] = [Vector3(h.x, i.y, i.z) * s, Vector3(i.x, h.y, i.z) * s, Vector3(i.x, i.y, h.z) * s]
				if x * y * z > 0.0:
					tri.reverse()
				for p in tri:
					st.add_vertex(p)
	st.generate_normals()
	return st.commit()

static func _quad(st: SurfaceTool, p: Array[Vector3], flip: bool) -> void:
	for i: int in ([0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]):
		st.add_vertex(p[i])

static func tube(top: float, bottom: float, height: float, sides := 14) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return m

static func ball(size: Vector3, sides := 14) -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = sides
	m.rings = sides / 2
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	var arrays := st.commit_to_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		points[i] *= size
		normals[i] = (normals[i] / size).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

## A worn painted or bare surface. `glow` is emission energy in the same colour.
static func paint(color: String, metallic := 0.0, roughness := 0.7, glow := 0.0) -> StandardMaterial3D:
	var key := "%s/%s/%s/%s" % [color, metallic, roughness, glow]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.metallic = metallic
		m.roughness = roughness
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.2
		if DisplayServer.get_name() != "headless":
			m.normal_enabled = true
			m.normal_texture = _noise()
			m.normal_scale = 0.35
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = Color(color)
			m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]

static func _noise() -> NoiseTexture2D:
	if not _grain:
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 5
		_grain = NoiseTexture2D.new()
		_grain.noise = n
		_grain.as_normal_map = true
		_grain.bump_strength = 6.0
		_grain.seamless = true
		_grain.width = 256
		_grain.height = 256
	return _grain

static func part(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO, turn := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation_degrees = turn
	parent.add_child(m)
	return m

static func joint(parent: Node3D, name_: String, at := Vector3.ZERO, turn := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = at
	n.rotation_degrees = turn
	parent.add_child(n)
	return n
