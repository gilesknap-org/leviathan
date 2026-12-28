class_name EngineProp extends Node3D
# One piece of the baked kit by name, for one that brings a small lamp or is put there without a collision. Not the artist's file in
# res://models/props: the finished game goes without those.

## "props/flashcards", as the artist's file is called
@export var path := ""
@export var glow := Color.BLACK
@export var energy := 1.0
@export var reach := 5.0

func _ready() -> void:
	var model := MeshInstance3D.new()
	model.mesh = load("res://world/kit/%s.res" % path.get_file())
	add_child(model)
	if glow != Color.BLACK:
		var lamp := OmniLight3D.new()
		lamp.light_color = glow
		lamp.light_energy = energy
		lamp.omni_range = reach
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 40.0
		lamp.position.y = 0.1
		model.add_child(lamp)
