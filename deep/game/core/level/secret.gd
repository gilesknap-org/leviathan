class_name Secret extends TriggerVolume
# A hidden place. Counted when found; Level.secrets() gives the tally.

signal discovered

@export var title := "Hidden place"

var found := false

func _ready() -> void:
	add_to_group(&"secret")
	add_to_group(&"persistent")

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if found else null

func load_state(_value: Variant) -> void:
	found = true

func _entered(_player: Player) -> void:
	if found:
		return
	found = true
	Sfx.play(&"secret")
	var level := Game.level as Level
	var tally := level.secrets() if level else Vector2i(1, 1)
	Game.secret_found.emit(title, tally.x, tally.y)
	discovered.emit()
