class_name DuetPuzzle extends QuietPuzzle
# A garden with a pool. Eight tall flowers stand in a bow, each as high as its note; one is a bud that will not open.
# The garden sings the beginning of something the player has learned. The notes hang over the water as lights, and on the water
# there are empty rings, one for each note it leaves out. Then it waits, as long as you like. If the answer is another one it
# sings the whole of it, softly, and asks again. Four times, for the four words.
# Then it sings a word that Vance never finished, with a hole in the middle of it: one ring between two lights. She never had
# that note, and nor has any instrument. The bud has it.

## Word, and which of its notes the garden leaves out.
const ROUNDS := [[&"hello", [2]], [&"here", [1, 2]], [&"please", [1, 2]], [&"go", [1, 2]], [&"thank_you", [1]]]
const STAND := Vector3(0, 0, -7.4)
const BOW := 1.95
const POOL := Vector3(0, 0.05, -14.2)
const COLUMNS := 3
const SOFT := Color("ffe2b0")

var turn := 0
var bud_open := false
var singing := false

var _made: Array[StringName] = []
var _voice: PhraseVoice
var _flowers := {}
var _hearts := {}
var _air: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _wait := 1.2
var _asked := false
var _open_now := 0.0
var _bud_petals: Array[Node3D] = []
var _glades: Array[LightFixture] = []
var _blooms: Array[Node3D] = []
var _song := 0

# ---- singing together --------------------------------------------------

func word() -> StringName:
	return ROUNDS[mini(turn, ROUNDS.size() - 1)][0]

## Places in the word that are left to the player.
func gaps() -> Array:
	return ROUNDS[mini(turn, ROUNDS.size() - 1)][1]

func rest() -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in gaps():
		out.append(Phrases.notes(word())[i])
	return out

func _process(delta: float) -> void:
	_sway()
	_open_now = move_toward(_open_now, 1.0 if bud_open else 0.0, delta * 0.45)
	_pose_bud()
	for i in _glades.size():
		_glades[i].base_energy = move_toward(_glades[i].base_energy, 2.2 if i < turn or is_solved else 0.35, delta * 1.1)
	if is_solved or singing or not (occupied() or helping):
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if not _made.is_empty():
		# They stopped half way: ask again.
		_made.clear()
	_ask()

## The garden's part, with rings where the player's should be.
func _ask() -> void:
	singing = true
	_song += 1
	var mine := _song
	_clear()
	var notes := Phrases.notes(word())
	var lengths := Phrases.lengths(word())
	for i in notes.size():
		if i in gaps():
			_ring(i)
		else:
			_sing(notes[i], i)
		await get_tree().create_timer(lengths[i] * Phrases.beat(), false).timeout
		if mine != _song or not is_inside_tree():
			return
	_asked = true
	singing = false
	# It asks again now and then, in no hurry.
	_wait = 11.0

func _sing(note: StringName, column: int, soft := 0.0) -> void:
	PuzzleSound.note(&"her", note, to_global(POOL + Vector3.UP * 2.0), 2.0 - soft)
	_hang(note, column, true)

func _play(note: StringName) -> void:
	var key: KeyPiece = _flowers[note]
	if note == Phrases.MISSING and not bud_open:
		if turn < ROUNDS.size() - 1 or singing or not _asked:
			PuzzleSound.play(&"paper", key.global_position, -12.0, 0.7)
			return
		bud_open = true
		PuzzleSound.play(&"bloom", key.global_position, 0.0, 1.0, 8.0)
	PuzzleSound.note(&"garden", note, key.to_global(Vector3.ZERO), 2.0)
	_shine(note)
	if is_solved:
		return
	if singing or not _asked:
		# Playing while it sings is welcome, but it is not an answer.
		return
	var want := rest()
	_hang(note, gaps()[_made.size()], false)
	_made.append(note)
	_wait = 9.0
	if _made.size() >= want.size():
		_judge()

