class_name Post2Puzzle extends QuietPuzzle
# The second listening post: an old gallery, a horn that sounds down one side of it, and a hollow in the far wall that is
# never in line. Three slabs stand in the way, and everyone's first thought is to push them aside. They are not in the way:
# a note turns a corner off each. Dust in the air shows where it goes. Going to the hollow means going away from it first.
# When the note arrives, the hollow answers with a phrase, and wants to hear it back.

const WORD := &"here"
## Cells of a metre: x from the left, y away from the door.
const HORN := Vector2i(0, 0)
const HOLLOW := Vector2i(7, 2)
const PILLARS: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 3), Vector2i(3, 5), Vector2i(1, 1)]
## Slabs: first cell, way they slide, how many places, and which way they lean: 1 is /, -1 is \.
const SLABS := [
	[Vector2i(0, 1), Vector2i(0, 1), 5, 1],
	[Vector2i(4, 3), Vector2i(0, 1), 3, -1],
	[Vector2i(3, 2), Vector2i(1, 0), 4, -1],
]
const RIGHT := [3, 1, 1]
const BEGIN := [0, 0, 3]
const HIGH := 1.25

var arrived := false
var voice: PhraseVoice
var board: EchoBoard
var instrument: VanceInstrument
var _ribbon := MeshInstance3D.new()
var _spark := Node3D.new()
var _made: Array[StringName] = []
var _hollow: StandardMaterial3D
var _glow: LightFixture
var _travel: Tween
var _busy := false

static func cell_at(c: Vector2i) -> Vector3:
	return Vector3(-3.35 + c.x * 0.95, HIGH, -1.55 - c.y * 1.05)

func slab_cell(i: int) -> Vector2i:
	return SLABS[i][0] + SLABS[i][1] * at("Slab_%d" % i)

## The way the note goes: every cell where it turns, and whether it ends in the hollow.
func follow() -> Dictionary:
	var c := HORN
	var d := Vector2i(0, 1)
	var points: Array[Vector3] = [cell_at(c)]
	for step in 40:
		c += d
		if c == HOLLOW:
			points.append(cell_at(c) + Vector3(0.15, 0, 0))
			return {points = points, home = true}
		if c.x < 0 or c.x > 6 or c.y < 0 or c.y > 5 or c in PILLARS:
			points.append(cell_at(c) - Vector3(d.x, 0, -d.y) * 0.45)
			return {points = points, home = false}
		for i in 3:
			if slab_cell(i) == c:
				points.append(cell_at(c))
				# Away from the door is +y here, so / turns away into right and left into back.
				d = Vector2i(d.y, d.x) if SLABS[i][3] == 1 else Vector2i(-d.y, -d.x)
				break
	return {points = points, home = false}

func _is_right() -> bool:
	return false

func next_move() -> Array:
	if _busy or is_solved:
		return []
	if not arrived:
		for i in 3:
			if at("Slab_%d" % i) != RIGHT[i]:
				return [piece("Slab_%d" % i), RIGHT[i]]
		return [piece("Cord"), 0]
	var want := Phrases.notes(WORD)
	if voice.singing or _made.size() >= want.size() or _made != want.slice(0, _made.size()):
		return []
	return [instrument.keys[want[_made.size()]], 0]

func _until_still() -> void:
	while is_inside_tree() and (_busy or voice.singing):
		await get_tree().process_frame

func _free(p: PuzzlePiece, _from: int, to: int) -> bool:
	if _busy:
		return false
	var i := int(String(p.name).trim_prefix("Slab_"))
	var c: Vector2i = SLABS[i][0] + SLABS[i][1] * to
	for k in 3:
		if k != i and piece("Slab_%d" % k) and slab_cell(k) == c:
			return false
	return true

func _refresh(_now: bool) -> void:
	if not voice:
		return
	var path := follow()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = path.points
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var d := (b - a).normalized()
		var side := Vector3(-d.z, 0, d.x)
		# Narrow where it leaves the horn, and gone before it meets the stone.
		var near := 0.45 if i == 0 else 1.0
		for across: Vector3 in [side * 0.26, Vector3.UP * 0.26]:
			for s: float in [-1.0, 1.0]:
				var row := [[a, 0.24], [b, 0.24], [b + across * s, 0.0], [a + across * s * near, 0.0]]
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_color(Color(1.0, 0.82, 0.5, row[k][1]))
					st.set_uv(Vector2(0, 0))
					st.add_vertex(row[k][0])
	_ribbon.mesh = st.commit()

