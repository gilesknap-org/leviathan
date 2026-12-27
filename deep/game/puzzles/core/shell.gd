class_name Shell
# Walls, floor and ceiling of a puzzle room, poured into a Mold. Clear inside `size`; everything else is outside it,
# within 0.32 m, apart from shallow ribs and rails. The door is 2 x 2.6 m in the middle of the front wall (z = 0).

const THICK := 0.3
const DOOR := Vector2(2.0, 2.6)

## opt: lower, upper, floor, ceiling, trim (materials), dado (height of the lower part), rib (metres between ribs), beams, boards,
## open (names of walls to leave out: "left", "right", "back"), surface.
static func station(m: Mold, size: Vector3, opt := {}) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var lower: String = "~" + opt.get("lower", "paint_teal")
	var upper: String = "~" + opt.get("upper", "paint_cream")
	var trim: String = opt.get("trim", "steel_dark")
	var dado: float = opt.get("dado", 1.15)
	var open: Array = opt.get("open", [])
	floor_of(m, size, opt)
	# Ceiling: slab, beams across, a rail down each side.
	m.grime = 0.25
	m.block(opt.get("ceiling", "concrete"), Vector3(w + THICK * 2, THICK, d + THICK * 2), Vector3(0, h + THICK * 0.5, -d * 0.5), 0.0, true, &"stone")
	if opt.get("beams", true):
		var spans := maxi(roundi(d / 2.0), 1)
		for i in spans:
			m.block(trim, Vector3(w, 0.16, 0.14), Vector3(0, h - 0.08, -d * (i + 0.5) / spans), 0.012)
			m.block(trim, Vector3(w, 0.025, 0.22), Vector3(0, h - 0.17, -d * (i + 0.5) / spans), 0.006)
	# Each wall: transform of its inner face, length.
	var walls := {
		left = [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w * 0.5, 0, -d * 0.5)), d],
		right = [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(w * 0.5, 0, -d * 0.5)), d],
		back = [Transform3D(Basis.IDENTITY, Vector3(0, 0, -d)), w],
	}
	for id: String in walls:
		if id not in open:
			wall(m, walls[id][0], walls[id][1], h, lower, upper, trim, dado, opt.get("rib", 2.0))
	# Front wall, in two halves and a lintel.
	var side := (w - DOOR.x) * 0.5
	for s: float in [-1.0, 1.0]:
		var face := Transform3D(Basis(Vector3.UP, PI), Vector3(s * (DOOR.x * 0.5 + side * 0.5), 0, 0))
		wall(m, face, side, h, lower, upper, trim, dado, opt.get("rib", 2.0))
	m.grime = 0.15
	m.block(upper, Vector3(DOOR.x, h - DOOR.y, THICK), Vector3(0, (h + DOOR.y) * 0.5, THICK * 0.5), 0.0, true)
	door_frame(m, trim)

static func floor_of(m: Mold, size: Vector3, opt := {}) -> void:
	var w := size.x
	var d := size.z
	var stuff: String = opt.get("floor", "concrete")
	var surface: StringName = opt.get("surface", &"stone")
	m.grime = 0.18
	m.solid_box(Vector3(w + THICK * 2, THICK, d + THICK * 2), Vector3(0, -THICK * 0.5, -d * 0.5), surface)
	if opt.get("boards", false):
		var wide := 0.19
		var n := ceili(w / wide)
		wide = w / n
		m.block("rubber", Vector3(w, 0.05, d + THICK), Vector3(0, -0.06, -d * 0.5 + THICK * 0.5), 0.0)
		var r := RandomNumberGenerator.new()
		r.seed = int(w * 100 + d)
		for i in n:
			var z := THICK
			var x := -w * 0.5 + (i + 0.5) * wide
			while z > -d + 0.05:
				var run := minf(r.randf_range(1.6, 3.4), z + d)
				m.grime = r.randf_range(0.08, 0.32)
				m.block(stuff, Vector3(wide - 0.006, 0.04, run - 0.006), Vector3(x, -0.02 + r.randf_range(-0.0015, 0.0), z - run * 0.5), 0.004)
				z -= run
	else:
		m.block(stuff, Vector3(w, 0.05, d + THICK), Vector3(0, -0.025, -d * 0.5 + THICK * 0.5), 0.0)

