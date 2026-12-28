class_name EngineWords extends Node3D
# What is said to her while she is still. Dr Vance's cards stand under the irons, and a yellow lamp comes on: HELLO, HERE, PLEASE, GO.
# No clock, no wrong notes. A card shows its word; after a while its notes; after a while longer the next iron glimmers.
# She answers each a little more: one note, then some, then all of it, then her own beat (which is the level's business).
# With two it is said together: no two notes of a word by the same hand.

## It is time for this one of the four.
signal turned(which: int)
signal spoken(word: StringName)
signal finished

const ORDER := EngineVoice.WORDS
## How many of the phrase's last notes come back, how loud, and how long she takes to find them.
const REPLY := {hello = [1, -16.0, 4.0], here = [2, -11.0, 3.2], please = [9, -7.0, 2.6], go = [9, -2.0, 2.2]}
const SHOW_NOTES := 9.0
const SHOW_NEXT := 22.0

@export var chime: EngineChime

var at := -1
var busy := false
var _run: Array[StringName] = []
var _still := 0.0
var _missed := 0
## With two: who struck last.
var _by := -1
var _cards: Array[EngineCard] = []
var _lamp: OmniLight3D

func _ready() -> void:
	visible = Game.level != null and Game.level.get(&"viewing") == true
	chime.enabled = false
	chime.struck.connect(_on_struck)
	for i in ORDER.size():
		var card := EngineCard.make(ORDER[i], false)
		add_child(card)
		card.position = Vector3((i - 1.5) * 0.36, 0.0, 0.0)
		card.rotation.z = [0.05, -0.03, 0.04, -0.06][i]
		_cards.append(card)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffd24a")
	_lamp.omni_range = 5.5
	_lamp.light_energy = 0.0
	_lamp.position = Vector3(-0.5, 1.1, 0.5)
	add_child(_lamp)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color("ffd24a")
	bulb.emission_enabled = true
	bulb.emission = Color("ffc83a")
	bulb.emission_energy_multiplier = 3.0
	Build.part(self, Build.ball(Vector3.ONE * 0.09, 12), bulb, Vector3(-0.85, 1.20, -0.3))

func begin(from := 0) -> void:
	show()
	chime.enabled = true
	create_tween().tween_property(_lamp, "light_energy", 1.5, 3.0)
	for i in from:
		_cards[i].ink.albedo_color.a = 0.9
	_turn(from)

func in_two() -> bool:
	return Coop.together() and Coop.paired

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"said" and value is int and value >= 0 and value < ORDER.size():
		at = value
		_said(ORDER[value])
	elif what == &"turn" and value is int and value >= 0 and value < ORDER.size():
		_turn(value)
		turned.emit(value)
	elif what == &"done":
		_done()

## Host: how far they are, for somebody who comes in the middle of it.
func now() -> Array:
	return [at, _run.map(func(n: StringName) -> String: return n), _by, busy]

## Guest: the same. While she answers, the next word is the host's to call.
func carry_on(from: Array) -> void:
	if from.size() != 4 or not from[0] is int or not from[1] is Array or not from[2] is int or not from[3] is bool or from[0] < 0 or from[0] >= ORDER.size():
		return
	begin(from[0])
	for n: Variant in from[1]:
		if n is String:
			_run.append(StringName(n))
	_by = from[2]
	busy = from[3]
	if busy:
		_cards[at].ink.albedo_color.a = 0.9

func _turn(to: int) -> void:
	at = to
	busy = false
	_run.clear()
	_by = -1
	_still = 0.0
	_missed = 0
	chime.hint(&"")
	for i in _cards.size():
		var up := i == at
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(_cards[i], "position", Vector3((i - 1.5) * 0.36, 0.05 if up else 0.0, 0.10 if up else 0.0), 0.8)

func _on_struck(note: StringName) -> void:
	if busy or at < 0:
		return
	_still = minf(_still, SHOW_NEXT - 6.0)
	if in_two() and chime.by == _by:
		_run.clear()                             # the same hand twice: the word begins again with this note
	_by = chime.by
	_run.append(note)
	chime.hint(&"")
	if Phrases.recognise(_run, [ORDER[at]] as Array[StringName]):
		if not Coop.guest:
			Coop.tell(self, &"said", at)
	elif _run.size() % Phrases.notes(ORDER[at]).size() == 0:
		_missed += 1
		if _missed >= 2:
			_still = maxf(_still, SHOW_NOTES)

func _said(word: StringName) -> void:
	busy = true
	chime.hint(&"")
	create_tween().tween_property(_cards[at].ink, "albedo_color:a", 0.9, 0.8)
	spoken.emit(word)
	var reply: Array = REPLY[word]
	await get_tree().create_timer(reply[2], false).timeout
	var heart: EngineHeart = Game.level.find_child("TheHeart", true, false)
	var notes := Phrases.notes(word)
	for i in range(maxi(notes.size() - int(reply[0]), 0), notes.size()):
		chime.answer(notes[i], reply[1])
		heart.stir(0.10 + 0.10 * at)
		await get_tree().create_timer(EngineVoice.held(word, i), false).timeout
	await get_tree().create_timer(1.4, false).timeout
	# One machine says when it goes on: a guest may have come in the middle of the answer
	if at + 1 < ORDER.size():
		Coop.tell(self, &"turn", at + 1)
	else:
		Coop.tell(self, &"done")

func _done() -> void:
	busy = false
	at = -1
	chime.enabled = false
	create_tween().tween_property(_lamp, "light_energy", 0.0, 6.0)
	finished.emit()

func _process(delta: float) -> void:
	if at < 0 or busy:
		return
	_still += delta
	if _still > SHOW_NOTES:
		_cards[at].ink.albedo_color.a = move_toward(_cards[at].ink.albedo_color.a, 0.9, delta * 0.5)
	if _still > SHOW_NEXT:
		# With two the iron glimmers only for the one whose turn it is
		chime.hint(_next() if not in_two() or _by != int(Coop.guest) else &"")

## The note after those already right.
func _next() -> StringName:
	return Phrases.notes(ORDER[at])[Phrases.progress(_run, ORDER[at])]
