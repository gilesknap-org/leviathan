extends Node3D
# Walls and ceilings here are thin, and climbing a ledge can pull you through them. So all that is not a room is solid.

const MARGIN := 0.1
const LOW := -1.0
const HIGH := 6.0
## Floors seen from above: x and z. The same numbers as in layout.py.
const ROOMS: Array[Rect2] = [
	Rect2(0, 0, 14, 10),  # hall and snug
	Rect2(0.4, -3.6, 6.6, 3.6),  # kitchen
	Rect2(7.1, -2.2, 2, 2.2),  # boiler
	Rect2(10, -8, 2, 8),  # staff corridor
	Rect2(-7, 6, 7, 1.4),  # bunks and their two alcoves
	Rect2(-6.6, 7.4, 2.1, 1.1),
	Rect2(-3.9, 7.4, 2.1, 1.1),
	Rect2(-2.6, 1.3, 2.6, 2.6),  # radio cupboard
	Rect2(0.8, 10, 4.4, 4.7),  # landing
	Rect2(-13.5, 5.0, 6.5, 3.4),  # the cable car and the boards before it
]

func _ready() -> void:
	var xs: Array[float] = [-10.0, 17.0]
	var zs: Array[float] = [-11.0, 18.0]
	for room in ROOMS:
		var r := room.grow(MARGIN)
		xs.append_array([r.position.x, r.end.x])
		zs.append_array([r.position.y, r.end.y])
	xs.sort()
	zs.sort()
	for k in zs.size() - 1:
		var from := xs[0]
		for i in xs.size() - 1:
			var middle := Vector2((xs[i] + xs[i + 1]) / 2.0, (zs[k] + zs[k + 1]) / 2.0)
			if ROOMS.any(func(room: Rect2) -> bool: return room.grow(MARGIN).has_point(middle)):
				_solid(Vector3(from, LOW, zs[k]), Vector3(xs[i], HIGH, zs[k + 1]))
				from = xs[i + 1]
		_solid(Vector3(from, LOW, zs[k]), Vector3(xs[-1], HIGH, zs[k + 1]))
	# Above the ceilings, which are lower in the bunks and the cupboard.
	_solid(Vector3(-8, 3.16, -9), Vector3(15, HIGH, 16))
	_solid(Vector3(-8, 2.66, -9), Vector3(-0.15, 3.2, 16))

func _solid(from: Vector3, to: Vector3) -> void:
	var size := to - from
	if minf(size.x, size.z) < 0.01:
		return
	var block := Blocker.new()
	block.size = size
	block.position = (from + to) / 2.0
	add_child(block)