## A wall whose inner face is the XY plane of `face`, looking along its +Z, `long` metres centred.
static func wall(m: Mold, face: Transform3D, long: float, h: float, lower: String, upper: String, trim: String, dado: float, rib: float) -> void:
	var at := func(x: float, y: float, z: float) -> Transform3D: return face * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	m.solid_box(Vector3(long + THICK * 2, h, THICK), at.call(0, h * 0.5, -THICK * 0.5), &"stone" if upper.trim_prefix("~") in ["concrete", "tile_white", "old_stone"] else &"metal")
	# Rails and ribs end just short of the wall, whose end is in plain view where the next wall is left out
	var short := long - 0.004
	m.grime = 0.42
	m.block(trim, Vector3(short, 0.12, 0.054), at.call(0, 0.059, 0.0), 0.012)
	m.grime = 0.28
	m.block(lower, Vector3(long, dado, THICK), at.call(0, dado * 0.5, -THICK * 0.5), 0.0)
	m.grime = 0.08
	m.block(upper, Vector3(long, h - dado, THICK), at.call(0, (h + dado) * 0.5, -THICK * 0.5), 0.0)
	m.block(trim, Vector3(short, 0.06, 0.045), at.call(0, dado, 0.0), 0.012)
	m.grime = 0.2
	m.block(trim, Vector3(short, 0.09, 0.06), at.call(0, h - 0.045, 0.0), 0.012)
	if rib > 0.0:
		var n := maxi(roundi(long / rib), 1)
		for i in n + 1:
			var x := clampf(-long * 0.5 + long * i / n, 0.05 - short * 0.5, short * 0.5 - 0.05)
			m.block(trim, Vector3(0.1, h, 0.05), at.call(x, h * 0.5, 0.0), 0.01)
			for y: float in [0.3, dado + 0.2, h - 0.4]:
				m.drum(trim, 0.013, 0.012, face * Mold.turned(Vector3(x, y, 0.022), 0, 90), 8)

static func door_frame(m: Mold, trim: String) -> void:
	m.grime = 0.2
	for s: float in [-1.0, 1.0]:
		m.block(trim, Vector3(0.1, DOOR.y + 0.08, THICK + 0.08), Vector3(s * (DOOR.x * 0.5 + 0.045), (DOOR.y + 0.08) * 0.5, THICK * 0.5), 0.015)
	m.block(trim, Vector3(DOOR.x + 0.2, 0.1, THICK + 0.08), Vector3(0, DOOR.y + 0.045, THICK * 0.5), 0.015)

## Where the wall of a cave of this size is, at an angle about its middle and a height.
static func cave_wall(size: Vector3, a: float, y: float) -> Vector3:
	var part := clampf(y / size.y, 0.0, 0.98)
	var close := 1.0 if part < 0.62 else cos(asin((part - 0.62) / 0.38))
	var k := pow(pow(absf(cos(a)), 5.0) + pow(absf(sin(a)), 5.0), -0.2) * pow(close, 0.6)
	return Vector3(cos(a) * k * size.x * 0.5, y, sin(a) * k * size.z * 0.5 - size.z * 0.5)

## A hollow in the rock with a flat floor. Rounder with `round` near 1; `rough` metres of unevenness.
static func cave(m: Mold, size: Vector3, material: String, rough := 0.35, seed_ := 1, sky := false, detail := 0.42) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.32
	noise.fractal_octaves = 4
	var w := size.x
	var h := size.y
	var d := size.z
	var middle := Vector3(0, 0, -d * 0.5)
	var around := maxi(int((w + d) * 2.0 / detail), 24)
	var up := maxi(int(h * 1.7 / detail), 8)
	var points := []
	for j in up + 1:
		var row := []
		var t := float(j) / up
		for i in around:
			var a := TAU * i / around
			# A box with very soft corners, closing over the top.
			var c := cos(a)
			var s := sin(a)
			var k := pow(pow(absf(c), 5.0) + pow(absf(s), 5.0), -0.2)
			var over := clampf((t - 0.45) / 0.55, 0.0, 1.0)
			var close := cos(over * PI * 0.5) if not sky else 1.0
			var y := h * (t / 0.45 * 0.62 if t < 0.45 else 0.62 + 0.38 * sin(over * PI * 0.5))
			var flat := Vector3(c * k * w * 0.5 * pow(close, 0.6), y, s * k * d * 0.5 * pow(close, 0.6)) + middle
			var out := Vector3(c, 0.35 * over, s).normalized()
			# Rock is only ever added outside the clear size, or shaved off the corners.
			var n := noise.get_noise_3dv(flat) * 0.5 + 0.5
			flat += out * (n * rough - rough * 0.15)
			if t == 0.0:
				flat.y = -0.12
			row.append(flat)
		points.append(row)
	var b := m._bag(material)
	var normal := func(j: int, i: int) -> Vector3:
		var du: Vector3 = points[j][(i + 1) % around] - points[j][(i - 1 + around) % around]
		var dv: Vector3 = points[mini(j + 1, up)][i] - points[maxi(j - 1, 0)][i]
		var n := du.cross(dv).normalized()
		var inward: Vector3 = middle + Vector3.UP * h * 0.4 - points[j][i]
		return n if n.dot(inward) > 0.0 else -n
	for j in up:
		for i in around:
			var i1 := (i + 1) % around
			var q := [points[j][i], points[j][i1], points[j + 1][i1], points[j + 1][i]]
			var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
			if c.z > -1.2 and absf(c.x) < DOOR.x * 0.5 + 0.12 and c.y < DOOR.y + 0.1:
				continue
			m._quad(b, q, [normal.call(j, i), normal.call(j, i1), normal.call(j + 1, i1), normal.call(j + 1, i)], [0.2, 0.2, 0.2, 0.2])

