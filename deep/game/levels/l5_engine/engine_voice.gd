class_name EngineVoice
# What the Engine needs of the phrases. Their notes, lengths, shapes and colours are puzzles/phrases.json, by way of Phrases and NoteShape.
# Her last word needs the one note no iron here has: only she can say it.

const WORDS: Array[StringName] = [&"hello", &"here", &"please", &"go"]
## The irons, low to high.
const NOTES: Array[StringName] = [&"D", &"F", &"G", &"A", &"Bb", &"C", &"D2"]

## The brass voice every listening post had. The irons at the wound have some of their own weight under it.
static func struck(note: StringName, parent: Node, at: Vector3, iron: bool) -> void:
	PuzzleSound.note(&"brass", note, at, 5.0)
	if iron:
		var p := EngineSound.play("lug", parent, at, -7.0, 14.0)
		if p:
			p.pitch_scale = 2.0 ** ((Phrases.midi(note) - Phrases.midi(NOTES[0])) / 12.0)

static func hers(note: StringName, at: Vector3, volume := 0.0) -> void:
	PuzzleSound.note(&"her", note, at, volume + 6.0)

## How long this note of the word is held.
static func held(word: StringName, index: int) -> float:
	return Phrases.lengths(word)[index] * Phrases.beat()

static func mark(note: StringName, size: float, material: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = NoteShape.mesh(note, size)
	n.material_override = material
	return n
