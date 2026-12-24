class_name NoteShape
# The outline that goes with each note, about one unit across, for signs in brass, chalk, light and ink.

static var _outlines := {}

static func of(note: StringName) -> PackedVector2Array:
	return outline(Phrases.shape(note))

static func outline(shape: StringName) -> PackedVector2Array:
	if not _outlines.has(shape):
		_outlines[shape] = _make(shape)
	return _outlines[shape]

static func _make(shape: StringName) -> PackedVector2Array:
	var out := PackedVector2Array()
	match shape:
		&"round":
			for i in 24:
				out.append(Vector2.from_angle(TAU * i / 24.0) * 0.44)
		&"square":
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				out.append(c * 0.39)
		&"cross":
			for i in 4:
				var arm := Vector2.from_angle(PI * 0.5 * i)
				var side := arm.orthogonal() * -0.17
				out.append_array([arm * 0.17 - side, arm * 0.5 - side, arm * 0.5 + side])
		&"triangle":
			for i in 3:
				out.append(Vector2.from_angle(PI * 0.5 + TAU * i / 3.0) * 0.56 - Vector2(0, 0.08))
		&"diamond":
			for c: Vector2 in [Vector2(0, -0.58), Vector2(0.36, 0), Vector2(0, 0.58), Vector2(-0.36, 0)]:
				out.append(c)
		&"star":
			for i in 10:
				out.append(Vector2.from_angle(PI * 0.5 + TAU * i / 10.0) * (0.56 if i % 2 == 0 else 0.24))
		&"crescent":
			# The moon, open to the right.
			for i in 17:
				out.append(Vector2.from_angle(lerpf(PI * 0.32, PI * 1.68, i / 16.0)) * 0.5)
			for i in range(1, 14):
				var a := lerpf(PI * 1.551, PI * 0.449, i / 14.0)
				out.append(Vector2(0.2, 0) + Vector2.from_angle(a) * 0.4255)
		&"spiral":
			# A shell: a band winding in.
			var turns := 1.6
			for i in 30:
				var t := i / 29.0
				out.append(Vector2.from_angle(t * turns * TAU) * lerpf(0.52, 0.1, t))
			for i in range(29, -1, -1):
				var t := i / 29.0
				out.append(Vector2.from_angle(t * turns * TAU) * (lerpf(0.52, 0.1, t) - lerpf(0.13, 0.07, t)))
	return out

## Cut from a sheet, facing +Z.
static func add(m: Mold, material: String, note: StringName, size: float, thick: float, at: Variant, bevel := 0.0) -> void:
	var line := PackedVector2Array()
	for p in of(note):
		line.append(p * size)
	m.plate(material, line, thick, at, bevel)

static func mesh(note: StringName, size: float, thick := 0.0) -> ArrayMesh:
	var key := "%s/%s/%s" % [note, size, thick]
	if not _outlines.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		var line := of(note)
		for i in Geometry2D.triangulate_polygon(line):
			st.set_uv(line[i])
			st.add_vertex(Vector3(line[i].x, line[i].y, thick) * size)
		_outlines[key] = st.commit()
	return _outlines[key]
