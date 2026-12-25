class_name EngineCard extends Node3D
# One of Dr Vance's cards: the word, and under it its notes, each in its shape and at its height.

var word := &""
## The marks can wait: they are there to be remembered first.
var ink := StandardMaterial3D.new()

static func make(what: StringName, marks_shown: bool) -> EngineCard:
	var card := EngineCard.new()
	card.word = what
	card.ink.albedo_color = Color("2a2018", 0.9 if marks_shown else 0.0)
	return card

func _ready() -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("d8caa4")
	paper.roughness = 0.9
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.33, 0.44, 0.006)
	Build.part(self, sheet, paper, Vector3.ZERO)
	var title := Label3D.new()
	title.text = Phrases.text(word)
	title.font = load("res://ui/fonts/Aileron-SemiBold.otf")
	title.font_size = 64
	title.pixel_size = 0.0011
	title.modulate = Color("2a2018")
	title.outline_size = 0
	title.shaded = true
	title.position = Vector3(0, 0.16, 0.005)
	add_child(title)
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var notes := Phrases.notes(word)
	for k in notes.size():
		var mark := EngineVoice.mark(notes[k], 0.066, ink)
		add_child(mark)
		mark.position = Vector3((k - (notes.size() - 1) * 0.5) * 0.088, -0.155 + Phrases.height(notes[k]) * 0.215, 0.006)
