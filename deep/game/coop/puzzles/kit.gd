class_name CoopKit
# Shorthand for building greybox out of code.

static func slab(parent: Node3D, from: Vector3, to: Vector3, colour := "565c60", solid := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var size := (to - from).abs()
	body.position = (from + to) * 0.5
	if solid:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
	var mesh := MeshInstance3D.new()
	if solid:
		mesh.name = "KitSlab"
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = Build.paint(colour, 0.1, 0.85)
	body.add_child(mesh)
	parent.add_child(body)
	return body

## Bars stop bodies; sight, bolts and the Line go between them. So do hands: a mantle passes, so none in front of a ledge.
static func bar(parent: Node3D, from: Vector3, to: Vector3) -> void:
	slab(parent, from, to, "8f9599").collision_layer = Layers.ENEMY

static func ring(parent: Node3D, id: String, kind: String, at: Vector3, turn := 0.0) -> LineRing:
	var r := LineRing.new()
	r.name = id
	r.kind = kind
	r.position = at
	r.rotation_degrees.y = turn
	parent.add_child(r)
	return r

static func lamp(parent: Node3D, at: Vector3, colour := "cfe0e6", reach := 12.0, energy := 2.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(colour)
	l.omni_range = reach
	l.light_energy = energy
	parent.add_child(l)
	return l

static func words(parent: Node3D, text: String, at: Vector3, turn := 0.0, size := 0.25) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.rotation_degrees.y = turn
	l.pixel_size = size / 64.0
	l.font_size = 64
	l.font = Look.font(&"Heavy")
	l.modulate = Color("d9d3c2")
	l.outline_size = 0
	parent.add_child(l)
	return l

## A hand wheel told from the next by its spokes. Returns the part that turns.
static func wheel(parent: Node3D, at: Vector3, radius: float, spokes: int, colour := "a03224") -> Node3D:
	var hub := Build.joint(parent, "Wheel", at)
	wheel_into(hub, radius, spokes, colour)
	return hub

static func wheel_into(hub: Node3D, radius: float, spokes: int, colour: String) -> void:
	var rim := TorusMesh.new()
	rim.inner_radius = radius * 0.84
	rim.outer_radius = radius
	rim.rings = 24
	rim.ring_segments = 6
	Build.part(hub, rim, Build.paint(colour, 0.3, 0.6), Vector3.ZERO, Vector3(90, 0, 0))
	for k in spokes:
		var arm := Build.joint(hub, "Arm%d" % k, Vector3.ZERO, Vector3(0, 0, 360.0 * k / spokes))
		Build.part(arm, Build.block(Vector3(radius * 0.13, radius * 0.88, radius * 0.1), 0.002), Build.paint(colour, 0.3, 0.6), Vector3(0, radius * 0.44, 0))

## A dial: a pale face in a dark case, and a needle on a boss. Returns the needle, which points straight up at 0.
static func dial(parent: Node3D, at: Vector3, turn: float, radius: float) -> Node3D:
	var face := Build.joint(parent, "Dial", at, Vector3(0, turn, 0))
	Build.part(face, Build.tube(radius, radius, 0.05, 24), Build.paint("d9d3c2", 0.0, 0.8), Vector3.ZERO, Vector3(90, 0, 0))
	Build.part(face, Build.tube(radius * 1.12, radius * 1.12, 0.04, 24), Build.paint("2c3237", 0.7, 0.45), Vector3(0, 0, -0.008), Vector3(90, 0, 0))
	var needle := Build.joint(face, "Needle", Vector3(0, 0, 0.05))
	Build.part(needle, Build.tube(radius * 0.11, radius * 0.11, 0.03, 16), Build.paint("2c3237", 0.7, 0.45), Vector3(0, 0, -0.004), Vector3(90, 0, 0))
	Build.part(needle, Build.block(Vector3(radius * 0.07, radius * 0.8, 0.012), 0.002), Build.paint("a03224"), Vector3(0, radius * 0.38, 0))
	return needle

## Shapes anyone can name aloud: "fish", "key" or "bell".
static func crest(parent: Node3D, what: String, at: Vector3, size: float) -> void:
	var c := Build.joint(parent, "Crest_" + what, at)
	var ink := Build.paint("22333a", 0.2, 0.7)
	match what:
		"fish":
			Build.part(c, Build.ball(Vector3(size * 0.75, size * 0.36, 0.02)), ink, Vector3(-size * 0.1, 0, 0))
			for s: float in [-1.0, 1.0]:
				Build.part(c, Build.block(Vector3(size * 0.34, size * 0.1, 0.02), 0.002), ink, Vector3(size * 0.36, s * size * 0.1, 0), Vector3(0, 0, s * 40))
		"key":
			var bow := TorusMesh.new()
			bow.inner_radius = size * 0.1
			bow.outer_radius = size * 0.2
			Build.part(c, bow, ink, Vector3(0, size * 0.3, 0), Vector3(90, 0, 0))
			Build.part(c, Build.block(Vector3(size * 0.09, size * 0.62, 0.02), 0.002), ink, Vector3(0, -size * 0.2, 0))
			for y: float in [-0.46, -0.28]:
				Build.part(c, Build.block(Vector3(size * 0.2, size * 0.08, 0.02), 0.002), ink, Vector3(size * 0.12, size * y, 0))
		"bell":
			Build.part(c, Build.tube(size * 0.1, size * 0.3, size * 0.5), ink, Vector3.ZERO).scale.z = 0.05
			Build.part(c, Build.block(Vector3(size * 0.74, size * 0.09, 0.02), 0.002), ink, Vector3(0, -size * 0.27, 0))
			Build.part(c, Build.ball(Vector3(size * 0.16, size * 0.16, 0.02)), ink, Vector3(0, -size * 0.38, 0))

## An open ring for open; a ring with a bar through it for shut.
static func open_or_shut(parent: Node3D, is_open: bool, size: float) -> void:
	var ring_ := TorusMesh.new()
	ring_.inner_radius = size * 0.8
	ring_.outer_radius = size
	Build.part(parent, ring_, Build.paint("2a2a2a"), Vector3.ZERO, Vector3(90, 0, 0))
	if not is_open:
		Build.part(parent, Build.block(Vector3(size * 2.6, size * 0.35, 0.012), 0.002), Build.paint("2a2a2a"))

## A closed hall from one corner to the other: floor, roof and sides. The ends are left to the room.
static func hall(parent: Node3D, from: Vector3, to: Vector3, colour := "565c60", roof := true) -> void:
	var a := from.min(to)
	var b := from.max(to)
	slab(parent, Vector3(a.x - 0.4, a.y - 0.4, a.z), Vector3(b.x + 0.4, a.y, b.z), "474c50")
	slab(parent, Vector3(a.x - 0.4, a.y, a.z), Vector3(a.x, b.y, b.z), colour)
	slab(parent, Vector3(b.x, a.y, a.z), Vector3(b.x + 0.4, b.y, b.z), colour)
	if roof:
		slab(parent, Vector3(a.x - 0.4, b.y, a.z), Vector3(b.x + 0.4, b.y + 0.4, b.z), "3b4044")

## A wall across at z with a doorway in it: from x0 to x1, foot at y, `high` tall.
static func end_wall(parent: Node3D, a: Vector3, b: Vector3, z: float, x0: float, x1: float, y: float, high: float, colour := "565c60") -> void:
	var lo := a.min(b)
	var hi := a.max(b)
	var d := 0.4
	if x0 > lo.x:
		slab(parent, Vector3(lo.x, lo.y, z - d), Vector3(x0, hi.y, z), colour)
	if x1 < hi.x:
		slab(parent, Vector3(x1, lo.y, z - d), Vector3(hi.x, hi.y, z), colour)
	if y > lo.y:
		slab(parent, Vector3(x0, lo.y, z - d), Vector3(x1, y, z), colour)
	if y + high < hi.y:
		slab(parent, Vector3(x0, y + high, z - d), Vector3(x1, hi.y, z), colour)
