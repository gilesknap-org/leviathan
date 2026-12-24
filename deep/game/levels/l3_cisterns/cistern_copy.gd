class_name CisternCopy extends Interactable
# One of Vance's reels: what came back at a listening post. Hearing it counts as having been there.

@export var word := "hello"

var _busy := false

func can_use(who: Player) -> bool:
	return not _busy and super(who)

func _use(_player: Player) -> void:
	_busy = true
	Sfx.play(&"switch", global_position)
	await get_tree().create_timer(0.5, false).timeout
	Sfx.play(StringName("phrase_" + word), global_position, 2.0)
	Game.set_flag(StringName("phrase_" + word))
	await get_tree().create_timer(5.0, false).timeout
	_busy = false
