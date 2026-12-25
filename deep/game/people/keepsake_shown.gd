class_name KeepsakeShown extends Node3D
# A keepsake where it belongs, for looking at. Origin where it stands or hangs.

@export var thing := &"kite"

func _ready() -> void:
	add_child(KeepsakeModels.make(thing))
