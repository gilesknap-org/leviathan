class_name RingPuzzle extends QuietPuzzle
# The settlers' stones, much older than anyone's instrument. Six stand in a ring, each as tall as the note it hums; one has
# fallen. In the middle is the tallest, pierced with holes, on a socket worn smooth: it was made to turn. Its shadow lies on a
# long flat stone. Only when the holes face the sun does light come through them, and then the shadow is a tune: three shapes,
# each lower than the last, with one, two and three points of light beneath them. Hum the stones in that order.
# For the builder: turn the ring so that the morning sun stands behind whoever comes in, about 40 degrees up; the shadow
# falls away from the door. It is drawn, not cast, so it is there whatever the sun does.

const WORD := &"go"
## Round the ring: note and angle in degrees, 0 to the right, 90 at the far side.
const STONES := [[&"A", 200.0], [&"D2", 158.0], [&"D", 118.0], [&"C", 62.0], [&"G", 22.0], [&"Bb", -20.0]]
const FALLEN := 90.0
const CENTRE := Vector3(0, 0, -8.0)
const REACH := 5.7
const FACES := 8
const TRUE_FACE := 5
const BEGIN := 2

var voice: PhraseVoice
var _made: Array[StringName] = []
var _shade := Node3D.new()
var _dark: StandardMaterial3D
var _light: StandardMaterial3D
var _runes := {}
var _said := false

static func tall(note: StringName) -> float:
	return 1.15 + Phrases.height(note) * 1.45

func aligned() -> bool:
	return at("Gnomon") == TRUE_FACE

func _is_right() -> bool:
	return false

func next_move() -> Array:
	if is_solved or voice.singing:
		return []
	if not aligned():
		return [piece("Gnomon"), TRUE_FACE]
	var want := Phrases.notes(WORD)
	var have := Phrases.progress(_made, WORD)
	return [piece("Stone_" + want[have]), 0] if have < want.size() else []

func _until_still() -> void:
	while is_inside_tree() and voice.singing:
		await get_tree().process_frame

func _hint_branch() -> String:
	return "_b" if aligned() else ""

func _more_back(_data: Dictionary) -> void:
	_made.clear()

# ---- the shadow --------------------------------------------------------

func _process(_delta: float) -> void:
	var p := piece("Gnomon") as TurnPiece
	if not p:
		return
	# How square the pierced face is to the sun: the shadow narrows as the stone turns edge on, and the holes close.
	var a := deg_to_rad((p.shown - TRUE_FACE) * 360.0 / FACES)
	var square := absf(cos(a))
	_shade.scale.x = lerpf(0.42, 1.0, square)
	var open := smoothstep(0.93, 0.995, cos(a))
	_light.albedo_color.a = open * 0.85
	if open > 0.9 and not _said:
		_said = true
		if _age > 1.0:
			PuzzleSound.note(&"stone", &"D", to_global(CENTRE), 0.0, -12)
	elif open < 0.2:
		_said = false

func _hum(note: StringName) -> void:
	if voice.singing or _made.is_empty():
		_made.clear()
	PuzzleSound.note(&"stone", note, piece("Stone_" + note).global_position + Vector3.UP * tall(note), 3.0)
	_shine(note)
	_made.append(note)
	voice.hear(note)
	# The stones stand far apart, so they are in no hurry: it is always the last three that count.
	if Phrases.recognise(_made, [WORD] as Array[StringName]):
		await get_tree().create_timer(0.9, false).timeout
		if is_inside_tree() and Phrases.recognise(voice.run, [WORD] as Array[StringName]):
			voice.judge()

func _shine(note: StringName) -> void:
	var g: StandardMaterial3D = _runes[note]
	var tween := create_tween()
	tween.tween_property(g, "emission_energy_multiplier", 3.0, 0.08)
	tween.tween_property(g, "emission_energy_multiplier", 0.9 if is_solved else 0.0, 1.8)

func _heard(_word: StringName) -> void:
	_made.clear()
	if is_solved:
		_answer()
	else:
		_finish(false)

func _answer() -> void:
	await get_tree().create_timer(0.5, false).timeout
	await voice.play(WORD)

