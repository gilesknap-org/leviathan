extends "res://levels/coop_test/room.gd"
# Hold Me Up: everything I can move is under your feet.

var ears := {}
var tissue := {}

func _build() -> void:
	for x: float in [-8.4, 8.0]:
		slab(Vector3(x, -7, 0), Vector3(x + 0.4, 8, -52))
	slab(Vector3(-8.4, 8, 0), Vector3(8.4, 8.4, -52), "3b2a30")
	CoopKit.end_wall(self, Vector3(-8, 0, 0), Vector3(8, 8, 0), 0.4, -2.2, 2.2, 0, 3.4)
	slab(Vector3(-8, -0.4, 0), Vector3(8, 0, -3), "5a3f48")
	# Two long arms from the landing, A's to the left with an ear round a corner, B's to the right with the bridge.
	slab(Vector3(-8, -0.4, -3), Vector3(-2, 0, -17), "5a3f48")
	slab(Vector3(2, -0.4, -3), Vector3(8, 0, -17), "5a3f48")
	slab(Vector3(-2.2, 0, -3), Vector3(2.2, 8, -17), "5b2f3a")
	slab(Vector3(-5.6, 0, -13.2), Vector3(-2.2, 4, -13.6), "5b2f3a")
	ears.e1 = ear("Ear1", "high", Vector3(-2.7, 1.4, -15.4), -90)
	tissue.b_bridge = _tissue("BridgeB", "bridge", Vector3(5, 0, -17), 12.0)
	slab(Vector3(1.0, -7, -29), Vector3(8, 0, -33.5), "5a3f48")
	ears.e2 = ear("Ear2", "low", Vector3(7.5, 1.4, -32), -90)
	tissue.a_lid = _tissue("LidA", "lid", Vector3(-5, 0, -17), 12.0)
	slab(Vector3(-8, -7, -29), Vector3(-0.6, 0, -33.5), "5a3f48")
	# The crossed pair: the tools are in the wrong hands, and here the paths all but touch.
	ears.e3 = ear("Ear3", "low", Vector3(-7.5, 1.4, -32), 90)
	tissue.b_lid = _tissue("LidB", "lid", Vector3(5, 0, -33.5), 11.0)
	slab(Vector3(2, -7, -44.5), Vector3(8, 0, -49), "5a3f48")
	ears.e4 = ear("Ear4", "high", Vector3(7.5, 1.4, -47), -90)
	tissue.a_bridge = _tissue("BridgeA", "bridge", Vector3(-5, 0, -33.5), 11.0)
	slab(Vector3(-8, -7, -44.5), Vector3(2, 0, -49), "5a3f48")
	tissue.b_bridge.ears = [ears.e1] as Array[Ear]
	tissue.a_lid.ears = [ears.e2] as Array[Ear]
	tissue.b_lid.ears = [ears.e3] as Array[Ear]
	tissue.a_bridge.ears = [ears.e4] as Array[Ear]
	for z: float in [-4.0, -14.0, -23.0, -31.0, -39.0, -46.0]:
		for x: float in [-5.0, 5.0]:
			CoopKit.lamp(self, Vector3(x, 5.5, z), "ffc8b8", 11.0, 1.3)
	var bath := Build.paint("b9c93a", 0.0, 0.2, 0.6)
	Build.part(self, Build.block(Vector3(16, 0.05, 49), 0.01), bath, Vector3(0, -4, -24.5))
	var c := catcher(Vector3(0, -3.9, -24.5), Vector3(16, 2.5, 49), [Vector3(-5, 0, -15), Vector3(5, 0, -15), Vector3(-5, 0, -31), Vector3(5, 0, -31), Vector3(5, 0, -47), Vector3(-5, 0, -47)])
	c.sound = &"acid_splash"
	finish(Vector3(-8, 0, 0), Vector3(8, 8, 0), -49, 0)

func _tissue(id: String, kind: String, at: Vector3, span: float) -> TissuePiece:
	var t := TissuePiece.new()
	t.name = id
	t.kind = kind
	t.span = span
	t.width = 2.4
	t.position = at
	add_child(t)
	return t
