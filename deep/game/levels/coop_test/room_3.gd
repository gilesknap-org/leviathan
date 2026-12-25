extends "res://levels/coop_test/room.gd"
# Live Wire: whoever is plugged in owns the slack, and slack is what kills it.

const WET := -0.6
var sockets: Array[PowerSocket] = []
var shutters: Array[LiveShutter] = []
var gate: Mover
var release: Latch

func _build() -> void:
	slab(Vector3(-6.4, -1.0, 0), Vector3(6.4, WET, -23), "474c50")
	for x: float in [-6.4, 6.0]:
		slab(Vector3(x, WET, 0), Vector3(x + 0.4, 3, -23))
	slab(Vector3(-6.4, 3, 0), Vector3(6.4, 3.4, -23), "3b4044")
	CoopKit.end_wall(self, Vector3(-6, WET, 0), Vector3(6, 3, 0), 0.4, -2.2, 2.2, 0, 3.0)
	# Dry landing, then three lanes: A's way out, B's way out, B's way back.
	slab(Vector3(-6, WET, 0), Vector3(2, 0, -3))
	slab(Vector3(-2.2, WET, -3), Vector3(-1.8, 3, -18.5))
	slab(Vector3(1.8, WET, -5.5), Vector3(2.2, 3, -14))
	# Bars: a line goes through, a person does not.
	slab(Vector3(1.8, WET, 0), Vector3(2.2, 0.5, -5.5))
	slab(Vector3(1.8, 2.4, 0), Vector3(2.2, 3, -5.5))
	for i in 11:
		CoopKit.bar(self, Vector3(1.96, 0.5, -i * 0.55 - 0.03), Vector3(2.04, 2.4, -i * 0.55 + 0.03))
	slab(Vector3(2.2, WET, -3), Vector3(6, 0, -6))
	slab(Vector3(2.2, WET, 0), Vector3(6, 3, -2.6))
	ramp(Vector3(4.1, WET, -7.6), Vector3(4.1, 0, -6), 3.8)
	CoopKit.end_wall(self, Vector3(-2, WET, 0), Vector3(6, 3, 0), -18.5, 0.2, 2.6, WET, 2.7)
	sockets.append(_socket("Socket1", Vector3(-0.9, 1.3, -0.12), 180.0))
	CoopKit.slab(self, Vector3(-0.98, 0, -0.1), Vector3(-0.82, 1.1, 0), "4a5055", false)
	sockets.append(_socket("Socket2", Vector3(5.86, 1.3, -4.4), -90.0))
	shutters.append(_shutter("Shutter1", Vector3(0, 0.75, -7.5), 3.6, -1))
	shutters.append(_shutter("Shutter2", Vector3(0, 0.75, -12.5), 3.6, -1))
	shutters.append(_shutter("Shutter3", Vector3(-4, 0.75, -7.5), 3.6, -1))
	shutters.append(_shutter("Shutter4", Vector3(-4, 0.75, -12.5), 3.6, -1))
	gate = mover("Gate", Vector3(1.4, 0.75, -18.7), Vector3(2.4, 2.7, 0.2), Vector3(0, 2.6, 0))
	release = latch("Release", Vector3(-1.2, 0.9, -18.95), 180.0)
	release.thrown.connect(func() -> void: gate.open())
	var water := WaterVolume.new()
	water.name = "Water"
	water.size = Vector3(12, 0.45, 23)
	water.position = Vector3(0, -0.15, -11.5)
	water.add_to_group(&"live_water")
	add_child(water)
	var sheet := StandardMaterial3D.new()
	sheet.albedo_color = Color(0.1, 0.24, 0.27, 0.75)
	sheet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet.roughness = 0.05
	Build.part(self, Build.block(Vector3(12, 0.03, 23), 0.01), sheet, Vector3(0, -0.16, -11.5))
	for z: float in [-1.5, -10.0, -16.5]:
		for x: float in [-4.0, 0.0, 4.0]:
			lamp(Vector3(x, 2.6, z), 6.0, 0.9)
	finish(Vector3(-6, WET, 0), Vector3(6, 3, 0), -23, WET)

func _socket(id: String, at: Vector3, turn: float) -> PowerSocket:
	var s := PowerSocket.new()
	s.name = id
	s.position = at
	s.rotation_degrees.y = turn
	add_child(s)
	return s

func _shutter(id: String, at: Vector3, wide: float, side: int) -> LiveShutter:
	var s := LiveShutter.new()
	s.name = id
	s.position = at
	s.size = Vector3(wide, 2.7, 0.18)
	s.crank_side = side
	add_child(s)
	return s
