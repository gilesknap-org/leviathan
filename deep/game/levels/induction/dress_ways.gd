extends RefCounted
# What stands and hangs in the passages and the two halls of the induction: Happy Haldie, the company's posters, painted
# footprints that have had a hard life, and more damp the further in one gets.

const Haldie := preload("res://levels/induction/haldie.gd")
const Feet := preload("res://levels/induction/feet.gd")
const Dress := InductionDress
const HALF := InductionWay.HALF
## Our own posters, by their place in signs.webp.
const SIGNS := ["two", "accident", "damp", "cost", "partner"]

## For each way: how Haldie stands, what hangs beside him, how the footprints go, how much damp there is.
const WAYS := [
	{},
	{sign = "poster_tidy_shaft", feet = "abreast"},
	{haldie = &"wave", sign = "two", feet = "stops"},
	{haldie = &"here", sign = "poster_report", feet = "abreast"},
	{haldie = &"shrug", sign = "accident", feet = "back"},
	{haldie = &"cheer", sign = "poster_family", feet = "circle"},
	{haldie = &"point", sign = "cost", feet = "cross"},
	{sign = "poster_deeper_together", feet = "abreast"},
	{haldie = &"here", sign = "partner", feet = "after_you", damp = 1},
	{haldie = &"shrug", sign = "damp", feet = "abreast", damp = 2},
	{sign = "sign_wet_floor", feet = "one", damp = 3},
	{haldie = &"cheer", sign = "poster_red_amber", feet = "stops", damp = 4},
	{haldie = &"wave", feet = "cross", damp = 5},
	{feet = "abreast"},
]

static func dress(course: Induction) -> void:
	var number := 0
	for i in course.stretches.size():
		var way := course.get_node_or_null("Way%d" % i) as InductionWay
		if way:
			var numbered: bool = course.stretches[i].id.is_valid_int()
			number += int(numbered)
			_way(way, WAYS[i], number if numbered else 0)
	_arrivals(course.stretch("arrivals"))
	_hall(course.stretch("end"))

# ---- passages ----------------------------------------------------------

static func _way(way: InductionWay, plan: Dictionary, number: int) -> void:
	var side := signf(way.aside)
	var damp: int = plan.get("damp", 0)
	# The wall one walks towards, or in a straight way the left-hand one.
	var back := -(way.length - HALF * 2.0) * 0.5 - HALF * 2.0
	if plan.has("haldie"):
		haldie(way, plan.haldie, Vector3(-side * 1.35, 0, back + 0.62), 180.0 + side * 12.0, damp)
	if plan.has("sign"):
		if side:
			hang(way, plan.sign, Vector3(side * 0.35, 1.62, back + 0.01), 180.0)
		else:
			hang(way, plan.sign, Vector3(-HALF + 0.01, 1.62, -way.length * 0.55), -90.0)
	Dress.piece(way, "speaker", Vector3(way.aside + HALF - 0.01, 2.55, -way.length + 2.0), 90.0)
	if number:
		_number(way, number, Vector3(way.aside, 0.009, -way.length + 1.5))
	_feet(way, plan.get("feet", ""))
	for k in damp:
		# Along the foot of one wall and then the other, in the last leg.
		var x := way.aside + (HALF - 0.12) * (1.0 if k % 2 else -1.0)
		Dress.piece(way, "growth_small", Vector3(x, 0.01, -way.length + 0.9 + k * 0.45), k * 77.0, 0.8 + 0.12 * k)
		if k > 1:
			Dress.piece(way, "fungus_shelf", Vector3(x, 0.5 + 0.3 * k, -way.length + 1.1 + k * 0.4), 90.0 if k % 2 else -90.0)

static func _number(way: Node3D, number: int, at: Vector3) -> void:
	var l := CoopKit.words(way, str(number), at, 0.0, 1.3)
	l.rotation_degrees.x = -90.0
	l.modulate = Color("e0a92e")
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 40.0

## Where a walk `off` to one side of the middle goes.
static func _lane(way: InductionWay, off: float) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(off, 0, -0.5)]
	if way.aside:
		var turn := off * signf(way.aside)
		out.append(Vector3(off, 0, -way.length * 0.5 + turn))
		out.append(Vector3(way.aside + off, 0, -way.length * 0.5 + turn))
	out.append(Vector3(way.aside + off, 0, -way.length + 2.4))
	return out