func _judge() -> void:
	singing = true
	_asked = false
	_song += 1
	var mine := _song
	var right := _made == rest()
	_made.clear()
	await get_tree().create_timer(0.75, false).timeout
	if mine != _song or not is_inside_tree():
		return
	if not right and turn == ROUNDS.size() - 1:
		# It does not know the end of this one either.
		singing = false
		_wait = 1.2
		return
	_clear()
	var notes := Phrases.notes(word())
	var lengths := Phrases.lengths(word())
	if right:
		PuzzleSound.phrase(word(), to_global(POOL + Vector3.UP * 2.0), -1.0)
	for i in notes.size():
		if right:
			_hang(notes[i], i, true)
		else:
			_sing(notes[i], i, 5.0)
		if right:
			PuzzleSound.note(&"garden", notes[i], to_global(STAND + Vector3(0, 1.5, -2)), -5.0, -12)
			_shine(notes[i])
		await get_tree().create_timer(lengths[i] * Phrases.beat(), false).timeout
		if mine != _song or not is_inside_tree():
			return
	if right:
		turn += 1
		_bloom(turn - 1, false)
	singing = false
	_wait = 2.4 if right else 1.6
	changed.emit()
	check()

func _is_right() -> bool:
	return turn >= ROUNDS.size()

func next_move() -> Array:
	if singing or not _asked or is_solved:
		return []
	var want := rest()
	if _made.size() >= want.size() or _made != want.slice(0, _made.size()):
		return []
	return [_flowers[want[_made.size()]], 0]

func _until_still() -> void:
	while is_inside_tree() and singing:
		await get_tree().process_frame

func _hint_branch() -> String:
	return "_b" if turn >= ROUNDS.size() - 1 else ""

func _more() -> Dictionary:
	return {turn = turn, bud = bud_open}

func _more_back(data: Dictionary) -> void:
	_song += 1
	turn = int(data.get("turn", 0))
	bud_open = bool(data.get("bud", false))
	_open_now = 1.0 if bud_open else 0.0
	singing = false
	_asked = false
	_made.clear()
	_wait = 1.2
	_clear()
	for i in ROUNDS.size():
		if i < turn:
			_bloom(i, true)

func _celebrate(now: bool) -> void:
	turn = ROUNDS.size()
	bud_open = true
	Phrases.learn(&"thank_you")
	if now:
		_open_now = 1.0
		for i in ROUNDS.size():
			_bloom(i, true)
		return
	_clear()
	await get_tree().create_timer(1.6, false).timeout
	if not is_inside_tree():
		return
	PhraseStrip.show_learned(self, &"thank_you")
	_voice.note_sung.connect(func(note: StringName, _i: int) -> void:
		_shine(note)
		_drift(note))
	_voice.chorus()

# ---- lights in the air -------------------------------------------------

static func _column(i: int) -> float:
	return (i - (COLUMNS - 1) * 0.5) * 1.7

static func _place(note: StringName, column: int) -> Vector3:
	return POOL + Vector3(_column(column), 1.25 + Phrases.height(note) * 2.1, 0.8)

