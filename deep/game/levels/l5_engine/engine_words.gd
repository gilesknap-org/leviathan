class_name EngineWords extends Node3D
# What is said to her while she is still. Dr Vance's cards lean on the iron under a yellow lamp: HELLO, HERE, PLEASE, GO.
# No clock, no wrong notes. A card shows its word; after a while its notes; after a while longer the next iron glimmers.
# She answers each a little more: one note, then some, then all of it, then her own beat (which is the level's business).

signal spoken(word: String)
signal finished

const ORDER: Array[String] = ["hello", "here", "please", "go"]
## How many of the phrase's last notes come back, how loud, and how long she takes to find them.
const REPLY := {hello = [1, -16.0, 4.0], here = [2, -11.0, 3.2], please = [9, -7.0, 2.6], go = [9, -2.0, 2.2]}
const SHOW_NOTES := 9.0
const SHOW_NEXT := 22.0

@export var chime: EngineChime

var at := -1
var busy := false
var _notes: Array[int] = []
var _still := 0.0
var _missed := 0
var _cards: Array[Node3D] = []
var _inks: Array[StandardMaterial3D] = []
var _lamp: OmniLight3D

func _ready() -> void:
	visible = Game.level != null and bool(Game.level.get(&"viewing"))
	chime.enabled = false
	chime.struck.connect(_on_struck)
	for i in ORDER.size():
		_cards.append(_card(i))
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffd24a")
	_lamp.omni_range = 5.5
	_lamp.light_energy = 0.0
	_lamp.position = Vector3(0.0, 0.62, 0.34)
	add_child(_lamp)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color("ffd24a")
	bulb.emission_enabled = true
	bulb.emission = Color("ffc83a")
	bulb.emission_energy_multiplier = 3.0
	Build.part(self, Build.ball(Vector3.ONE * 0.09, 12), bulb, Vector3(0, 0.62, 0.12))

func _card(i: int) -> Node3D:
	var card := Node3D.new()
	add_child(card)
	card.position = Vector3((i - 1.5) * 0.36, 0.0, 0.0)
	card.rotation.z = [0.05, -0.03, 0.04, -0.06][i]
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("d8caa4")
	paper.roughness = 0.9
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.33, 0.44, 0.006)
	Build.part(card, sheet, paper, Vector3.ZERO)
	var word := Label3D.new()
	word.text = EngineVoice.WORDS[ORDER[i]]
	word.font = load("res://ui/fonts/Aileron-SemiBold.otf")
	word.font_size = 64
	word.pixel_size = 0.0011
	word.modulate = Color("2a2018")
	word.outline_size = 0
	word.shaded = true
	word.position = Vector3(0, 0.16, 0.005)
	card.add_child(word)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("2a2018", 0.0)
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_inks.append(ink)
	var phrase := EngineVoice.phrase(ORDER[i])
	for k in phrase.size():
		var mark := EngineVoice.mark(phrase[k], 0.060, ink)
		card.add_child(mark)
		mark.position = Vector3((k - (phrase.size() - 1) * 0.5) * 0.085, -0.15 + phrase[k] * 0.034, 0.006)
	return card

func begin() -> void:
	show()
	chime.enabled = true
	create_tween().tween_property(_lamp, "light_energy", 1.5, 3.0)
	_turn(0)

func _turn(to: int) -> void:
	at = to
	_notes.clear()
	_still = 0.0
	_missed = 0
	chime.hint(-1)
	for i in _cards.size():
		var up := i == at
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(_cards[i], "position", Vector3((i - 1.5) * 0.36, 0.05 if up else 0.0, 0.10 if up else 0.0), 0.8)

func _on_struck(step: int) -> void:
	if busy or at < 0:
		return
	_still = minf(_still, SHOW_NEXT - 6.0)
	_notes.append(step)
	var want := EngineVoice.phrase(ORDER[at])
	if _notes.size() >= want.size() and Array(_notes.slice(-want.size())) == want:
		_said(ORDER[at])
	elif _notes.size() % want.size() == 0:
		_missed += 1
		if _missed >= 2:
			_still = maxf(_still, SHOW_NOTES)

func _said(word: String) -> void:
	busy = true
	chime.hint(-1)
	create_tween().tween_property(_inks[at], "albedo_color:a", 0.9, 0.8)
	spoken.emit(word)
	var reply: Array = REPLY[word]
	await get_tree().create_timer(reply[2], false).timeout
	var heart: EngineHeart = Game.level.find_child("TheHeart", true, false)
	for step: int in EngineVoice.phrase(word).slice(-int(reply[0])):
		chime.answer(step, reply[1])
		heart.stir(0.10 + 0.10 * at)
		await get_tree().create_timer(0.95, false).timeout
	await get_tree().create_timer(1.4, false).timeout
	busy = false
	if at + 1 < ORDER.size():
		_turn(at + 1)
	else:
		at = -1
		chime.enabled = false
		create_tween().tween_property(_lamp, "light_energy", 0.0, 6.0)
		finished.emit()

func _process(delta: float) -> void:
	if at < 0 or busy:
		return
	_still += delta
	if _still > SHOW_NOTES:
		_inks[at].albedo_color.a = move_toward(_inks[at].albedo_color.a, 0.9, delta * 0.5)
	if _still > SHOW_NEXT:
		chime.hint(_next())

## How far along the phrase the last notes already are.
func _next() -> int:
	var want := EngineVoice.phrase(ORDER[at])
	for k in range(want.size() - 1, 0, -1):
		if _notes.size() >= k and Array(_notes.slice(-k)) == want.slice(0, k):
			return want[k]
	return want[0]