func _celebrate(now: bool) -> void:
	if now:
		Phrases.learn(WORD)
		for note: StringName in _runes:
			_runes[note].emission_energy_multiplier = 0.9
		return
	for note: StringName in _runes:
		create_tween().tween_property(_runes[note], "emission_energy_multiplier", 0.9, 2.0)
	await _answer()
	if is_inside_tree():
		PhraseStrip.show_learned(self, WORD, true)

# ---- the ring ----------------------------------------------------------

func _build() -> void:
	play_on = true
	var m := Mold.new()
	m.grime = 0.0
	# Turf and a paved floor; nothing overhead. Low banks close it in, so it is a room without being one.
	m.solid_box(Vector3(16.6, 0.3, 16.6), Vector3(0, -0.15, -8), &"stone")
	m.block("turf", Vector3(16.6, 0.1, 16.6), Vector3(0, -0.06, -8), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for ring: Array in [[1.35, 9], [2.35, 14], [3.4, 20], [4.5, 27]]:
		for i: int in ring[1]:
			if rng.randf() < 0.12:
				continue
			var a: float = TAU * i / ring[1] + rng.randf() * 0.05
			var wide: float = TAU * ring[0] / ring[1] * 0.92
			m.block("~old_stone", Vector3(0.93, 0.06, wide), Mold.turned(CENTRE + Vector3(cos(a), 0, sin(a)) * ring[0] + Vector3(0, rng.randf_range(-0.022, -0.012), 0), -rad_to_deg(a) + rng.randf_range(-2, 2), rng.randf_range(-0.6, 0.6)), 0.014)
	for i in 5:
		m.block("~old_stone", Vector3(rng.randf_range(1.5, 1.9), 0.06, 0.5), Mold.turned(Vector3(rng.randf_range(-0.1, 0.1), -0.018, -0.35 - i * 0.62), rng.randf_range(-4, 4)), 0.014)
	_banks(m, rng)
	# The one that fell, long ago, face down.
	var f := deg_to_rad(FALLEN)
	var lie := CENTRE + Vector3(cos(f), 0, -sin(f)) * (REACH + 0.75)
	_stone(m, Mold.turned(lie + Vector3(0, 0.24, 0), 14, -87, 6), 1.75, 31)
	m.solid_box(Vector3(0.9, 0.5, 1.9), lie + Vector3(0, 0.25, 0.0), &"stone")
	m.build(self, "Ground", _paints())
	_ring()
	_gnomon()
	_slab_and_shadow()
	voice = PhraseVoice.new()
	voice.voice = &"stone"
	voice.volume_db = 2.0
	voice.position = CENTRE + Vector3(0, 2.2, 0)
	add_child(voice)
	voice.listen([WORD] as Array[StringName])
	voice.heard.connect(_heard)
	voice.patience = INF
	voice.note_sung.connect(func(note: StringName, _i: int) -> void: _shine(note))
	_things()

static var _own := {}
static func _paints() -> Dictionary:
	if _own.is_empty():
		for row: Array in [["turf", "56683a", 1.0], ["turf2", "6d7c46", 1.0], ["heather", "8a5a86", 1.0]]:
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color(row[1])
			paint.roughness = row[2]
			_own[row[0]] = paint
		_own.turf = PuzzleLook.green(Color("2f3a20"), Color("626538"), 0.6)
		_own.turf2 = PuzzleLook.green(Color("384325"), Color("6e6c40"), 0.8)
	return _own

func _banks(m: Mold, rng: RandomNumberGenerator) -> void:
	for i in 44:
		var a := TAU * i / 44.0
		var p := CENTRE + Vector3(cos(a), 0, sin(a)) * 7.75
		if p.z > -1.4 and absf(p.x) < 1.7:
			continue
		var big := rng.randf_range(0.7, 1.15)
		var heap := p.clamp(Vector3(-7.6, 0, -15.6), Vector3(7.6, 0, -0.5))
		m.lathe("turf" if i % 3 else "turf2", [Vector2(0.98, -0.1), Vector2(0.8, 0.22), Vector2(0.48, 0.44), Vector2(0, 0.52)], Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.8, big, 1.15)), heap), 12, 80.0)
		for k in 6:
			var q := heap + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
			q.y = _bank_top(((q - heap) / Vector3(0.8, 1, 1.15)).length()) * big - 0.03
			for b in 3:
				m.tube("turf2" if k % 2 else "heather", [q, q + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.1, 0.26), rng.randf_range(-0.1, 0.1))], [0.008, 0.001], 3, false)
		# As solid as it looks: knee high, and a slope on either side that anybody walks over
		for s: float in [-1.0, 1.0]:
			_slope(m, heap + Vector3.UP * 0.42, -a if s > 0.0 else PI - a, 0.75, 1.3)
	# The ground outside is up to 0.8 m lower than the turf (the path from the west): a slope at the edge, and one step below it
	for s: float in [-1.0, 1.0]:
		_slope(m, Vector3(s * 8.3, 0, -8.0), 0.0 if s > 0.0 else PI, 0.7, 16.6)
	_slope(m, Vector3(0, 0, -16.3), PI * 0.5, 0.7, 16.6)