static func _feet(way: InductionWay, how: String) -> void:
	var a := _lane(way, -0.5)
	var b := _lane(way, 0.5)
	var end := a.size() - 1
	match how:
		"abreast":
			_walk(way, a)
			_walk(way, b)
		"stops":
			_walk(way, a)
			_walk(way, [b[0], b[1].lerp(b[2 if end > 1 else 1], 0.45)] as Array[Vector3] if end < 2 else [b[0], b[1], b[1].lerp(b[2], 0.45)] as Array[Vector3], true)
		"back":
			# Both got as far as the corner, and thought again.
			_walk(way, a)
			_walk(way, [b[0], b[1], b[1].lerp(b[2], 0.6)] as Array[Vector3])
			_walk(way, [b[1].lerp(b[2], 0.6) + Vector3(0, 0, 0.5), b[1] + Vector3(0.45, 0, 0.5), b[0] + Vector3(0.45, 0, 0)] as Array[Vector3])
		"circle":
			_walk(way, a)
			_walk(way, [b[0], b[1]] as Array[Vector3])
			var middle := Vector3(way.aside * 0.5, 0, -way.length * 0.5)
			var ring: Array[Vector3] = []
			for i in 15:
				ring.append(middle + Vector3(cos(TAU * i / 12.0) * 1.1, 0, sin(TAU * i / 12.0) * 1.1))
			_walk(way, ring)
		"cross":
			_walk(way, [a[0], a[1], b[2], b[3]] as Array[Vector3] if end > 2 else a)
			_walk(way, [b[0], b[1], a[2], a[3]] as Array[Vector3] if end > 2 else b)
		"after_you":
			# They stop at the end and stand face to face.
			_walk(way, a)
			_walk(way, b)
			var at := a[end] + Vector3(-0.5, 0, -0.75)
			_walk(way, [at, at + Vector3(0.45, 0, 0)] as Array[Vector3], true)
			at = b[end] + Vector3(0.5, 0, -0.75)
			_walk(way, [at, at - Vector3(0.45, 0, 0)] as Array[Vector3], true)
		"one":
			_walk(way, _lane(way, 0.0))

static func _walk(way: Node3D, points: Array[Vector3], last := false) -> void:
	var f := Feet.new()
	way.add_child(f)
	f.walk(points, last)

# ---- the two ends ------------------------------------------------------

static func _arrivals(room: Node3D) -> void:
	haldie(room, &"here", Vector3(3.0, 0, -8.9), 160.0, 0)
	hang(room, "noticeboard", Vector3(-3.99, 1.7, -3.2), -90.0)
	hang(room, "clock", Vector3(-3.1, 2.9, -9.99), 180.0)
	Dress.solid(room, "bench", Vector3(-3.7, 0, -3.2), 90.0)
	Dress.solid(room, "bench", Vector3(-3.7, 0, -6.4), 90.0)
	Dress.solid(room, "locker", Vector3(3.72, 0, -1.4), 90.0)
	Dress.solid(room, "locker", Vector3(3.72, 0, -2.65), 90.0)
	Dress.solid(room, "locker_open", Vector3(3.72, 0, -3.9), 90.0)
	Dress.piece(room, "helmet", Vector3(-3.7, 0.47, -5.8), 30.0)
	Dress.piece(room, "boots", Vector3(-3.55, 0, -7.7), 70.0)
	Dress.solid(room, "plant_pots", Vector3(-3.2, 0, -9.6), 180.0)
	Dress.piece(room, "speaker", Vector3(3.99, 3.2, -7.4), 90.0)
	hang(room, "poster_tidy_shaft", Vector3(3.99, 1.7, -5.9), 90.0)
	var f := Feet.new()
	room.add_child(f)
	f.walk([Vector3(-0.8, 0, -3.0), Vector3(-0.8, 0, -8.9)] as Array[Vector3], true)
	f = Feet.new()
	room.add_child(f)
	f.walk([Vector3(0.8, 0, -3.0), Vector3(0.8, 0, -8.9)] as Array[Vector3], true)

