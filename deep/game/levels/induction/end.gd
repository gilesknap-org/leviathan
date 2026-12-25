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
	for x: float in [-3.6, 3.6]:
		lamp(Vector3(x, 4.6, -4), 10.0, 1.4)
		lamp(Vector3(x, 4.6, -10), 10.0, 1.4)
	CoopKit.lamp(self, Vector3(0, 3.8, -15.2), "ffe2b0", 9.0, 2.4)