func _hang(note: StringName, column: int, hers: bool) -> void:
	if column < _rings.size() and _rings[column]:
		_fade(_rings[column])
		_rings[column] = null
	var m := MeshInstance3D.new()
	m.mesh = NoteShape.mesh(note, 0.62 if hers else 0.5)
	var paint := PuzzleLook.veil(Color(Phrases.color(note).lerp(Color.WHITE, 0.15), 0.0), true)
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = _place(note, column)
	add_child(m)
	_air.append(m)
	var tween := m.create_tween()
	tween.tween_property(paint, "albedo_color:a", 1.0, 0.1)
	tween.parallel().tween_property(m, "scale", Vector3.ONE, 0.5).from(Vector3.ONE * 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(paint, "albedo_color:a", 0.7, 1.4)

func _ring(column: int) -> void:
	while _rings.size() < COLUMNS:
		_rings.append(null)
	var m := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.27
	torus.outer_radius = 0.31
	torus.rings = 40
	torus.ring_segments = 6
	m.mesh = torus
	m.scale.y = 0.3
	var paint := PuzzleLook.veil(Color(SOFT, 0.0), true)
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = POOL + Vector3(_column(column), 0.05, 0.8)
	add_child(m)
	_rings[column] = m
	var tween := m.create_tween()
	tween.tween_property(paint, "albedo_color:a", 0.9, 0.5)
	var beat := m.create_tween().set_loops()
	beat.tween_property(m, "scale", Vector3(1.14, 0.3, 1.14), 1.1).set_trans(Tween.TRANS_SINE)
	beat.tween_property(m, "scale", Vector3(1.0, 0.3, 1.0), 1.1).set_trans(Tween.TRANS_SINE)

func _fade(m: MeshInstance3D) -> void:
	if not is_instance_valid(m):
		return
	var tween := create_tween()
	tween.tween_property(m.material_override, "albedo_color:a", 0.0, 0.5)
	tween.tween_callback(m.queue_free)

func _clear() -> void:
	for m in _air:
		_fade(m)
	_air.clear()
	for m in _rings:
		if m:
			_fade(m)
	_rings.clear()

## In the last song a light rises from the water for every note.
func _drift(note: StringName) -> void:
	var at := Vector3(randf_range(-4.5, 4.5), 0.1, randf_range(-17.0, -11.5))
	var m := MeshInstance3D.new()
	m.mesh = NoteShape.mesh(note, 0.34)
	var paint := PuzzleLook.veil(Color(Phrases.color(note), 0.0), true)
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = at
	add_child(m)
	var tween := m.create_tween()
	tween.tween_property(paint, "albedo_color:a", 0.95, 0.3)
	tween.parallel().tween_property(m, "position:y", 7.5, 7.0).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(paint, "albedo_color:a", 0.0, 3.0).set_delay(4.0)
	tween.tween_callback(m.queue_free)

# ---- the flowers -------------------------------------------------------

static func flower_place(note: StringName) -> Vector3:
	var i := Phrases.SCALE.find(note)
	var a := deg_to_rad(lerpf(-74.0, 74.0, i / 7.0))
	return STAND + Vector3(sin(a) * BOW, 0.72 + Phrases.height(note) * 0.95, -cos(a) * BOW)

func _make_flowers() -> void:
	for note in Phrases.SCALE:
		var at := flower_place(note)
		var key := KeyPiece.new()
		key.verb = "Play the flower"
		key.tick_sound = &""
		key.give = Vector3(0, -0.03, -0.02)
		key.tilt = Vector3(0.14, 0, 0.05)
		key.extra_reach = 0.5
		key.box = AABB(Vector3(-0.2, -0.2, -0.14), Vector3(0.4, 0.4, 0.3))
		add_piece(key, "Flower_" + String(note).replace("#", "s"), at)
		key.rotation.y = atan2(STAND.x - at.x, STAND.z - at.z)
		_flowers[note] = key
		key.pressed.connect(func(_k: KeyPiece) -> void: _play(note))
		var stem := Mold.new()
		stem.grime = 0.0
		var foot := Vector3(0.05 * sin(at.x * 9.0), -at.y, -0.16)
		stem.tube("kelp", Mold.curve([foot, Vector3(0.07 * sin(at.x * 5.0), -at.y * 0.55, -0.2), Vector3(0, -0.2, -0.14), Vector3(0, -0.01, -0.05)], 6), RhythmPuzzle._taper(19, 0.034, 0.016), 9)
		for k in 3:
			var side := Basis(Vector3.UP, TAU * k / 3.0 + at.x)
			var leaf := []
			for j in 8:
				var u := j / 7.0
				leaf.append(foot + side * Vector3(0.5 * u, 0.42 * sin(u * 2.3), 0))
			stem.tube("kelp", leaf, [0.012, 0.04, 0.055, 0.056, 0.05, 0.038, 0.02, 0.003], 6)
		stem.build(key, "Stem")
		_head(key, note)

func _petal_color(note: StringName) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Phrases.color(note).lerp(Color("fff4e6"), 0.25)
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Phrases.color(note)
	m.emission_energy_multiplier = 0.22
	m.backlight_enabled = true
	m.backlight = Phrases.color(note) * 0.5
	return m

## A corolla, and in its middle the shape of the note, pale and shining.
func _head(key: KeyPiece, note: StringName) -> void:
	var petals := 7
	var paint := _petal_color(note)
	for k in petals * 2:
		var inner := k >= petals
		var node := Node3D.new()
		node.rotation.z = TAU * (k + (0.5 if inner else 0.0)) / petals
		key.body.add_child(node)
		var hinge := Node3D.new()
		node.add_child(hinge)
		var long := 0.15 if inner else 0.215
		hinge.add_child(_petal(long, paint))
		hinge.set_meta(&"wide", 0.45 if inner else 0.12)
		hinge.rotation.x = hinge.get_meta(&"wide")
		hinge.position.z = 0.012 if inner else 0.0
		if note == Phrases.MISSING:
			_bud_petals.append(hinge)
	var heart := StandardMaterial3D.new()
	heart.albedo_color = Color("fff6dc")
	heart.emission_enabled = true
	heart.emission = Phrases.color(note).lerp(Color.WHITE, 0.4)
	heart.emission_energy_multiplier = 0.6
	_hearts[note] = heart
	var m := Mold.new()
	m.grime = 0.0
	NoteShape.add(m, "", note, 0.15, 0.022, Vector3(0, 0, 0.055), 0.006)
	m.ball("cup", 0.05, Vector3.ZERO, 8)		# what the petals and the shape sit in
	var made := m.build(key.body, "Heart", {"": heart, "cup": paint})
	if note == Phrases.MISSING:
		_bud_petals.append(made)

## One petal lying up along +Y from the origin, cupped.
static func _petal(long: float, paint: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 8
	var cols := 5
	for j in rows + 1:
		var u := float(j) / rows
		var wide := long * 0.36 * pow(sin(PI * clampf(u * 0.86 + 0.1, 0.0, 1.0)), 0.8)
		for i in cols + 1:
			var v := float(i) / cols * 2.0 - 1.0
			st.set_uv(Vector2(v * 0.5 + 0.5, u))
			st.add_vertex(Vector3(v * wide, u * long, 0.05 * long * v * v * 4.0 + 0.16 * long * u * u))
	for j in rows:
		for i in cols:
			var a := j * (cols + 1) + i
			for k: int in [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]:
				st.add_index(k)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = paint
	return node

func _pose_bud() -> void:
	var t := smoothstep(0.0, 1.0, _open_now)
	var shiver := 0.0
	if not bud_open and turn == ROUNDS.size() - 1 and _asked:
		shiver = 0.05 * sin(_age * 23.0) * maxf(sin(_age * 2.2), 0.0)
	for p in _bud_petals:
		if p.has_meta(&"wide"):
			p.rotation.x = lerpf(1.42 + shiver, p.get_meta(&"wide"), t)
		else:
			p.scale = Vector3.ONE * maxf(t, 0.001)

func _shine(note: StringName) -> void:
	var m: StandardMaterial3D = _hearts[note]
	var tween := create_tween()
	tween.tween_property(m, "emission_energy_multiplier", 5.0, 0.06)
	tween.tween_property(m, "emission_energy_multiplier", 0.6, 1.4)

func _sway() -> void:
	for note: StringName in _flowers:
		var key: KeyPiece = _flowers[note]
		var i := Phrases.SCALE.find(note)
		key.rotation.z = 0.035 * sin(_age * 0.8 + i * 1.3)

# ---- the garden --------------------------------------------------------

func _build() -> void:
	play_on = true
	_voice = PhraseVoice.new()
	_voice.voice = &"her"
	_voice.volume_db = 1.0
	_voice.position = POOL + Vector3.UP * 2.5
	add_child(_voice)
	var m := Mold.new()
	m.grime = 0.0
	Shell.floor_of(m, size, {floor = "rock_living", surface = &"dirt"})
	m.build(self, "Floor")
	var c := Mold.new()
	c.grime = 0.0
	Shell.cave(c, size, "rock_living", 0.38, 33, false, 0.5)
	c.solid_faces("rock_living", &"stone")
	c.close("rock_living", -4.0)
	c.build(self, "Shell")
	_pool()
	_make_flowers()
	_plants()
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(2.6, 0.46, -5.5)
	lamp.reach = 8.0
	add_child(lamp)

func _pool() -> void:
	var m := Mold.new()
	m.grime = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var outline := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var r := 1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.04 * sin(a * 5.0)
		outline.append(Vector2(cos(a) * 6.6 * r, sin(a) * 3.7 * r))
	var lie := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), POOL)
	m.plate("water", outline, 0.01, lie)
	for i in 74:
		var a := TAU * i / 74.0
		var r := 1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.04 * sin(a * 5.0)
		var at := Vector3(cos(a) * 6.7 * r, 0.0, POOL.z + sin(a) * 3.8 * r)
		var big := rng.randf_range(0.16, 0.36)
		m.ball("rock_wet", big, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.25, rng.randf_range(0.35, 0.6), 0.9)), at), 9)
	# A path of flat stones from the door to the place where one stands.
	for i in 9:
		var t := i / 8.0
		m.lathe("~old_stone", [Vector2(0.44, 0), Vector2(0.43, 0.035), Vector2(0.38, 0.05), Vector2(0, 0.052)], Mold.turned(Vector3(0.34 * sin(t * 7.0), -0.01, -0.7 - t * 6.4), rng.randf() * 360.0), 9)
	m.lathe("~old_stone", [Vector2(0.95, 0), Vector2(0.93, 0.04), Vector2(0.86, 0.06), Vector2(0, 0.062)], STAND, 24)
	# Where the lamp stands.
	m.lathe("~old_stone", [Vector2(0.34, 0), Vector2(0.3, 0.2), Vector2(0.27, 0.42), Vector2(0.24, 0.46), Vector2(0, 0.46)], Vector3(2.6, 0, -5.5), 10)
	m.solid_drum(0.3, 0.46, Vector3(2.6, 0, -5.5), &"stone")
	m.build(self, "Pool")

