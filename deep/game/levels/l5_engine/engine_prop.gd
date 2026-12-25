class_name EngineProp extends Node3D
# One model of res://models by path, for pieces that are not in the baked kit. Its marker `light` becomes a small lamp.

## Without res://models/ and .glb: "props/flashcards"
@export var path := ""
@export var glow := Color.BLACK
@export var energy := 1.0
@export var reach := 5.0

func _ready() -> void:
	var file := "res://models/%s.glb" % path
	if not ResourceLoader.exists(file):
		return
	var model := (load(file) as PackedScene).instantiate() as Node3D
	add_child(model)
	var spot := model.find_child("light", true, false) as Node3D
	if glow != Color.BLACK:
		var lamp := OmniLight3D.new()
		lamp.light_color = glow
		lamp.light_energy = energy
		lamp.omni_range = reach
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 40.0
		(spot if spot else model).add_child(lamp)
		if not spot:
			lamp.position.y = 0.4
