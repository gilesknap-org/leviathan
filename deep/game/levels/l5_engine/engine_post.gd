class_name EnginePost extends Node3D
# Dr Vance's last listening post, on the shoulder of the heart. Nothing to solve. Say any word she knew, and the wall answers in light.
# The cards stand here with their notes on them, for anyone who has forgotten or never heard.

@export var chime: EngineChime
@export var flag := &"l5_post"
## Where the cards stand, x y z in this node's own space.
@export var cards: Array = []

var _run: Array[StringName] = []
var _busy := false

func _ready() -> void:
	chime.struck.connect(_on_struck)
	for i in EngineVoice.WORDS.size() if cards.size() >= 3 else 0:
		var card := EngineCard.make(EngineVoice.WORDS[i], true)
		add_child(card)
		card.position = Vector3(cards[0], cards[1], cards[2]) + Vector3((i - 1.5) * 0.36, 0.0, absf(i - 1.5) * 0.05)
		card.rotation = Vector3(-0.16, (1.5 - i) * 0.12, [0.03, -0.02, 0.03, -0.04][i])

func _on_struck(note: StringName) -> void:
	if _busy:
		return
	_run.append(note)
	var word := Phrases.recognise(_run, EngineVoice.WORDS)
	if word == &"":
		return
	_busy = true
	_run.clear()
	Game.set_flag(flag)
	var heart: EngineHeart = Game.level.find_child("TheHeart", true, false)
	await get_tree().create_timer(1.6, false).timeout
	heart.hand_at = global_position + Vector3(0, 0.5, 2.0)
	var notes := Phrases.notes(word)
	for i in notes.size():
		chime.answer(notes[i], -7.0)
		heart.hand = 0.8
		create_tween().tween_property(heart, "hand", 0.0, 1.8)
		await get_tree().create_timer(EngineVoice.held(word, i), false).timeout
	_busy = false
