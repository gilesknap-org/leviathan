class_name VanceInstrument extends Node3D
# Dr Vance's instrument: seven brass tongues hung on a rail that climbs like the notes do. Each carries its shape.
# Between the second and the third there is an empty hook with a bit of yellow wool on it: the note she never found.
# Stand in front of it (+Z). Tongues are pieces of the puzzle it stands in.

signal played(note: StringName)

const NOTES: Array[StringName] = [&"D", &"F", &"G", &"A", &"Bb", &"C", &"D2"]
const WIDTH := 1.12
const LOW := 1.02
const RISE := 0.44

@export var voice := &"brass"
## Its feet: 0 hangs on a wall or stands on a table, otherwise the height of the stand.
@export var stand := 1.0

var keys := {}
var _flash := {}

## Where a note hangs: left to right as they climb, at the height it is always drawn at.
static func place_of(note: StringName) -> Vector3:
	var column := Phrases.SCALE.find(note)
	return Vector3(lerpf(-WIDTH * 0.5, WIDTH * 0.5, column / 7.0), LOW + Phrases.height(note) * RISE, 0)

func setup(puzzle: QuietPuzzle) -> void:
	_frame()
	for note in NOTES:
		var key := KeyPiece.new()
		key.verb = "Play the note"
		key.tick_sound = &""
		key.give = Vector3(0, 0, -0.018)
		key.tilt = Vector3(0.10, 0, 0.02)
		key.box = AABB(Vector3(-0.075, -0.09, -0.04), Vector3(0.15, 0.42, 0.08))
		puzzle.add_piece(key, "Tongue_" + String(note).replace("#", "s"), place_of(note), self)
		_tongue(key, note)
		key.pressed.connect(func(_k: KeyPiece) -> void: strike(note))
		keys[note] = key

func strike(note: StringName) -> void:
	PuzzleSound.note(voice, note, to_global(place_of(note)))
	light(note)
	played.emit(note)

## Make a tongue shine for a moment, whoever played it.
func light(note: StringName) -> void:
	if not _flash.has(note):
		return
	var m: StandardMaterial3D = _flash[note]
	var tween := create_tween()
	tween.tween_property(m, "emission_energy_multiplier", 2.4, 0.05)
	tween.tween_property(m, "emission_energy_multiplier", 0.12, 1.1)

func _tongue(key: KeyPiece, note: StringName) -> void:
	var h := Phrases.height(note)
	var length := lerpf(0.34, 0.2, h)
	var m := Mold.new()
	m.grime = 0.04
	# The tongue swings from its cords, so its middle is above the origin; the shape hangs at the origin.
	m.block("brass", Vector3(0.052, length, 0.012), Vector3(0, 0.06 + length * 0.5, 0), 0.004)
	m.block("brass", Vector3(0.012, 0.03, 0.006), Vector3(0, 0.05, 0))
	for x: float in [-0.017, 0.017]:
		m.tube("rope", [Vector3(x, 0.045 + length, 0), Vector3(x * 0.6, _rail_y(place_of(note).x) - place_of(note).y - 0.02, 0)], 0.0028, 5, false)
	NoteShape.add(m, "brass", note, 0.118, 0.008, Vector3(0, 0, -0.006), 0.002)
	m.build(key.body, "Tongue")
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Phrases.color(note).darkened(0.12)
	paint.roughness = 0.3
	paint.emission_enabled = true
	paint.emission = Phrases.color(note)
	paint.emission_energy_multiplier = 0.12
	_flash[note] = paint
	var e := Mold.new()
	NoteShape.add(e, "", note, 0.092, 0.004, Vector3(0, 0, 0.0005), 0.0015)
	e.build(key.body, "Enamel", {"": paint})

static func _rail_y(x: float) -> float:
	var t := inverse_lerp(-WIDTH * 0.5, WIDTH * 0.5, x)
	return LOW + 0.47 + t * RISE * 0.86

func _frame() -> void:
	var m := Mold.new()
	var x := WIDTH * 0.5 + 0.12
	var left := _rail_y(-x)
	var right := _rail_y(x)
	# The climbing rail, two posts and a foot: a towel horse, sawn and screwed together again.
	var rail := Vector3(x * 2.0, right - left, 0)
	m.block("wood", Vector3(rail.length() + 0.1, 0.05, 0.036), Transform3D(Basis(rail.normalized(), Vector3.BACK.cross(rail.normalized()), Vector3.BACK), Vector3(0, (left + right) * 0.5, 0)), 0.008)
	for side: float in [-1.0, 1.0]:
		var top := left if side < 0.0 else right
		var foot := 0.0 if stand > 0.0 else 0.72
		m.block("wood", Vector3(0.042, top - foot + 0.08, 0.036), Vector3(side * x, (top + foot + 0.08) * 0.5, 0), 0.008)
		m.block("brass", Vector3(0.056, 0.07, 0.044), Vector3(side * x, top - 0.005, 0), 0.004)
		if stand > 0.0:
			m.block("wood", Vector3(0.05, 0.05, 0.5), Vector3(side * x, 0.025, 0), 0.01, true, &"wood")
			for z: float in [-1.0, 1.0]:
				m.tube("wood", [Vector3(side * x, 0.3, 0), Vector3(side * x, 0.05, z * 0.2)], 0.012, 6)
	if stand > 0.0:
		m.block("wood", Vector3(x * 2.0, 0.045, 0.03), Vector3(0, 0.34, 0), 0.008)
		m.solid_box(Vector3(x * 2.0, 1.4, 0.1), Vector3(0, 0.7, 0), &"wood")
	for note in NOTES:
		var p := place_of(note)
		m.ball("brass", 0.009, Vector3(p.x, _rail_y(p.x) - 0.022, 0.0), 8)
	# The empty hook.
	var gap := place_of(Phrases.MISSING)
	var y := _rail_y(gap.x) - 0.025
	var hook: Array = [Vector3(gap.x, y, 0), Vector3(gap.x, y - 0.03, 0)]
	for i in 8:
		var a := PI * 0.5 - i * PI * 1.35 / 7.0
		hook.append(Vector3(gap.x + cos(a) * 0.014 , y - 0.044 + sin(a) * 0.014, 0))
	m.tube("brass", hook, 0.0028, 6)
	var wool := []
	for i in 40:
		var t := i / 39.0
		wool.append(Vector3(gap.x + sin(t * 23.0) * 0.012, y - 0.055 - t * 0.12, cos(t * 19.0) * 0.012))
	m.tube("cable_yellow", wool, 0.0035, 5)
	m.build(self, "Frame")
