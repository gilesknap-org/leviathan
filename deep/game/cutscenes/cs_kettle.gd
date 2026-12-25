extends Staging
# Somebody knocks at the Kettle. A ladle answers, then the door, then Mr Lamb with the long form.
# The landing is cold and lies at +Z of the door (z = 10.1); the warm room is at -Z.

const DOOR := Vector3(3.0, 0, 10.1)
## The hatch's height above the floor.
const HATCH := 1.62

var _ladle: Node3D
var _form: LongForm

func _direct() -> void:
	pauses = {&"ket_01": 3.0, &"ket_02": 1.1, &"ket_03": 0.7, &"ket_04": 3.4, &"ket_05": 0.5, &"ket_06": 0.9}
	tail = 2.9
	var door: KettleDoor = Game.level.find_child("FrontDoor", true, false)
	var desk: Node3D = Game.level.find_child("Lamb", true, false)
	door.load_state(false)
	_ladle = _make_ladle()
	_ladle.position = Vector3(DOOR.x + 0.04, HATCH - 0.01, DOOR.z - 0.78)
	_form = LongForm.new()
	add_child(_form)
	_form.position = Vector3(7.86, 0, 8.02)
	fade(0.0, 0.0, 0.25, 1.1)
	# The door at the bottom of everything, and a knock.
	shot(0.0, Vector3(3.75, 1.5, 14.0), Vector3(2.95, 1.45, 10.1), {to = Vector3(3.5, 1.56, 12.9), fov = 50.0, ease = 1.0})
	for i in 3:
		sound(1.15 + i * 0.27, &"distant_knock", DOOR + Vector3(0, 1.3, 0.1), 2.0)
	act(on(&"ket_01", -0.5), door.open_hatch)
	# Held at ladle point.
	shot(on(&"ket_01", -0.55), Vector3(3.3, 1.67, 11.75), Vector3(3.02, HATCH, 10.3), {to = Vector3(3.26, 1.67, 11.6), fov = 34.0})
	act(on(&"ket_01", 0.35), _poke.bind(DOOR.z + 0.12, 0.22))
	act(on(&"ket_02", -0.55), _poke.bind(DOOR.z + 0.3, 0.3))
	shot(on(&"ket_02", -0.6), Vector3(3.2, 1.7, 11.5), Vector3(3.04, HATCH, 10.7), {to = Vector3(3.17, 1.69, 11.42), fov = 40.0, focus = 0.7})
	act(on(&"ket_03", 0.1), _droop)
	act(on(&"ket_03", 0.65), _poke.bind(DOOR.z - 0.78, 0.4))
	act(on(&"ket_03", 0.9), door.open)
	shot(on(&"ket_03", 0.75), Vector3(3.05, 1.55, 12.9), Vector3(3.3, 1.35, 8.0), {to = Vector3(3.05, 1.6, 11.0), fov = 48.0, fov_to = 56.0})
	# The best place in the world, and nobody says anything for a moment.
	shot(after(&"ket_03", 0.25), Vector3(2.7, 1.66, 9.2), Vector3(5.6, 1.3, 1.0), {to = Vector3(3.1, 1.62, 7.9), look_to = Vector3(5.0, 1.35, 0.6), fov = 70.0, fov_to = 64.0})
	# Welfare.
	shot(on(&"ket_04", -0.7), Vector3(6.5, 1.4, 6.35), desk.position + Vector3(0.0, 1.34, 0), {to = Vector3(6.7, 1.4, 6.6), fov = 36.0, focus = 2.6})
	shot(on(&"ket_05", -0.1), Vector3(6.95, 1.46, 7.0), desk.position + Vector3(0, 1.42, 0), {to = Vector3(7.0, 1.46, 7.1), fov = 30.0, focus = 1.9})
	# The long one.
	shot(on(&"ket_06", 0.5), Vector3(7.0, 0.32, 4.75), Vector3(7.7, 0.62, 8.3), {to = Vector3(7.15, 0.26, 4.95), look_to = Vector3(7.78, 0.3, 7.4), fov = 52.0})
	act(on(&"ket_06", 0.75), _form.unroll.bind(2.9))
	sound(on(&"ket_06", 0.75), &"pickup", Vector3(7.86, 0.8, 7.7), -8.0)

## It stays where it fell.
func _settle() -> void:
	_form.lie()
	_form.reparent(Game.level)

func _poke(to: float, time: float) -> void:
	_ladle.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_ladle, "position:z", to, time)

## Not one of them, then.
func _droop() -> void:
	_ladle.create_tween().set_trans(Tween.TRANS_SINE).tween_property(_ladle, "rotation:x", 0.12, 0.45)

## The hand end at the origin, the bowl 0.6 m out along +Z.
func _make_ladle() -> Node3D:
	var out := Node3D.new()
	add_child(out)
	var steel := Build.paint("b9bcbd", 1.0, 0.28)
	Build.part(out, Build.tube(0.007, 0.007, 0.56, 10), steel, Vector3(0, 0, 0.28), Vector3(90, 0, 0))
	Build.part(out, StandIn.loft([[-0.052, 0.012, 0.012], [-0.047, 0.03, 0.03], [-0.03, 0.045, 0.045], [0.0, 0.052, 0.052], [0.002, 0.049, 0.049], [-0.028, 0.041, 0.041], [-0.044, 0.024, 0.024]], 28, 2.0), steel, Vector3(0, 0, 0.6))
	Build.part(out, Build.tube(0.046, 0.046, 0.003, 24), Build.paint("7f8f35", 0.0, 0.18), Vector3(0, -0.01, 0.6))
	return out
