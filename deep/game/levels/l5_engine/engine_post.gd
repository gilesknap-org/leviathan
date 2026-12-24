class_name EnginePost extends Node3D
# Dr Vance's last listening post, on the shoulder of the heart. Nothing to solve. Say any phrase she knew, and the wall answers in light.

@export var chime: EngineChime
@export var flag := &"l5_post"

var _notes: Array[int] = []
var _busy := false

func _ready() -> void:
	chime.struck.connect(_on_struck)

func _on_struck(step: int) -> void:
	if _busy:
		return
	_notes.append(step)
	var word := EngineVoice.heard(_notes)
	if word == "":
		return
	_busy = true
	_notes.clear()
	Game.set_flag(flag)
	var heart: EngineHeart = Game.level.find_child("TheHeart", true, false)
	await get_tree().create_timer(1.6, false).timeout
	heart.hand_at = global_position + Vector3(0, 0.5, 2.0)
	for s: int in EngineVoice.phrase(word):
		chime.answer(s, -9.0)
		heart.hand = 0.8
		create_tween().tween_property(heart, "hand", 0.0, 1.8)
		await get_tree().create_timer(0.95, false).timeout
	_busy = false