## Something to walk on that falls away from `top` at 40 degrees, `long` metres; `yaw` 0 is towards +X.
func _slope(m: Mold, top: Vector3, yaw: float, long: float, wide: float) -> void:
	var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, deg_to_rad(-40.0))
	m.solid_box(Vector3(long, 0.3, wide), Transform3D(tilt, top + tilt * Vector3(long * 0.5, -0.15, 0)), &"stone")

## How high a bank is so far from its middle. The same outline as the lathe above.
func _bank_top(far: float) -> float:
	for row: Array in [[0.48, 0.52, 0.0, 0.44], [0.8, 0.44, 0.48, 0.22], [0.92, 0.22, 0.8, 0.0]]:
		if far < row[0]:
			return remap(far, row[2], row[0], row[1], row[3])
	return 0.0

## A standing stone: a rough slab, leaning and weathered, `high` metres from the turf.
func _stone(m: Mold, at_: Transform3D, high: float, seed_: int, wide := 0.72, thick := 0.36) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 1.1
	var around := 14
	var up := maxi(int(high / 0.2), 5)
	var b := m._bag("~old_stone")
	var pt := func(i: int, j: int) -> Vector3:
		var t := float(j) / up
		var a := TAU * i / around
		var k := pow(pow(absf(cos(a)), 4.0) + pow(absf(sin(a)), 4.0), -0.25)
		var shrink := (1.0 - 0.16 * t) * (1.0 if j < up else 0.0) * (0.86 if j == up - 1 else 1.0)
		var p := Vector3(cos(a) * k * wide * 0.5 * shrink, t * high - (0.0 if j else 0.15), sin(a) * k * thick * 0.5 * shrink)
		return p + Vector3(noise.get_noise_3d(p.x * 2.0, p.y * 1.6, p.z * 2.0 + seed_), 0, noise.get_noise_3d(p.z * 2.0, p.y * 1.6 + 9.0, p.x * 2.0)) * 0.1 * (1.0 if j < up else 0.0)
	for j in up:
		for i in around:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			var nn := []
			for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var du: Vector3 = pt.call(c.x + 1, mini(c.y, up - 1)) - pt.call(c.x - 1, mini(c.y, up - 1))
				var dv: Vector3 = pt.call(c.x, mini(c.y + 1, up)) - pt.call(c.x, maxi(c.y - 1, 0))
				var n := du.cross(dv).normalized()
				var out := pt.call(c.x, mini(c.y, up - 1)) as Vector3
				if n.dot(Vector3(out.x, 0.001 if c.y < up else 1.0, out.z)) < 0.0:
					n = -n
				nn.append((at_.basis * (n if c.y < up else Vector3.UP)).normalized())
			m._quad(b, q.map(func(p: Vector3) -> Vector3: return at_ * p), nn, [0.3, 0.3, 0.3, 0.3])

