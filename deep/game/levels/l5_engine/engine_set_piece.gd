class_name EngineSetPiece extends Node3D
# A model from models/setpieces that may not have arrived yet. Until it has, the named meshes of this level stand in for it.

## Name of the .glb, without ending.
@export var model := ""
## Meshes under Geo that it replaces.
@export var stands_in: PackedStringArray = PackedStringArray()

var real: Node3D

func _ready() -> void:
	var path := "res://models/setpieces/%s.glb" % model
	if not ResourceLoader.exists(path):
		return
	real = (load(path) as PackedScene).instantiate()
	add_child(real)
	for id in stands_in:
		var own := Game.level.find_child(id, true, false) as Node3D
		if own:
			own.hide()

## Plays a clip if the model has it.
func play(clip: StringName, speed := 1.0) -> bool:
	if not real:
		return false
	for player: AnimationPlayer in real.find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(clip):
			player.play(clip, 0.3, speed)
			return true
	return false