func _hint_branch() -> String:
	return "_b" if arrived else ""

func _more() -> Dictionary:
	return {arrived = arrived}

func _more_back(data: Dictionary) -> void:
	arrived = data.get("arrived", false)
	_busy = false
	_made.clear()
	if arrived and not is_solved:
		board.write(Phrases.notes(WORD))
	_lit(arrived, true)

func _lit(on: bool, now := false) -> void:
	if now:
		_hollow.emission_energy_multiplier = 1.6 if on else 0.0
		_glow.base_energy = 2.2 if on else 0.0
	else:
		create_tween().tween_property(_hollow, "emission_energy_multiplier", 1.6 if on else 0.0, 1.0)
		create_tween().tween_property(_glow, "base_energy", 2.2 if on else 0.0, 1.0)

## Sound the horn: a mote of light goes where the note goes.
func _sound() -> void:
	if _busy:
		return
	_busy = true
	var path := follow()
	var points: Array[Vector3] = path.points
	PuzzleSound.note(&"brass", &"A", to_global(points[0]), 2.0, -12)
	_spark.visible = true
	_spark.position = points[0]
	for i in points.size() - 1:
		var time := points[i].distance_to(points[i + 1]) / 5.0
		var tween := create_tween()
		tween.tween_property(_spark, "position", points[i + 1], time)
		await tween.finished
		if not is_inside_tree():
			return
		if i < points.size() - 2:
			PuzzleSound.note(&"stone", &"A", _spark.global_position, -3.0 - i * 2.0, -12)
	_spark.visible = false
	if path.home and not arrived:
		arrived = true
		_lit(true)
		changed.emit()
		await get_tree().create_timer(0.9, false).timeout
		await voice.play(WORD)
	elif path.home:
		await voice.play(WORD)
	else:
		PuzzleSound.play(&"settle", _spark.global_position, -6.0, 0.7)
		await get_tree().create_timer(0.2, false).timeout
	_busy = false

func _played(note: StringName) -> void:
	var fresh := voice.singing or _made.is_empty()
	voice.hear(note)
	if fresh:
		if not arrived:
			board.wipe()
		# It may carry on what was played a while ago.
		_made = voice.run.slice(0, -1)
	board.mark(note, _made.size() % board.columns, false)
	_made.append(note)

func _heard(_word: StringName) -> void:
	_made.clear()
	if arrived and not is_solved:
		_finish(false)
	elif arrived:
		voice.answer(WORD)

func _lost(run: Array[StringName]) -> void:
	_made.clear()
	if arrived and not is_solved and run.size() > 1:
		# It says it again, patiently.
		board.write(Phrases.notes(WORD))
		await voice.answer(WORD)

func _celebrate(now: bool) -> void:
	arrived = true
	if now:
		Phrases.learn(WORD)
		return
	board.write(Phrases.notes(WORD))
	await voice.answer(WORD)
	if is_inside_tree():
		PhraseStrip.show_learned(self, WORD, true)

# ---- the gallery -------------------------------------------------------

