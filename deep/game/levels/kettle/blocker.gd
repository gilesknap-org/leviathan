class_name Blocker extends StaticBody3D
# An unseen wall, for a curtain nobody should open yet.

@export var size := Vector3.ONE

func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	add_child(shape)