## Moss in cushions wherever nobody treads, thick with blades and small white flowers.
func _moss(rng: RandomNumberGenerator) -> void:
	var m := Mold.new()
	m.grime = 0.0
	for i in 300:
		var a := i * 2.39996
		var far := sqrt(rng.randf_range(0.08, 1.0))
		var at := Vector3(cos(a) * 9.0 * far, 0, -10.0 + sin(a) * 9.0 * far)
		var wide := rng.randf_range(0.3, 0.95)
		var pool := Vector2(at.x / (6.6 + wide * 0.6), (at.z - POOL.z) / (3.7 + wide * 0.6)).length()
		if pool < 1.0 or (absf(at.x) < 0.9 + wide * 0.6 and at.z > -8.6):
			continue
		var high := rng.randf_range(0.05, 0.13)
		m.lathe("moss" if i % 3 else "moss2", [Vector2(1.0, -0.02), Vector2(0.86, 0.5 * high), Vector2(0.55, 0.9 * high), Vector2(0, high)],
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(wide, 1.0, wide * rng.randf_range(0.55, 0.9))), at), 18, 80.0)
		for k in int(wide * 26):
			# From the ground, not from the cushion: at its edge that is lower than one thinks
			var q := at + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.45, 0.45)) * wide
			var tall := rng.randf_range(0.08, 0.3) * (0.6 + wide)
			var lean := Vector3(rng.randf_range(-0.07, 0.07), tall + high * 0.6, rng.randf_range(-0.07, 0.07))
			m.tube("moss" if k % 2 else "moss2", [q, q + lean * 0.6, q + lean], [0.009, 0.006, 0.001], 3, false)
			if k % 9 == 0:
				m.ball("petal", 0.018, q + lean, 6)
	m.build(self, "Moss", {moss = PuzzleLook.green(Color("22361d"), Color("5a7038"), 1.3), moss2 = PuzzleLook.green(Color("2c4628"), Color("748648"), 1.7), petal = _petal_color(&"D2")})