func _build() -> void:
	play_on = true
	var m := Mold.new()
	m.grime = 0.0
	Shell.floor_of(m, size, {floor = "~old_stone"})
	Shell.rock_face(m, "~old_stone", Transform3D(Basis.IDENTITY, Vector3(0, 2.5, -8.0)), Vector2(8.7, 5.7), 0.28, 2)
	for s: float in [-1.0, 1.0]:
		Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * 4.0, 2.5, -4.0)), Vector2(8.7, 5.7), 0.28, 5 + int(s))
		Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.UP, PI), Vector3(s * 2.675, 2.5, 0.0)), Vector2(3.35, 5.7), 0.28, 9 + int(s))
	Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 3.98, 0.0)), Vector2(2.2, 2.76), 0.24, 12)
	Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 5.0, -4.0)), Vector2(8.7, 8.7), 0.3, 14)
	Shell.door_frame(m, "wood_dark")
	# Pillars, cut from what was here.
	for c in PILLARS:
		var p := cell_at(c)
		m.lathe("~old_stone", [Vector2(0.36, 0), Vector2(0.33, 0.12), Vector2(0.25, 0.3), Vector2(0.22, 2.4), Vector2(0.27, 4.2), Vector2(0.42, 5.0)], Vector3(p.x, 0, p.z), 9, 20.0)
		m.solid_drum(0.3, 5.0, Vector3(p.x, 0, p.z), &"stone")
	# Grooves the slabs run in, with a worn round hollow for every place.
	for row: Array in SLABS:
		var a := cell_at(row[0])
		var b := cell_at(row[0] + row[1] * (row[2] - 1))
		var long := a.distance_to(b) + 0.5
		var turn := 0.0 if row[1].x else 90.0
		for s: float in [-1.0, 1.0]:
			m.block("brass", Vector3(long, 0.012, 0.022), Mold.turned(Vector3((a.x + b.x) * 0.5, 0.004, (a.z + b.z) * 0.5), turn) * Transform3D(Basis.IDENTITY, Vector3(0, 0, s * 0.11)), 0.003)
		for i: int in row[2]:
			var p := cell_at(row[0] + row[1] * i)
			m.hoop("brass", 0.15, 0.006, Vector3(p.x, 0.004, p.z), 20, 6)
	m.build(self, "Gallery")
	_slabs()
	_horn()
	_far_wall()
	_ribbon.name = "Dust"
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.vertex_color_use_as_albedo = true
	_ribbon.material_override = glow
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon)
	_spark.visible = false
	add_child(_spark)
	var star := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	ball.material = PuzzleLook.glow(Color("ffd890"), 6.0)
	star.mesh = ball
	_spark.add_child(star)
	Shell.light(_spark, Vector3.ZERO, Color("ffd890"), 2.0, 3.0)
	_furnish()

func _slabs() -> void:
	for i in 3:
		var row: Array = SLABS[i]
		var p := SlidePiece.new()
		p.verb = "Push the slab"
		p.count = row[2]
		p.tick_sound = &"stone_slide"
		p.rest_sound = &""
		p.pitch = 1.0 - 0.05 * i
		p.extra_reach = 0.6
		p.travel = Vector3(row[1].x * 0.95, 0, -row[1].y * 1.05) * (row[2] - 1)
		p.allowed = _free
		var a := cell_at(row[0])
		add_piece(p, "Slab_%d" % i, Vector3(a.x, 0, a.z))
		p.box_follows(AABB(Vector3(-0.36, 0.1, -0.36), Vector3(0.72, 2.0, 0.72)))
		start_at(p, BEGIN[i])
		var m := Mold.new()
		var turn: Variant = 45.0 * row[3]
		m.grime = 0.0
		m.block("~old_stone", Vector3(1.06, 2.1, 0.16), Mold.turned(Vector3(0, 1.1, 0), turn), 0.035)
		m.block("~old_stone", Vector3(0.7, 0.12, 0.34), Mold.turned(Vector3(0, 0.08, 0), turn), 0.02)
		# Polished by hands on both faces, at the height of the note.
		for s: float in [-1.0, 1.0]:
			m.plate("brass", Mold.disc(0.2, 26), 0.012, Mold.turned(Vector3(0, HIGH, 0), turn) * Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(0, 0, s * 0.078)), 0.003)
		var body := m.build(p.body, "Slab")
		var solid := AnimatableBody3D.new()
		solid.sync_to_physics = false
		solid.collision_layer = Layers.WORLD
		solid.collision_mask = 0
		solid.add_to_group(&"nav_ignore")
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = Vector3(1.0, 2.1, 0.2)
		shape.shape = form
		shape.transform = Mold.turned(Vector3(0, 1.05, 0), turn)
		solid.add_child(shape)
		body.add_child(solid)

