extends Level
# The example level standing in for whichever real one was asked for.

func _enter_tree() -> void:
	level_id = Game.level_id if Game.level_id else &"l1_station"
	super()

## The example is an open slab. Walls all round, so that nothing knocked off it is missed in a fight.
func _ready() -> void:
	for wall: Array in [[Vector3(12.5, 5, 0), Vector3(1, 12, 42)], [Vector3(-12.5, 5, 0), Vector3(1, 12, 42)],
			[Vector3(0, 5, 20.5), Vector3(26, 12, 1)], [Vector3(0, 5, -20.5), Vector3(26, 12, 1)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		body.position = wall[0]
		body.add_child(shape)
		add_child(body)
	super()