func _plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	_moss(rng)
	for p: Array in [[Vector3(-8.2, 0, -13.0), 60.0, 1.25], [Vector3(8.3, 0, -12.0), -70.0, 1.3], [Vector3(-7.6, 0, -17.6), 30.0, 1.5], [Vector3(7.4, 0, -17.9), -25.0, 1.5], [Vector3(0.6, 0, -19.0), 0.0, 1.6], [Vector3(-8.6, 0, -5.4), 85.0, 1.0], [Vector3(8.7, 0, -4.6), -95.0, 1.0]]:
		Shell.prop(self, "frond_tall", p[0], p[1], false, p[2])
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var at := Vector3(cos(a) * rng.randf_range(7.6, 9.0), 0, -10.0 + sin(a) * rng.randf_range(7.4, 8.8))
		if absf(at.x) < 2.0 and at.z > -3.5:
			continue
		Shell.prop(self, ["frond_glow", "growth_medium", "fungus_tall", "growth_small", "pebbles"][i % 5], at, rng.randf() * 360.0, false, rng.randf_range(0.8, 1.3))
	for p: Array in [[Vector3(-4.3, 0.06, -15.6), 20.0, "lily_pad_large"], [Vector3(4.6, 0.06, -13.3), 130.0, "lily_pad_small"], [Vector3(3.4, 0.06, -16.3), 80.0, "lily_pad_small"], [Vector3(-5.0, 0.06, -12.9), 210.0, "lily_pad_small"]]:
		Shell.prop(self, p[2], p[0], p[1])
	# Five beds round the walls, one for each word: asleep until it has been sung.
	var beds := [Vector3(-6.4, 0, -8.2), Vector3(6.4, 0, -8.2), Vector3(-6.0, 0, -18.0), Vector3(6.0, 0, -18.0), Vector3(0, 0, -18.7)]
	for i in beds.size():
		var note: StringName = Phrases.notes(ROUNDS[i][0])[-1]
		_glades.append(Shell.light(self, beds[i] + Vector3(0, 1.7, 0.4), Phrases.color(note).lerp(SOFT, 0.45), 0.35, 7.0))
		var bed := Node3D.new()
		bed.position = beds[i]
		add_child(bed)
		_blooms.append(bed)
		var paint := _petal_color(note)
		for k in 9:
			var stalk := Node3D.new()
			stalk.position = Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-0.7, 0.7))
			stalk.rotation = Vector3(rng.randf_range(0.0, 0.3), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.15, 0.15))
			stalk.scale = Vector3.ONE * 0.45
			bed.add_child(stalk)
			var tall := rng.randf_range(0.5, 1.5)
			var g := Mold.new()
			g.tube("kelp", [Vector3.ZERO, Vector3(0.05, tall * 0.5, 0), Vector3(0, tall, 0)], [0.022, 0.016, 0.011], 6)
			g.build(stalk, "Stalk")
			for q in 6:
				var petal := _petal(0.2, paint)
				petal.transform = Transform3D(Basis(Vector3.BACK, TAU * q / 6.0) * Basis(Vector3.RIGHT, 0.35), Vector3(0, tall, 0))
				stalk.add_child(petal)
	Shell.light(self, Vector3(0, 7.4, -13.0), Color("cfe9d8"), 6.5, 18.0, true)
	Shell.light(self, Vector3(0, 0.8, -14.6), Color("66d6c0"), 1.6, 8.0)
	Shell.light(self, Vector3(-3.5, 3.6, -4.0), Color("ffdcae"), 3.0, 10.0)
	var motes := WorldEffect._emitter(90, 9.0, Vector3(8, 3, 8), Vector2(0.03, 0.03), WorldEffect._dot(Color(1.0, 0.93, 0.7, 0.8), true))
	motes.position = Vector3(0, 3.0, -10.5)
	var pm: ParticleProcessMaterial = motes.process_material
	pm.gravity = Vector3(0, 0.02, 0)
	pm.initial_velocity_min = 0.03
	pm.initial_velocity_max = 0.12
	add_child(motes)

