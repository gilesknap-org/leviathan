class_name LaidCable extends MeshInstance3D
# A cable along a way, clipped to what it passes. No body: it shows what feeds what.

const SIDES := 6

static func make(parent: Node3D, id: String, way: PackedVector3Array, colour := "b06a24", thick := 0.022) -> LaidCable:
	var c := LaidCable.new()
	c.name = id
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(along)
		for k in SIDES:
			var out := side * cos(TAU * k / SIDES) + up * sin(TAU * k / SIDES)
			st.set_normal(out)
			st.set_uv(Vector2(float(k) / SIDES, i))
			st.add_vertex(way[i] + out * thick)
	for i in way.size() - 1:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			for v: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				st.add_index(v)
	c.mesh = st.commit()
	c.material_override = Build.paint(colour, 0.0, 0.6)
	parent.add_child(c)
	return c
