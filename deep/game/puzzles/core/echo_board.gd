class_name EchoBoard extends Node3D
# A slate on which sounds show themselves: every note is drawn as its shape, at its height, from left to right.
# What the player plays is amber and hollow; what answers is pale and full. Faces +Z, origin at its middle.

const HOLD := 14.0

@export var width := 1.7
@export var height := 1.1
@export var columns := 6
@export var framed := true

var _marks: Array[MeshInstance3D] = []
var _token := 0

func _ready() -> void:
	var m := Mold.new()
	m.grime = 0.05
	if framed:
		m.block("slate", Vector3(width, height, 0.02), Vector3(0, 0, -0.01), 0.002)
		for s: float in [-1.0, 1.0]:
			m.block("wood_dark", Vector3(width + 0.12, 0.06, 0.05), Vector3(0, s * (height * 0.5 + 0.025), 0), 0.01)
			m.block("wood_dark", Vector3(0.06, height + 0.1, 0.05), Vector3(s * (width * 0.5 + 0.025), 0, 0), 0.01)
	m.build(self, "Slate", {"slate": PuzzleLook.slate()})
	# Chalk: a line for each note she has, its shape at the left; and a dotted one where there ought to be another.
	for note in Phrases.SCALE:
		var y := y_of(note)
		var chalk := PuzzleLook.veil(Color(0.62, 0.6, 0.52, 0.16))
		if note == Phrases.MISSING:
			for i in 26:
				_bar(Vector3(-width * 0.5 + 0.2 + i * (width - 0.26) / 26.0, y, 0.004), Vector2(0.018, 0.004), chalk)
		else:
			_bar(Vector3(0.05, y, 0.004), Vector2(width - 0.3, 0.004), chalk)
			_shape(note, Vector3(-width * 0.5 + (0.15 if note == &"Bb" else 0.09), y, 0.005), 0.062, PuzzleLook.veil(Color(0.7, 0.68, 0.6, 0.5)))

func y_of(note: StringName) -> float:
	return lerpf(-height * 0.5 + 0.12, height * 0.5 - 0.12, Phrases.height(note))

func x_of(column: int) -> float:
	return -width * 0.5 + 0.28 + (column + 0.5) * (width - 0.36) / columns

func _bar(at: Vector3, box: Vector2, m: Material) -> void:
	var q := QuadMesh.new()
	q.size = box
	var n := MeshInstance3D.new()
	n.mesh = q
	n.material_override = m
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func _shape(note: StringName, at: Vector3, size: float, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = NoteShape.mesh(note, size)
	n.material_override = m
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func wipe() -> void:
	for m in _marks:
		if is_instance_valid(m):
			var tween := m.create_tween()
			tween.tween_property(m.material_override, "albedo_color:a", 0.0, 0.35)
			tween.tween_callback(m.queue_free)
	_marks.clear()

## Draw one note. `answer` is the wall's hand, otherwise the player's.
func mark(note: StringName, column: int, answer: bool, lasting := false) -> void:
	if column >= columns:
		return
	var tone := Phrases.color(note).lerp(Color("cfe8ff"), 0.35) if answer else Color("ffb45a")
	var size := 0.15 if answer else 0.2
	var paint := PuzzleLook.veil(Color(tone, 0.0), true)
	var at := Vector3(x_of(column), y_of(note), 0.012 if answer else 0.008)
	var m := _shape(note, at, size, paint)
	if not answer:
		# Hollow: the slate shows through the middle.
		var core := _shape(note, Vector3(0, 0, 0.001), 0.15, PuzzleLook.slate())
		remove_child(core)
		m.add_child(core)
	_marks.append(m)
	var tween := m.create_tween()
	tween.tween_property(paint, "albedo_color:a", 1.0 if answer else 0.75, 0.06)
	tween.parallel().tween_property(m, "scale", Vector3.ONE, 0.25).from(Vector3.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(paint, "albedo_color:a", 0.6 if answer else 0.4, 1.2)
	if not lasting:
		tween.tween_interval(HOLD)
		tween.tween_property(paint, "albedo_color:a", 0.0, 3.0)
		tween.tween_callback(m.queue_free)

## The whole phrase, for good.
func write(notes: Array[StringName]) -> void:
	wipe()
	for i in notes.size():
		mark(notes[i], i, true, true)
