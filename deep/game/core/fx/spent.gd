extends RefCounted
# Cross section of an empty cartridge, from the primer to the bottom of
# the bore. All the bands share one surface. Dimensions are in metres.
const SEGMENTS := 12

static func build(shell: bool) -> ArrayMesh:
	var h := 0.0375 if shell else 0.009
	var r := 0.016 if shell else 0.011
	var head := -h + (0.016 if shell else 0.005)
	var rings := [
		Vector2(0, -h), Vector2(0.28 * r, -h), Vector2(0.34 * r, -h), Vector2(r, -h),
		Vector2(r, -h + 0.002), Vector2(r * 0.85, -h + 0.0025), Vector2(r * 0.93, head),
		Vector2(r * 0.88, head + 0.0004), Vector2(r * 0.88, h - 0.001), Vector2(r * 0.83, h),
		Vector2(r * 0.73, h), Vector2(r * 0.73, h - 0.004), Vector2(r * 0.73, -h + 0.004), Vector2(0, -h + 0.004),
	]
	var wall := "b1331a" if shell else "e8b461"
	var colors := ["e6cfac", "57331d", "edba67", "efc97e", "866137", "ce963f", "9f733d",
		wall, wall, "f0bc71", "80512e", "351c10", "130e0b"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		var a: Vector2 = rings[i]
		var b: Vector2 = rings[i + 1]
		var step := (b - a).normalized()
		st.set_color(Color(colors[i]).srgb_to_linear())
		var base := i * SEGMENTS * 2
		for j in SEGMENTS:
			var angle := TAU * j / SEGMENTS
			var radial := Vector3(cos(angle), 0, sin(angle))
			st.set_normal(radial * step.y - Vector3.UP * step.x)
			st.add_vertex(radial * a.x + Vector3.UP * a.y)
			st.add_vertex(radial * b.x + Vector3.UP * b.y)
			var here := base + 2 * j
			var next := base + 2 * ((j + 1) % SEGMENTS)
			if a.x > 0:
				for index: int in [here, next, here + 1]:
					st.add_index(index)
			if b.x > 0:
				for index: int in [here + 1, next, next + 1]:
					st.add_index(index)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.metallic = 0.28 if shell else 0.74
	paint.roughness = 0.31
	st.set_material(paint)
	return st.commit()
