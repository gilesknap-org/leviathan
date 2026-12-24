class_name Checkpoint extends TriggerVolume
# Saves the game the first time it is reached. The player returns to a child Marker3D, or here.

signal reached

@export var needs_flag := &""
## Tops health up to this on arrival.
@export var restore_health := 0.0

var used := false

func _ready() -> void:
	add_to_group(&"checkpoint")
	add_to_group(&"persistent")

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if used else null

func load_state(_value: Variant) -> void:
	used = true

func spawn_transform() -> Transform3D:
	for child in get_children():
		if child is Marker3D:
			return child.global_transform
	return global_transform

func _physics_process(_delta: float) -> void:
	# Wait out a fight that spilled in here.
	if used or not has_player() or Game.in_combat():
		return
	var level := Game.level as Level
	if level and level.player and not level.player.alive:
		return
	if needs_flag and not Game.flag(needs_flag):
		return
	activate()

func activate() -> void:
	used = true
	var level := Game.level as Level
	if level and level.player and level.player.alive:
		if level.player.health < restore_health:
			level.player.health = restore_health
			level.player.health_changed.emit(restore_health)
		Game.loadout.health = level.player.health
	Game.checkpoint_id = save_key()
	Game.save()
	Sfx.play(&"checkpoint")
	Game.checkpoint_reached.emit()
	reached.emit()
