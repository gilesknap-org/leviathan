class_name EngineRungs extends StaticBody3D
# The steel strip a ladder of the rig is bolted to. Whoever climbs leans into the rungs; with nothing behind them they lean through and drop off half way up.
# Stands at the foot, a hand's breadth behind the ladder, and faces as the ladder does.

@export var size := Vector3(0.72, 8.9, 0.06)

func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"metal")
	add_to_group(&"nav_ignore")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)
	Build.part(self, Build.block(size, 0.01), Build.paint("4a5055", 0.75, 0.5), Vector3(0, size.y * 0.5, 0))