## A line of something, and the cords that hold its two ends up to the ceiling at that height.
static func strung(parent: Node3D, id: String, at: Vector3, yaw: float, ceiling: float) -> MeshInstance3D:
	var node := prop(parent, id, at, yaw)
	var box := outline(node.mesh)
	var m := Mold.new()
	for x: float in [box.position.x, box.end.x]:
		var end := node.transform * Vector3(x * 0.995, box.end.y - 0.01, box.get_center().z)
		m.tube("rubber", [end, Vector3(end.x, ceiling + 0.01, end.z)], 0.006, 6)
	m.build(parent, node.name + "Cords")
	return node

static var _outlines := {}  # by path, so that no model is kept in memory for it

## A model's box without the shade round its feet, which is a surface of its own and lies 42 cm further out (world/build/contact.gd).
static func outline(mesh: Mesh) -> AABB:
	var key := mesh.resource_path
	if key == "" or key not in _outlines:
		var box := mesh.get_aabb()
		var made := mesh as ArrayMesh
		if made and made.surface_find_by_name("contact") >= 0:
			var first := true
			for s in made.get_surface_count():
				if made.surface_get_name(s) != "contact":
					for at: Vector3 in made.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						box = AABB(at, Vector3.ZERO) if first else box.expand(at)
						first = false
		_outlines[key] = box
	return _outlines[key]

## Something from the kit, standing on its foot. Here its front looks along +Z at yaw 0, so a thing against the back wall has yaw 0. `solid` gives it a plain box to bump into.
static func prop(parent: Node3D, id: String, at: Vector3, yaw := 0.0, solid := false, scale := 1.0) -> MeshInstance3D:
	var path := "res://world/kit/%s.res" % id
	if not ResourceLoader.exists(path):
		push_warning("no kit piece " + id)
		return null
	var node := MeshInstance3D.new()
	node.name = id.to_pascal_case()
	node.mesh = load(path)
	node.position = at
	node.rotation.y = deg_to_rad(yaw + (0.0 if id == "string_lights" else 180.0))
	node.scale = Vector3.ONE * scale
	parent.add_child(node, true)
	if solid:
		var box := outline(node.mesh)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.set_meta(&"surface", &"metal")
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = box.size
		shape.shape = form
		shape.position = box.get_center()
		body.add_child(shape)
		node.add_child(body)
	return node

## Raised or painted lettering on a sign. Height of a capital letter in metres; faces +Z of `at`.
static func letters(parent: Node3D, text: String, tall: float, at: Variant, color := Color("2a2622"), wide := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Look.font(&"SemiBold", 2)
	l.font_size = 72
	l.pixel_size = tall / 52.0
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if wide:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = wide / l.pixel_size
	l.transform = Mold._xf(at)
	parent.add_child(l)
	return l

## A light that is nothing but light.
static func light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float, shadow := false, kind := "fill") -> LightFixture:
	var f := LightFixture.new()
	f.kind = kind
	f.color = color
	f.energy = energy
	f.reach = reach
	f.shadow = "on" if shadow else "off"
	f.position = at
	parent.add_child(f)
	return f

## A face of bare rock in the XY plane of `face`, looking along +Z; it only ever lies behind that plane.
static func rock_face(m: Mold, material: String, face: Transform3D, wide: Vector2, rough := 0.3, seed_ := 1, detail := 0.16) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.55
	noise.fractal_octaves = 4
	var nx := maxi(int(wide.x / detail), 4)
	var ny := maxi(int(wide.y / detail), 4)
	var point := func(i: int, j: int) -> Vector3:
		var p := Vector3((float(i) / nx - 0.5) * wide.x, (float(j) / ny - 0.5) * wide.y, 0)
		p.z = -rough * clampf(noise.get_noise_2d(p.x, p.y) * 1.1 + 0.5, 0.0, 1.0)
		return p
	var normal := func(i: int, j: int) -> Vector3:
		var du: Vector3 = point.call(i + 1, j) - point.call(i - 1, j)
		var dv: Vector3 = point.call(i, j + 1) - point.call(i, j - 1)
		return du.cross(dv).normalized()
	var b := m._bag(material)
	var was := m.grime
	m.grime = 0.0
	for j in ny:
		for i in nx:
			var p := []
			var nn := []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				p.append(face * (point.call(i + c.x, j + c.y) as Vector3))
				nn.append(face.basis * (normal.call(i + c.x, j + c.y) as Vector3))
			m._quad(b, p, nn, [0.2, 0.2, 0.2, 0.2])
	m.grime = was
	m.solid_box(Vector3(wide.x, wide.y, 0.1), face * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05)), &"stone")
