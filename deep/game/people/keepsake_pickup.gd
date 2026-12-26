class_name KeepsakePickup extends Interactable
# Something to bring back for the Kettle, hidden in a level like a secret. Sets keep_<thing>.
# Place it with `thing` set; the model comes by itself. Taken once in a game.

signal taken

@export_enum("record", "darts", "sourdough", "wool", "dominoes", "stamp", "kite", "photo") var thing := "record"
@export var direct_on_take := &""

func _ready() -> void:
	super()
	if People.kept(StringName(thing)):
		queue_free()
		return
	if Coop.guest:
		Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void:
			if id == StringName("keep_" + thing):
				# The host's copy has been taken
				Sfx.play(&"secret", null, -7.0)
				taken.emit()
				queue_free())
	verb = "Take " + String(People.KEEPSAKES[StringName(thing)]).to_lower().replace("kit's", "Kit's")
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		add_child(KeepsakeModels.make(StringName(thing)))

func use_point() -> Vector3:
	return _point.global_position if _point else global_position + Vector3.UP * 0.1

func _use(_player: Player) -> void:
	Game.set_flag("keep_" + thing)
	Sfx.play(&"pickup_key", global_position)
	Sfx.play(&"secret", null, -7.0)
	Settings.rumble(0.2, 0.0, 0.06)
	Game.item_taken.emit(&"amber", "%s, for the Kettle" % People.KEEPSAKES[StringName(thing)])
	if direct_on_take:
		Story.direct(direct_on_take)
	taken.emit()
	queue_free()
