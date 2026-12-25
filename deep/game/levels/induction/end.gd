extends "res://levels/coop_test/room.gd"
# The passing-out hall: two pairs of painted feet in front of a camera. Both stand on them, and that is that.

const MARKS := [Vector3(-0.8, 0, -13.0), Vector3(0.8, 0, -13.0)]
var photo: InductionPhoto

func _build() -> void:
	CoopKit.hall(self, Vector3(-7, 0, 0), Vector3(7, 5.6, -18))
	CoopKit.end_wall(self, Vector3(-7, 0, 0), Vector3(7, 5.6, 0), 0.4, -2.2, 2.2, 0, 3.0)
	slab(Vector3(-7, 0, -18), Vector3(7, 5.6, -18.4))
	photo = InductionPhoto.new()
	photo.name = "Photo"
	for spot: Vector3 in MARKS:
		photo.marks.append(spot)
	add_child(photo)
	photo.done.connect(func() -> void: (Game.level as Level).finish())
	lamp(Vector3(0, 4.8, -4), 12.0, 1.6)
	lamp(Vector3(0, 4.4, -12), 11.0, 2.2)