func _bloom(i: int, now: bool) -> void:
	if i >= _blooms.size():
		return
	var k := 0
	for stalk: Node3D in _blooms[i].get_children():
		if now:
			stalk.scale = Vector3.ONE
			continue
		var tween := create_tween()
		tween.tween_interval(k * 0.13)
		tween.tween_property(stalk, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		k += 1
	if not now:
		PuzzleSound.play(&"bloom", _blooms[i].global_position, -2.0, 1.0, 9.0)

func stand_for(_p: PuzzlePiece) -> Vector3:
	return STAND

func views() -> Array:
	return [
		["garden", Vector3(0, 0, -4.6), 0.0, 0.0, ""],
		["asks", STAND, 0.0, 2.0, "asked", 3.2],
		["flower", STAND + Vector3(0.3, 0, 0.1), 28.0, -14.0, ""],
		["lamp", Vector3(0.6, 0, -8.6), -140.0, -8.0, ""],
		["last", STAND, 0.0, 2.0, "last", 5.0],
		["done", Vector3(0, 0, -5.4), 0.0, 4.0, "solve", 9.0],
	]

func asked() -> void:
	_ask()

func last() -> void:
	for i in 4:
		_bloom(i, true)
	turn = 4
	_ask()

func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	helping = true
	for i in mini(moves, 160):
		(pieces[rng.randi() % pieces.size()] as KeyPiece).press()
		await get_tree().create_timer(rng.randf_range(0.05, 1.6)).timeout
		if is_solved:
			break
	print("     duet: %d of %d words after random touching" % [turn, ROUNDS.size()])
	helping = false
	if not is_solved:
		solve()
	for i in 9000:
		if is_solved:
			return []
		await get_tree().process_frame
	return ["lost after random touching: %s" % [save_state()]]
