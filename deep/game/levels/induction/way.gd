class_name InductionWay extends Node3D
# A passage from one stretch to the next, wide enough for two abreast: straight, or with a turn aside and back, so that
# nobody sees a room before they are in it. Runs along -Z from the last door to the wall of the next room.

const HALF := 2.2
const HIGH := 3.0

var aside := 0.0
var length := 8.0

func _enter_tree() -> void:
	if get_child_count():
		return
	# The room before may be wider than this.
	CoopKit.end_wall(self, Vector3(-3, 0, 0), Vector3(3, 3.4, 0), 0.0, -HALF, HALF, 0, HIGH)
	var end := -length + 0.4
	if aside == 0.0:
		CoopKit.hall(self, Vector3(-HALF, 0, 0), Vector3(HALF, HIGH, end))
		_lamp(Vector3(0, HIGH - 0.4, end * 0.5))
		return
	# Down, across, and down again.
	var turn := -(length - HALF * 2.0) * 0.5
	var back := turn - HALF * 2.0
	var lo := minf(0.0, aside) - HALF
	var hi := maxf(0.0, aside) + HALF
	CoopKit.hall(self, Vector3(-HALF, 0, 0), Vector3(HALF, HIGH, turn))
	CoopKit.hall(self, Vector3(lo, 0, turn), Vector3(hi, HIGH, back))
	CoopKit.hall(self, Vector3(aside - HALF, 0, back), Vector3(aside + HALF, HIGH, end))
	CoopKit.end_wall(self, Vector3(lo, 0, 0), Vector3(hi, HIGH, 0), turn + 0.4, -HALF - 0.4, HALF + 0.4, 0, HIGH)
	CoopKit.end_wall(self, Vector3(lo, 0, 0), Vector3(hi, HIGH, 0), back, aside - HALF - 0.4, aside + HALF + 0.4, 0, HIGH)
	_lamp(Vector3(0, HIGH - 0.4, turn - HALF))
	_lamp(Vector3(aside, HIGH - 0.4, turn - HALF))

func _lamp(at: Vector3) -> void:
	CoopKit.lamp(self, at, "ffd9a0", 8.0, 1.2)

## Points to walk through, in this node's space.
func path() -> Array[Vector3]:
	if aside == 0.0:
		return [Vector3(0, 0, -length * 0.5)]
	var middle := -length * 0.5
	return [Vector3(0, 0, middle), Vector3(aside, 0, middle)]
