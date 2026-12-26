class_name SteamDesk extends CoopPiece
# The boiler puzzle for two: a cabinet by the door, its back to the pipes. Here are the gauges, the lever that lets the steam
# in for as long as it is held, and the tap of the pipe to the urn. Whoever stands here sees the pressures and not the
# pipes; whoever is at the pipes sees where it leaks and that is all. With no steam in them, either may turn the pipes.
# One player has no desk. Whoever is left alone gets the pipe wall of one player: whole().

const HOLD := 1.2
const WIDE := 2.0
const TALL := 2.12
const DEEP := 0.34

var puzzle: BoilerPuzzle
## The host's word for all of it: two are here, the lever is down, the tap is open.
var split := true
var steam := false
var tap := false
var gauges := {}

var _since := 0.0
var _alone := 0.0
var _seen: Array = []
var _lever := Node3D.new()
var _wheel := Node3D.new()
var _use := Interactable.new()
var _handle := Handle.new()
var _main: PressureDial

## Everything as it is for one player.
func whole() -> bool:
	return not split or puzzle.is_solved or puzzle.helping

func flows() -> bool:
	return whole() or steam

func tap_open() -> bool:
	return whole() or tap

## The steam has been in long enough for both to see what it does.
func sure() -> bool:
	return whole() or _since > HOLD

func state() -> Variant:
	return [split, steam, tap, puzzle.helping]

func save_state() -> Variant:
	return tap

func load_state(value: Variant) -> void:
	tap = value is bool and value

func take(value: Variant, _now: bool) -> void:
	split = value[0]
	steam = value[1]
	tap = value[2]
	puzzle.helping = value[3]

func act(action: StringName, _slot: int, _arg: Variant) -> void:
	if action == &"tap" and not whole():
		tap = not tap

func run(delta: float) -> void:
	var here := Coop.together() or BoilerPuzzle.for_two
	_alone = 0.0 if here or Game.is_busy() else _alone + delta
	split = here or split and _alone < CoopTale.ALONE
	steam = hands("Steam") > 0
	_since = _since + delta if steam else 0.0
	if not puzzle.is_solved and sure():
		puzzle.check()

func follow(delta: float) -> void:
	var now := [whole(), flows(), tap_open()]
	if now != _seen:
		if _seen:
			if now[1] != _seen[1]:
				PuzzleSound.play(&"clunk", _lever.global_position, -5.0)
			if now[2] != _seen[2]:
				PuzzleSound.play(&"pipe_turn", _wheel.global_position, -4.0, 0.8)
		var first := _seen.is_empty()
		_seen = now
		puzzle.steam_changed(first)
	_handle.enabled = not whole()
	_use.enabled = not whole()
	_use.verb = "Close the tap" if tap else "Open the tap"
	var ease := 1.0 - exp(-11.0 * delta)
	_lever.rotation.x = lerp_angle(_lever.rotation.x, deg_to_rad(118.0 if flows() else 38.0), ease)
	_wheel.rotation.z = lerpf(_wheel.rotation.z, deg_to_rad(-200.0 if tap_open() else 0.0), ease * 0.5)
	_main.reading = BoilerPuzzle.HEAD if flows() else 0.0

