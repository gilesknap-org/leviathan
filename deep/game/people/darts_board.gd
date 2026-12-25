class_name DartsBoard
# The board as a model: sisal wedges, wires, numbers, in a cabinet with its doors open.

static func build(top: Node3D) -> Node3D:
	var board := Node3D.new()
	board.name = "Model"
	top.add_child(board)
	var wood := Build.paint("4a2f1b", 0.0, 0.55)
	Build.part(board, Build.block(Vector3(0.60, 0.62, 0.025), 0.006), wood, Vector3(0, 0, -0.0125))
	Build.part(board, Build.tube(0.2255, 0.2255, 0.03, 64), Build.paint("141210", 0.0, 0.85), Vector3(0, 0, -0.03), Vector3(90, 0, 0))
	var black := Build.paint("1c1915", 0.0, 0.95)
	var cream := Build.paint("cdb98d", 0.0, 0.95)
	var red := Build.paint("a3281f", 0.0, 0.9)
	var green := Build.paint("23603c", 0.0, 0.9)
	for row: Array in [[DartsRules.OUTER_BULL, DartsRules.TREBLE.x, black, cream], [DartsRules.TREBLE.x, DartsRules.TREBLE.y, red, green],
			[DartsRules.TREBLE.y, DartsRules.DOUBLE.x, black, cream], [DartsRules.DOUBLE.x, DartsRules.DOUBLE.y, red, green]]:
		for odd in 2:
			Build.part(board, _wedges(row[0], row[1], odd), row[2 + odd], Vector3(0, 0, -0.0455))
	Build.part(board, Build.tube(DartsRules.OUTER_BULL, DartsRules.OUTER_BULL, 0.002, 32), green, Vector3(0, 0, -0.0458), Vector3(90, 0, 0))
	Build.part(board, Build.tube(DartsRules.BULL, DartsRules.BULL, 0.002, 24), red, Vector3(0, 0, -0.0464), Vector3(90, 0, 0))
	var wire := Build.paint("b9bcbd", 1.0, 0.25)
	for r: float in [DartsRules.OUTER_BULL, DartsRules.TREBLE.x, DartsRules.TREBLE.y, DartsRules.DOUBLE.x, DartsRules.DOUBLE.y]:
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.0006
		ring.outer_radius = r + 0.0006
		ring.rings = 60
		ring.ring_segments = 5
		Build.part(board, ring, wire, Vector3(0, 0, -0.0462), Vector3(90, 0, 0))
	for i in 20:
		var a := (i + 0.5) * TAU / 20.0
		var way := Vector3(-sin(a), cos(a), 0)
		var spoke := Build.part(board, Build.tube(0.0006, 0.0006, DartsRules.DOUBLE.y - DartsRules.OUTER_BULL, 5), wire, way * (DartsRules.DOUBLE.y + DartsRules.OUTER_BULL) * 0.5 + Vector3(0, 0, -0.0462))
		spoke.rotation.z = a
		var number := Label3D.new()
		number.text = str(DartsRules.ORDER[i])
		number.font = Look.font(&"SemiBold")
		number.font_size = 64
		number.pixel_size = 0.00042
		number.modulate = Color("d9d6cc")
		number.outline_size = 0
		number.shaded = true
		number.double_sided = false
		var b := i * TAU / 20.0
		number.position = Vector3(-sin(b), cos(b), 0) * 0.197 + Vector3(0, 0, -0.047)
		number.rotation = Vector3(0, PI, b)
		board.add_child(number)
	# Cabinet doors, folded back, with chalk slates inside.
	for s: float in [-1.0, 1.0]:
		var door := Build.joint(board, "door", Vector3(s * 0.30, 0, -0.02), Vector3(0, s * 14, 0))
		Build.part(door, Build.block(Vector3(0.30, 0.62, 0.022), 0.005), wood, Vector3(s * 0.15, 0, 0))
		Build.part(door, Build.block(Vector3(0.24, 0.54, 0.004), 0.001), Build.paint("20272a", 0.0, 0.9), Vector3(s * 0.15, 0, -0.013))
	return board

## Every other wedge between two radii, as one flat mesh facing -Z.
static func _wedges(r0: float, r1: float, odd: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.FORWARD)
	for i in range(odd, 20, 2):
		for k in 4:
			var a := (i - 0.5 + k / 4.0) * TAU / 20.0
			var b := (i - 0.5 + (k + 1) / 4.0) * TAU / 20.0
			var p := [Vector3(-sin(a), cos(a), 0) * r0, Vector3(-sin(a), cos(a), 0) * r1, Vector3(-sin(b), cos(b), 0) * r1, Vector3(-sin(b), cos(b), 0) * r0]
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.FORWARD)
				st.add_vertex(p[v])
	return st.commit()