func _horn() -> void:
	var c := cell_at(HORN)
	var m := Mold.new()
	m.grime = 0.05
	var bell := []
	for i in 13:
		var t := i / 12.0
		bell.append(Vector2(0.025 + 0.2 * pow(t, 3.0), t * 0.7))
	for i in range(12, -1, -1):
		var t := i / 12.0
		bell.append(Vector2(0.02 + 0.196 * pow(t, 3.0), t * 0.7))
	m.lathe("brass", bell, Mold.along(c + Vector3(0, 0, 0.62), Vector3.FORWARD), 30, 60.0)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		m.tube("wood", [c + Vector3(0, -0.05, 0.4), Vector3(c.x + cos(a) * 0.32, 0, c.z + 0.4 + sin(a) * 0.32)], [0.02, 0.014], 8)
	m.tube("brass", [c + Vector3(0, 0, 0.6), c + Vector3(0.05, 0.02, 0.78), c + Vector3(0.18, 0.06, 0.8)], 0.02, 10, true, 5)
	m.solid_drum(0.25, 1.4, Vector3(c.x, 0, c.z + 0.4))
	m.build(self, "Horn")
	var cord := KeyPiece.new()
	cord.verb = "Pull the cord"
	cord.give = Vector3(0, -0.09, 0)
	cord.box = AABB(Vector3(-0.1, -0.3, -0.1), Vector3(0.2, 0.45, 0.2))
	add_piece(cord, "Cord", c + Vector3(0.3, 0.06, 0.62))
	var k := Mold.new()
	k.tube("rope", [Vector3(0, 0.3, 0), Vector3(0, -0.1, 0)], 0.005, 6)
	k.lathe("wood", [Vector2(0, -0.2), Vector2(0.022, -0.19), Vector2(0.026, -0.14), Vector2(0.012, -0.1), Vector2(0, -0.09)], Vector3.ZERO, 14)
	k.build(cord.body, "Cord")
	var arm := Mold.new()
	arm.tube("brass", [c + Vector3(0.18, 0.06, 0.8), c + Vector3(0.3, 0.4, 0.62)], 0.009, 8)
	arm.build(self, "Arm")
	cord.pressed.connect(func(_p: KeyPiece) -> void: _sound())

func _far_wall() -> void:
	var c := cell_at(HOLLOW)
	var at_ := Vector3(3.93, c.y, c.z)
	_hollow = PuzzleLook.glow(Color("ffb45e"), 0.0, true)
	_hollow.albedo_color = Color("171310")
	var m := Mold.new()
	m.lathe("~old_stone", [Vector2(0.62, -0.6), Vector2(0.62, 0.0), Vector2(0.6, 0.07), Vector2(0.52, 0.1), Vector2(0.42, 0.06)], Mold.along(at_ + Vector3(0.04, 0, 0), Vector3.LEFT), 30)
	m.lathe("deep", [Vector2(0.44, 0.05), Vector2(0.36, 0.0), Vector2(0.0, -0.02)], Mold.along(at_ + Vector3(0.05, 0, 0), Vector3.LEFT), 30)
	m.build(self, "Hollow", {"deep": _hollow})
	_glow = Shell.light(self, at_ + Vector3(-0.7, 0, 0), Color("ffb45e"), 0.01, 5.0)
	_glow.base_energy = 0.0
	voice = PhraseVoice.new()
	voice.voice = &"wall"
	voice.volume_db = 3.0
	voice.position = at_
	add_child(voice)
	voice.listen([WORD] as Array[StringName])
	voice.heard.connect(_heard)
	voice.lost_thread.connect(_lost)
	voice.note_sung.connect(func(note: StringName, i: int) -> void:
		if i == 0:
			board.wipe()
		board.mark(note, i % board.columns, true, true))