func _ready() -> void:
	super()
	var front := DEEP * 0.5
	var m := Mold.new()
	m.grime = 0.3
	m.block("paint_green", Vector3(WIDE, TALL - 0.14, DEEP), Vector3(0, 0.1 + (TALL - 0.14) * 0.5, 0), 0.02)
	m.block("steel_dark", Vector3(WIDE + 0.06, 0.12, DEEP + 0.06), Vector3(0, 0.06, 0), 0.01)
	m.block("brass", Vector3(WIDE + 0.05, 0.05, DEEP + 0.05), Vector3(0, TALL - 0.025, 0), 0.01)
	m.block("steel_dark", Vector3(WIDE - 0.16, 0.86, 0.03), Vector3(0, 1.6, front), 0.008)
	m.block("steel_dark", Vector3(WIDE - 0.16, 0.05, 0.16), Vector3(0, 0.72, front + 0.05), 0.01)
	for x: float in [-1.0, 1.0]:
		for y: float in [0.3, 0.72, 1.3, 1.9]:
			m.drum("brass", 0.016, 0.014, Mold.turned(Vector3(x * (WIDE * 0.5 - 0.045), y, front), 0, 90), 8)
	# Its back, which the pipes see: ribs, and the pipe to the urn on its way up from the floor.
	for x: float in [-0.66, 0.0, 0.66]:
		m.block("steel_dark", Vector3(0.05, TALL - 0.3, 0.05), Vector3(x, TALL * 0.5, -front - 0.02), 0.01)
	# The small pipe with the tap, in by the floor and out by the floor.
	var x0 := -0.78
	m.tube("copper", BoilerPuzzle._rounded([Vector3(x0 - 0.14, 0.12, front + 0.09), Vector3(x0 - 0.14, 1.02, front + 0.09), Vector3(x0 + 0.14, 1.02, front + 0.09), Vector3(x0 + 0.14, 0.12, front + 0.09)], 0.08), 0.03, 12)
	m.ball("brass", 0.055, Vector3(x0, 1.02, front + 0.09), 14)
	m.drum("brass", 0.022, 0.12, Mold.turned(Vector3(x0, 1.02, front + 0.09), 0, 90), 12)
	for x: float in [x0 - 0.14, x0 + 0.14]:
		m.block("brass", Vector3(0.1, 0.03, 0.12), Vector3(x, 0.46, front + 0.05), 0.006)
	# The lever's quadrant.
	var x1 := 0.72
	m.block("steel_dark", Vector3(0.24, 0.56, 0.1), Vector3(x1, 1.02, front + 0.04), 0.015)
	for x: float in [-0.055, 0.055]:
		m.drum("brass", 0.14, 0.014, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x1 + x + 0.007, 1.02, front + 0.12)), 24)
	# The gauge lines, out of the top and along the ceiling to the pipes.
	for i in 3:
		var x := -0.08 + i * 0.08
		m.tube("copper", BoilerPuzzle._rounded([Vector3(x, TALL - 0.02, 0), Vector3(x, 4.78, 0), Vector3(x, 4.78, -7.62)], 0.12), 0.011, 8)
	for z: float in [-1.6, -3.6, -5.6, -7.2]:
		m.block("steel_dark", Vector3(0.3, 0.03, 0.05), Vector3(0, 4.76, z), 0.005)
		for x: float in [-0.13, 0.13]:
			m.block("steel_dark", Vector3(0.02, 0.27, 0.03), Vector3(x, 4.88, z), 0.003)
	m.solid_box(Vector3(WIDE, TALL, DEEP + 0.1), Vector3(0, TALL * 0.5, 0))
	m.build(self, "Desk")
	gauges = {door = _gauge(Vector3(-0.52, 1.66, front + 0.01), 0.25, BoilerPuzzle.OUT.door[2]), oil = _gauge(Vector3(0.14, 1.66, front + 0.01), 0.25, BoilerPuzzle.OUT.oil[2])}
	_main = _gauge(Vector3(x1, 1.66, front + 0.01), 0.15, -1.0)
	_plate("STEAM", Vector3(x1, 0.8, front + 0.095))
	_plate("URN", Vector3(x0 + 0.34, 1.02, front + 0.006))
	_plate("SHAFT DOOR", Vector3(-0.52, 1.27, front + 0.02))
	_plate("CAGE OIL", Vector3(0.14, 1.27, front + 0.02))

	_lever.name = "Lever"
	_lever.position = Vector3(x1, 1.02, front + 0.12)
	_lever.rotation.x = deg_to_rad(38.0)
	add_child(_lever)
	var l := Mold.new()
	l.tube("steel", [Vector3.ZERO, Vector3(0, 0.34, 0)], 0.016, 10)
	l.drum("paint_red", 0.03, 0.15, Vector3(0, 0.3, 0), 14)
	l.build(_lever, "Mesh")
	_wheel.name = "Wheel"
	_wheel.position = Vector3(x0, 1.02, front + 0.21)
	add_child(_wheel)
	var w := Mold.new()
	w.hoop("paint_red", 0.085, 0.013, Mold.turned(Vector3.ZERO, 0, 90), 28)
	for a in 4:
		w.tube("paint_red", [Vector3.ZERO, Vector3(cos(TAU * a / 4.0), sin(TAU * a / 4.0), 0) * 0.085], 0.009, 7)
	w.ball("brass", 0.024, Vector3.ZERO, 12)
	w.build(_wheel, "Mesh")

	_handle.name = "Steam"
	_handle.verb = "to let the steam in"
	_handle.position = Vector3(x1, 1.1, front + 0.36)
	add_child(_handle)
	_use.name = "Tap"
	_use.position = _wheel.position + Vector3(0, 0, 0.05)
	_use.used.connect(func(p: Player) -> void: ask(&"tap", Pair.slot_of(p)))
	add_child(_use)
	Shell.light(self, Vector3(0, 2.3, 0.95), Color("ffd6a0"), 1.7, 3.2, false)

func _gauge(at: Vector3, radius: float, wanted: float) -> PressureDial:
	var dial := PressureDial.new()
	dial.radius = radius
	dial.wanted = wanted
	dial.position = at
	add_child(dial)
	return dial

func _plate(text: String, at: Vector3) -> void:
	var m := Mold.new()
	m.block("ceramic", Vector3(text.length() * 0.052 + 0.1, 0.12, 0.012), at, 0.004)
	m.build(self, "Plate")
	Shell.letters(self, text, 0.056, at + Vector3(0, 0, 0.0075))
