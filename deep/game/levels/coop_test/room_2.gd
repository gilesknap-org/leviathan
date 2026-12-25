extends "res://levels/coop_test/room.gd"
# The Labelled Room: the one who needs the answer has to ask the right question first.

var set_: ValveSet
var ways_in: Array[Mover] = []
var ways_out: Array[Mover] = []

func _build() -> void:
	CoopKit.hall(self, Vector3(-7, 0, 0), Vector3(7, 3.6, -18))
	CoopKit.end_wall(self, Vector3(-7, 0, 0), Vector3(7, 3.6, 0), 0.4, -2.2, 2.2, 0, 3.0)
	# Two halves with thick glass between: you can wave, and that is all.
	for x: float in [-1.0, 1.0]:
		var lo := minf(0.0, x * 7.0)
		CoopKit.end_wall(self, Vector3(lo, 0, 0), Vector3(lo + 7, 3.6, 0), -3.5, x * 3.5 - 1.0, x * 3.5 + 1.0, 0, 2.6)
		CoopKit.end_wall(self, Vector3(lo, 0, 0), Vector3(lo + 7, 3.6, 0), -14.6, x * 4.8 - 0.9, x * 4.8 + 0.9, 0, 2.6)
		var side := "A" if x < 0 else "B"
		ways_in.append(mover("In" + side, Vector3(x * 3.5, 1.3, -3.7), Vector3(2.0, 2.6, 0.2), Vector3(0, 2.5, 0), 0.7))
		ways_out.append(mover("Out" + side, Vector3(x * 4.8, 1.3, -14.8), Vector3(1.8, 2.6, 0.2), Vector3(0, 2.5, 0), 1.0))
		ways_in[-1].keeps = false
	var glass := slab(Vector3(-0.1, 0, -3.9), Vector3(0.1, 3.6, -14.6))
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.6, 0.8, 0.8, 0.14)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.1
	(glass.get_child(1) as MeshInstance3D).material_override = clear
	set_ = ValveSet.new()
	set_.name = "Valves"
	set_.length = 10.7
	set_.position.z = -3.9
	add_child(set_)
	set_.solved.connect(func() -> void:
		for way in ways_out + ways_in:
			way.open())
	for z: float in [-1.8, -9.0, -16.4]:
		for x: float in [-3.6, 3.6]:
			lamp(Vector3(x, 3.0, z), 8.0, 1.5)
	finish(Vector3(-7, 0, 0), Vector3(7, 3.6, 0), -18, 0)

func _half(sign_: float) -> bool:
	for p in Pair.players():
		var at := to_local(p.global_position)
		if at.z < -4.2 and at.z > -14.6 and at.x * sign_ > 0.1 and absf(at.x) < 7.2 and absf(at.y) < 4.0:
			return true
	return false

func _physics_process(_delta: float) -> void:
	if Coop.host:
		var both := _half(-1.0) and _half(1.0)
		for way in ways_in:
			way.wanted = set_.done or not both
		set_.sealed = both and not set_.done and ways_in.all(func(w: Mover) -> bool: return w.t <= 0.0)