func _ring() -> void:
	for i in STONES.size():
		var note: StringName = STONES[i][0]
		var a := deg_to_rad(STONES[i][1])
		var p := CENTRE + Vector3(cos(a), 0, -sin(a)) * REACH
		var inward := (CENTRE - p).normalized()
		var key := KeyPiece.new()
		key.verb = "Touch the stone"
		key.tick_sound = &""
		key.give = Vector3.ZERO
		key.extra_reach = 0.2
		key.box = AABB(Vector3(-0.42, 0.3, -0.25), Vector3(0.84, tall(note) - 0.2, 0.5))
		add_piece(key, "Stone_" + note, p)
		key.rotation.y = atan2(inward.x, inward.z)
		var m := Mold.new()
		m.grime = 0.0
		_stone(m, Transform3D(Basis(Vector3.BACK, deg_to_rad([2.0, -3.0, 1.5, -1.0, 3.0, -2.0][i])), Vector3.ZERO), tall(note), 3 + i)
		m.build(key.body, "Stone", _paints())
		# Its shape is cut near the top and worn; it fills with light when it hums.
		var glow := PuzzleLook.glow(Color("ffcf80").lerp(Phrases.color(note), 0.4), 0.0, true)
		glow.albedo_color = Color("3a3630")
		_runes[note] = glow
		var r := Mold.new()
		NoteShape.add(r, "", note, 0.36, 0.05, Vector3(0, tall(note) - 0.42, 0.155))
		r.build(key.body, "Rune", {"": glow})
		var solid := Mold.new()
		solid.solid_box(Vector3(0.8, tall(note), 0.45), Vector3(0, tall(note) * 0.5, 0), &"stone")
		solid.build(key, "Solid")
		key.pressed.connect(func(_k: KeyPiece) -> void: _hum(note))

func _gnomon() -> void:
	var p := TurnPiece.new()
	p.verb = "Turn the tall stone"
	p.count = FACES
	p.step_degrees = 360.0 / FACES
	p.from_degrees = -TRUE_FACE * 360.0 / FACES
	p.axis = Vector3.UP
	p.tick_sound = &"stone_slide"
	p.rest_sound = &""
	p.box = AABB(Vector3(-0.6, 0.5, -0.6), Vector3(1.2, 1.7, 1.2))
	p.extra_reach = 0.4
	add_piece(p, "Gnomon", CENTRE)
	start_at(p, BEGIN)
	# A plate of stone 3.4 m high with three windows cut in it like stairs going down, and one, two and three small holes under them.
	var m := Mold.new()
	m.grime = 0.0
	var notes := Phrases.notes(WORD)
	var wide := 1.24
	var step := wide / notes.size()
	var top := func(i: int) -> float: return 2.32 + Phrases.height(notes[i]) * 1.0
	for i in notes.size():
		var x := -wide * 0.5 + (i + 0.5) * step
		var y: float = (top.call(i) as float) - 0.26
		m.block("~old_stone", Vector3(step + 0.004, y - 0.13 + 0.2, 0.26), Vector3(x, (y - 0.13 - 0.2) * 0.5, 0), 0.0)
		m.block("~old_stone", Vector3(step + 0.004, 0.14, 0.26), Vector3(x, y + 0.2, 0), 0.02)
		for s: float in [-1.0, 1.0]:
			m.block("~old_stone", Vector3(0.035, 0.28, 0.26), Vector3(x + s * (step * 0.5 - 0.017), y, 0), 0.0)
		# The window: its shape as a rim, so it can be seen on the stone itself by whoever looks closely.
		for z: float in [-0.135, 0.135]:
			var line := []
			for q in NoteShape.of(notes[i]):
				line.append(Vector3(x + q.x * 0.24, y + q.y * 0.24, z))
			line.append(line[0])
			m.tube("~old_stone", line, 0.013, 5, false)
			# Those that do not reach the edge of the window are left standing on a little stem
			for s: float in [-1.0, 1.0]:
				var tip: Vector3 = line[0]
				for q: Vector3 in line:
					if q.y * s > tip.y * s:
						tip = q
				if absf(tip.y - y) < 0.13:
					m.tube("~old_stone", [tip, Vector3(tip.x, y + s * 0.14, tip.z)], 0.013, 5, false)
			for k in i + 1:
				m.ball("window_dark", 0.022, Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, 0.3)), Vector3(x + (k - i * 0.5) * 0.09, y - 0.24, z)), 8)
	m.lathe("~old_stone", [Vector2(0.86, -0.02), Vector2(0.84, 0.16), Vector2(0.78, 0.22), Vector2(0.0, 0.24)], Vector3.ZERO, 22)
	m.block("~old_stone", Vector3(1.5, 0.1, 0.12), Vector3(0, 1.05, 0.0), 0.03)
	m.build(p.body, "Gnomon", _paints())
	var solid := Mold.new()
	solid.solid_drum(0.72, 3.0, Vector3.ZERO, &"stone")
	solid.lathe("~old_stone", [Vector2(1.02, -0.02), Vector2(1.0, 0.06), Vector2(0.88, 0.07)], Vector3.ZERO, 26)
	for i in FACES:
		var a := TAU * i / FACES
		solid.ball("~old_stone", 0.045, Vector3(cos(a) * 0.95, 0.06, sin(a) * 0.95), 8)
	solid.build(self, "Socket")
	(get_node("Socket") as Node3D).position = CENTRE

