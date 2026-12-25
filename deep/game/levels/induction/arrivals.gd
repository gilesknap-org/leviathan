extends "res://levels/coop_test/room.gd"
# Where the course begins: nothing to solve but a door that wants two.

func _build() -> void:
	# The game saves as the level starts; a checkpoint here would only talk over the title.
	get_node(^"Checkpoint").free()
	CoopKit.hall(self, Vector3(-4, 0, 0.4), Vector3(4, 4.2, -10))
	slab(Vector3(-4, 0, 0.4), Vector3(4, 4.2, 0.8))
	var start := Marker3D.new()
	start.name = "PlayerStart"
	start.position = Vector3(0, 0.05, -2.0)
	add_child(start)
	lamp(Vector3(0, 3.6, -3), 11.0, 1.8)
	finish(Vector3(-4, 0, 0), Vector3(4, 4.2, 0), -10, 0)