static func _hall(room: Node3D) -> void:
	var photo: InductionPhoto = room.photo
	var guide := haldie(room, &"wave", Vector3(1.9, 0, -16.4), 196.0, 0, true)
	photo.flashed.connect(guide.cheer)
	haldie(room, &"cheer", Vector3(3.3, 0, -10.6), -14.0, 0)
	# The camera on its legs.
	var stand := Build.joint(room, "Camera", Vector3(0, 0, -16.4))
	var steel := Build.paint("2a2a2c", 0.5, 0.5)
	for i in 3:
		Build.part(stand, Build.tube(0.018, 0.022, 1.5), steel, Vector3(sin(TAU * i / 3.0) * 0.26, 0.7, cos(TAU * i / 3.0) * 0.26), Vector3(-20.0 * cos(TAU * i / 3.0), 0, 20.0 * sin(TAU * i / 3.0)))
	Build.part(stand, Build.block(Vector3(0.34, 0.26, 0.24), 0.02), Build.paint("4a2f20", 0.0, 0.7), Vector3(0, 1.52, 0))
	Build.part(stand, Build.tube(0.075, 0.085, 0.16, 20), Build.paint("b0803c", 0.85, 0.35), Vector3(0, 1.52, 0.18), Vector3(90, 0, 0))
	Build.part(stand, Build.ball(Vector3(0.12, 0.12, 0.03)), Build.paint("0c1418", 0.2, 0.08), Vector3(0, 1.52, 0.26))
	Build.part(stand, Build.tube(0.13, 0.05, 0.08, 20), Build.paint("c9ccd0", 0.9, 0.2), Vector3(0.3, 1.68, 0.04), Vector3(90, 0, 0))
	var body := HeightsParts.body(&"wood")
	stand.add_child(body)
	HeightsParts.block(body, Vector3(0.6, 1.8, 0.6), Vector3(0, 0.9, 0))
	for at: Vector3 in room.MARKS:
		var f := Feet.new()
		room.add_child(f)
		f.walk([at + Vector3(0, 0, 0.01), at] as Array[Vector3], true)
	for side: float in [-1.0, 1.0]:
		var f := Feet.new()
		room.add_child(f)
		f.walk([Vector3(side * 0.5, 0, -0.6), Vector3(side * 0.8, 0, -4.0), Vector3(side * 0.8, 0, -12.2)] as Array[Vector3])
		for row in 3:
			for n in 3:
				Dress.solid(room, "chair", Vector3(side * (2.9 + n * 0.75), 0, -4.4 - row * 1.2), fmod(row * 7.0 + n * 11.0, 9.0) - 4.0)
		for n in 4:
			Dress.piece(room, "string_lights", Vector3(side * 4.4, 4.7, -0.6 - n * 4.0), 90.0)
	Dress.solid(room, "table_long", Vector3(-5.6, 0, -11.6), 90.0)
	Dress.solid(room, "set_tea_a", Vector3(-5.6, 0, -14.6), 90.0)
	for n in 6:
		Dress.piece(room, "mug", Vector3(-5.75 + (n % 2) * 0.32, 0.77, -10.7 - n * 0.34), n * 61.0)
	var board := Build.joint(room, "Banner", Vector3(0, 3.7, -17.95))
	Build.part(board, Build.block(Vector3(6.4, 1.05, 0.04), 0.01), Build.paint("b23420", 0.0, 0.85), Vector3.ZERO)
	var words := CoopKit.words(board, InductionWords.BANNER, Vector3(0, 0, 0.03), 0.0, 0.62)
	words.modulate = Color("f6ead0")
	words.shaded = true
	for n in SIGNS.size():
		hang(room, SIGNS[n], Vector3(6.99, 1.7, -3.0 - n * 2.6), 90.0)

# ---- things ------------------------------------------------------------

static func haldie(to: Node3D, pose: StringName, at: Vector3, turn: float, damp: int, runs := false) -> Haldie:
	var h := Haldie.new()
	h.pose = pose
	h.runs = runs
	h.position = at
	h.rotation_degrees = Vector3(0, turn, damp * 1.6)
	h.scale = Vector3.ONE * 0.44
	to.add_child(h)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 0.42
	tube.height = 1.8
	shape.shape = tube
	shape.position = Vector3(0, 0.9, 0)
	body.position = at
	body.add_child(shape)
	to.add_child(body)
	for k in damp:
		# It starts at the boots.
		var a := k * 2.1
		Dress.piece(h, "growth_small", Vector3(sin(a) * 0.55, 0.12 + 0.42 * k, cos(a) * 0.5 - 0.1), k * 95.0, 1.5)
	return h

## One of ours from the sheet, or a piece of the kit.
static func hang(to: Node3D, id: String, at: Vector3, turn: float) -> void:
	var n := SIGNS.find(id)
	if n < 0:
		Dress.piece(to, id, at, turn, 1.35 if id.begins_with("poster") or id.begins_with("sign") else 1.0)
		return
	var card := Build.joint(to, "Poster", at, Vector3(0, turn, 0))
	Build.part(card, Build.block(Vector3(0.88, 1.21, 0.025), 0.004), Build.paint("3a2f26", 0.0, 0.8), Vector3(0, 0, -0.013))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.84, 1.17)
	var face := Build.part(card, sheet, _paper(n), Vector3(0, 0, -0.028), Vector3(0, 180, 0))
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _paper(n: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://levels/induction/signs.webp")
	m.uv1_scale = Vector3(1.0 / SIGNS.size(), 1, 1)
	m.uv1_offset = Vector3(float(n) / SIGNS.size(), 0, 0)
	m.roughness = 0.6
	return m