func _slab_and_shadow() -> void:
	var m := Mold.new()
	m.grime = 0.0
	# The stone that catches it, tipped a little to the reader.
	var lie := Mold.turned(Vector3(0, 0.18, -10.95), 0, 7)
	m.block("~old_stone", Vector3(2.5, 0.9, 3.5), lie, 0.05)
	m.solid_box(Vector3(2.5, 0.9, 3.5), lie, &"stone")
	m.build(self, "Table")
	_dark = StandardMaterial3D.new()
	_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dark.albedo_color = Color(0.02, 0.025, 0.05, 0.66)
	_light = PuzzleLook.veil(Color(1.0, 0.86, 0.58, 0.0), true)
	_shade.name = "Shadow"
	_shade.transform = lie * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.453, 0))
	add_child(_shade)
	var notes := Phrases.notes(WORD)
	var wide := 1.7
	var step := wide / notes.size()
	# Its foot is at the turning stone and its head away from the door, so it stands upright for whoever turns the stone.
	var line := PackedVector2Array([Vector2(-wide * 0.5, -1.7)])
	for i in notes.size():
		var h := lerpf(-0.25, 1.25, Phrases.height(notes[i])) + 0.36
		line.append(Vector2(-wide * 0.5 + i * step, h))
		line.append(Vector2(-wide * 0.5 + (i + 1) * step, h))
	line.append(Vector2(wide * 0.5, -1.7))
	var dark := Mold.new()
	dark.plate("", line, 0.002, Vector3.ZERO)
	_flat(dark.build(_shade, "Dark", {"": _dark}))
	var light := Mold.new()
	for i in notes.size():
		var h := lerpf(-0.25, 1.25, Phrases.height(notes[i]))
		var x := -wide * 0.5 + (i + 0.5) * step
		NoteShape.add(light, "", notes[i], 0.36, 0.002, Vector3(x, h, 0.004))
		for k in i + 1:
			light.plate("", Mold.disc(0.03, 12), 0.002, Vector3(x + (k - i * 0.5) * 0.12, h - 0.42, 0.004))
	_flat(light.build(_shade, "Light", {"": _light}))

func _flat(node: Node3D) -> void:
	for n: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _things() -> void:
	# Somebody came up here often, and left a stool, a flask and her lamp.
	Shell.prop(self, "crate_wood_small", Vector3(2.2, 0, -3.2), 25.0, true)
	Shell.prop(self, "mug", Vector3(2.3, 0.455, -3.3), 25.0)
	Shell.prop(self, "sketchbook", Vector3(2.05, 0.455, -3.1), -30.0)
	Shell.prop(self, "pebbles", Vector3(-3.0, 0, -13.2), -30.0)
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(1.75, 0.0, -2.7)
	lamp.reach = 6.0
	lamp.energy = 2.2
	add_child(lamp)

func views() -> Array:
	return [
		["ring", Vector3(0, 0, -1.0), 0.0, 2.0, ""],
		["shadow", Vector3(1.3, 0, -7.7), 18.0, -30.0, ""],
		["aligned", Vector3(1.3, 0, -7.7), 18.0, -30.0, "line_up", 1.5],
		["stone", Vector3(-3.0, 0, -7.0), 112.0, 4.0, ""],
		["done", Vector3(3.6, 0, -4.4), 45.0, 4.0, "solve", 3.0],
	]

func line_up() -> void:
	piece("Gnomon").place(TRUE_FACE, true)

func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	for i in mini(moves, 260):
		var p: PuzzlePiece = pieces[rng.randi() % pieces.size()]
		if p is KeyPiece:
			(p as KeyPiece).press()
		else:
			walk_to(p, rng.randi() % p.count)
		await get_tree().create_timer(rng.randf_range(0.1, 1.5) if rng.randf() < 0.3 else 0.15).timeout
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
	return [] as Array[String] if is_solved else ["lost after random playing"] as Array[String]