func _furnish() -> void:
	# Right of the door: her instrument, with a slate over it, facing the way in.
	instrument = VanceInstrument.new()
	instrument.name = "Instrument"
	instrument.position = Vector3(2.55, 0, -0.85)
	instrument.rotation_degrees.y = 180
	add_child(instrument)
	instrument.setup(self)
	instrument.played.connect(_played)
	board = EchoBoard.new()
	board.width = 1.3
	board.height = 0.85
	board.columns = 4
	board.transform = Mold.turned(Vector3(2.55, 2.35, -0.16), 180, 6)
	add_child(board)
	var seat := Shell.prop(self, "stool" if ResourceLoader.exists("res://world/kit/stool.res") else "crate_wood_small", Vector3(1.55, 0, -0.65), 20.0, true)
	Shell.prop(self, "sketchbook", Vector3(1.55, seat.mesh.get_aabb().end.y + 0.004, -0.65), 40.0)
	Shell.prop(self, "vance_rug", Vector3(2.55, 0.0, -1.9), 0.0)
	Shell.prop(self, "shell_cluster", Vector3(-3.6, 0, -7.4), 40.0)
	Shell.prop(self, "pebbles", Vector3(3.1, 0, -7.0), 10.0)
	var m := Mold.new()
	m.card("@post_2_note", Vector2(0.62, 0.8), Mold.turned(Vector3(1.32, 1.85, -0.04), 180, 0, 2))
	m.block("wood_dark", Vector3(0.68, 0.86, 0.02), Mold.turned(Vector3(1.32, 1.85, -0.02), 180, 0, 2), 0.004)
	for x: float in [2.05, 3.05]:                  # the slate's two brackets, back into the rock
		m.block("wood_dark", Vector3(0.06, 0.06, 0.7), Vector3(x, 2.62, 0.17), 0.008)
	m.build(self, "Note")
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(3.55, 0.0, -0.9)
	add_child(lamp)
	var hang := PuzzleLamp.new()
	hang.name = "HangingLamp"
	hang.hangs = true
	hang.position = Vector3(-1.2, 3.6, -3.2)
	hang.energy = 3.4
	add_child(hang)
	var c := Mold.new()
	c.tube("rope", [Vector3(-1.2, 3.6, -3.2), Vector3(-1.2, 5.9, -3.2)], 0.007, 6, false)
	c.build(self, "Rope")
	Shell.light(self, Vector3(2.4, 3.9, -6.6), Color("c8d0b8"), 5.0, 9.0)
	Shell.light(self, Vector3(-2.6, 3.4, -6.4), Color("ffcf95"), 4.4, 8.5)

func views() -> Array:
	return [
		["gallery", Vector3(-0.6, 0, -0.7), -8.0, -9.0, ""],
		["horn", Vector3(-2.2, 0, -0.8), 38.0, -16.0, ""],
		["slab", Vector3(-1.4, 0, -3.8), -70.0, -10.0, ""],
		["post", Vector3(2.3, 0, -2.9), 180.0, 4.0, ""],
		["lined", Vector3(0.9, 0, -2.4), -28.0, -10.0, "line_up", 2.0],
		["done", Vector3(2.0, 0, -2.6), 176.0, 6.0, "solve", 4.0],
	]

func line_up() -> void:
	for i in 3:
		piece("Slab_%d" % i).place(RIGHT[i], true)
	_refresh(true)
	_sound()

## The note must find the hollow in exactly one arrangement, and every arrangement must be able to reach it.
func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	var bad: Array[String] = []
	var ways := 0
	var all := 0
	for a: int in SLABS[0][2]:
		for b: int in SLABS[1][2]:
			for c: int in SLABS[2][2]:
				piece("Slab_0").place(a)
				piece("Slab_1").place(b)
				piece("Slab_2").place(c)
				all += 1
				ways += int(follow().home)
	print("     post_2: %d of %d arrangements reach the hollow" % [ways, all])
	if ways != 1:
		bad.append("%d arrangements reach the hollow" % ways)
	for i in mini(moves, 220):
		var p: PuzzlePiece = pieces[rng.randi() % pieces.size()]
		if p is KeyPiece:
			(p as KeyPiece).press()
			if rng.randf() < 0.4:
				await get_tree().create_timer(rng.randf_range(0.1, 1.6)).timeout
		else:
			walk_to(p, rng.randi() % p.count)
		if is_solved:
			break
	for i in 60:
		await _until_still()
		if is_solved:
			break
		var move := next_move()
		if move:
			await make_move(move)
		else:
			await get_tree().create_timer(0.3).timeout
	if not is_solved:
		bad.append("lost after random moves: %s" % [save_state()])
	return bad
