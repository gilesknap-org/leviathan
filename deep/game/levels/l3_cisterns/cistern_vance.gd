class_name CisternVance extends Node3D
# Dr Vance at the wall. Her own model once the character artist has made it; until then the kit's stand-in, same origin and wall plane.

const HERSELF := "res://models/people/vance.glb"
const STAND_IN := "res://world/kit/vance_body.res"

func _ready() -> void:
	if ResourceLoader.exists(HERSELF):
		var her := (load(HERSELF) as PackedScene).instantiate()
		add_child(her)
		for player: AnimationPlayer in her.find_children("*", "AnimationPlayer", true, false):
			if player.get_animation_list():
				player.play(player.get_animation_list()[0])
	else:
		var figure := MeshInstance3D.new()
		figure.mesh = load(STAND_IN)
		add_child(figure)
