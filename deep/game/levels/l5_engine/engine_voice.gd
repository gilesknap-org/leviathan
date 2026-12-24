class_name EngineVoice
# The phrases Dr Vance learned, as steps 0 (lowest) to 6 (highest), and the two voices that sound them: iron, and her.
# puzzles/phrases.json is the one place the phrases are written. What stands here is the same thing for a game without that file.
# The seventh word, THANK YOU, needs a note that no iron has: only she can say it.

const NOTES: Array[String] = ["D", "F", "G", "A", "Bb", "C", "D2"]
const PHRASES := {
	hello = ["D", "A", "Bb"],
	here = ["Bb", "A", "F"],
	please = ["F", "G", "D2"],
	go = ["D2", "C", "A"],
}
const WORDS := {hello = "HELLO", here = "HERE", please = "PLEASE", go = "GO"}
## In semitones from the D the sounds are recorded at.
const PITCH: Array[float] = [0.0, 3.0, 5.0, 7.0, 8.0, 10.0, 12.0]
## A note is never told by pitch alone, nor by colour: each has a shape and stands at its own height. As in puzzles/core/note_shape.gd.
const SHAPES: Array[String] = ["round", "cross", "square", "triangle", "crescent", "diamond", "star"]
const TINT: Array[Color] = [Color("e8a24a"), Color("5cc4b8"), Color("8fbf7a"), Color("7fb4d8"), Color("a996dc"), Color("e07f86"), Color("f0f0e4")]
const FILE := "res://puzzles/phrases.json"

static var _phrases := {}

static func phrase(id: String) -> Array:
	if _phrases.is_empty():
		var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE)).words if FileAccess.file_exists(FILE) else {}
		for word: String in PHRASES:
			var notes: Array = written[word].notes.map(func(n: Array) -> String: return n[0]) if written.has(word) else PHRASES[word]
			_phrases[word] = notes.map(func(n: String) -> int: return NOTES.find(n))
	return _phrases[id]

## Which phrase, if any, the last notes struck make up.
static func heard(notes: Array[int]) -> String:
	for id: String in PHRASES:
		var p := phrase(id)
		if notes.size() >= p.size() and Array(notes.slice(-p.size())) == p:
			return id
	return ""

static func iron(step: int, parent: Node, at: Vector3, volume := 0.0) -> void:
	var p := EngineSound.play("lug", parent, at, volume, 14.0)
	if p:
		p.pitch_scale = pow(2.0, PITCH[step] / 12.0)

static func hers(step: int, parent: Node, at: Vector3, volume := 0.0) -> void:
	var p := EngineSound.play("hers", parent, at, volume, 40.0)
	if p:
		p.pitch_scale = pow(2.0, PITCH[step] / 12.0)

## A mark of the given note, cut from a sheet, facing +Z.
static func mark(step: int, size: float, material: Material) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := _outline(SHAPES[step])
	st.set_normal(Vector3.BACK)
	for i in Geometry2D.triangulate_polygon(line):
		st.set_uv(line[i])
		st.add_vertex(Vector3(line[i].x, line[i].y, 0.0) * size)
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = material
	return n

static func _outline(shape: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	match shape:
		"round":
			for i in 24:
				out.append(Vector2.from_angle(TAU * i / 24.0) * 0.44)
		"square":
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				out.append(c * 0.39)
		"cross":
			for i in 4:
				var arm := Vector2.from_angle(PI * 0.5 * i)
				var side := arm.orthogonal() * -0.17
				out.append_array([arm * 0.17 - side, arm * 0.5 - side, arm * 0.5 + side])
		"triangle":
			for i in 3:
				out.append(Vector2.from_angle(PI * 0.5 + TAU * i / 3.0) * 0.56 - Vector2(0, 0.08))
		"diamond":
			for c: Vector2 in [Vector2(0, -0.58), Vector2(0.36, 0), Vector2(0, 0.58), Vector2(-0.36, 0)]:
				out.append(c)
		"star":
			for i in 10:
				out.append(Vector2.from_angle(PI * 0.5 + TAU * i / 10.0) * (0.56 if i % 2 == 0 else 0.24))
		"crescent":
			for i in 17:
				out.append(Vector2.from_angle(lerpf(PI * 0.32, PI * 1.68, i / 16.0)) * 0.5)
			for i in range(1, 14):
				out.append(Vector2(0.2, 0) + Vector2.from_angle(lerpf(PI * 1.551, PI * 0.449, i / 14.0)) * 0.4255)
	return out
