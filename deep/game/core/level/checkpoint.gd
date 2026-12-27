class_name Checkpoint extends TriggerVolume
# Saves the game the first time it is reached. The player returns to a child Marker3D, or here.

signal reached

@export var needs_flag := &""
## Tops health up to this on arrival.
@export var restore_health := 0.0

var used := false
var _again := 0.0
var _told := false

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

func _physics_process(delta: float) -> void:
	_again -= delta
	# Used up long ago, it still is where a fall leads back to
	if used and Game.looking and has_player() and Game.level.player.alive:
		Game.checkpoint_id = save_key()
	# Wait out a fight that spilled in here.
	if used or _again > 0.0 or not has_player() or Game.in_combat():
		return
	var level := Game.level as Level
	if level and level.player and not level.player.alive:
		return
	if needs_flag and not Game.flag(needs_flag):
		return
	activate()

func activate() -> void:
	var level := Game.level as Level
	# A scene cut short by leaving still runs to its end in the level left behind. That must not write over the save.
	if Coop.guest or level and level.process_mode == PROCESS_MODE_DISABLED:
		return
	used = true
	for player in Coop.players():
		player.top_up(restore_health)
	Game.checkpoint_id = save_key()
	if Game.save():
		Sfx.play(&"checkpoint")
		Game.checkpoint_reached.emit()
	else:
		used = false
		_again = 15.0
	if not _told:
		_told = true
		reached.emit()
