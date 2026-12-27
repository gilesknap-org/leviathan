extends "res://cutscenes/own_eyes.gd"
# Marlow heaves the main lever over, the lights walk away from the switch, and Halden wishes a dead station good morning.
# Then Marlow asks for quiet, something knocks (l1_station.gd times it), and the last look at the two of them is not ours.
# The level moves the lever, home after LEVER seconds, and brings the lamps on by distance from it: this hall from 2.4 s to 4.

const LEVER := 1.0
## Named here so that Warmup reads them ahead: read at the switch, they stop the picture for more than half a second.
const MARLOW := "res://models/people/marlow.glb"
const MOSS := "res://models/people/moss.glb"
## Where the lever's bar is, on its model.
const BAR := Vector3(0.0, -0.277, -0.165)
## At the switch, and at the head of the stairs.
const AT_BOARD := Vector3(39.82, 0, -86.62)
const AT_STAIRS := Vector3(39.35, 0, -81.15)
const TULLY_AT := Vector3(40.75, 0, -81.3)
## The dark doorway at the end of the hall.
const DARK := Vector3(34.0, -1.6, -62.0)
## An open hand held up: palm out, fingers up.
const HUSH := Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))

var _marlow: CoopExtra
var _lever: Node3D
## How firmly the hand is on the lever, and how far it is raised for quiet.
var _on_bar := 1.0
var _hush := 0.0

func _init() -> void:
	pauses = {&"power_01": 3.4, &"power_03": 1.0, &"power_04": 3.0}
	tail = 5.3

func _direct() -> void:
	var tully := actor(TULLY, Vector3(41.15, 0, -83.4), 178.0)
	# The tests play this in a level without a switch
	var switch := Game.level.find_child("MainSwitch")
	_lever = switch.get_node("Model") if switch else null
	# The other one keeps a lamp on the dark hall.
	var cast := both(AT_BOARD, 0.0, Vector3(42.1, 0.0, -80.52), 180.0, &"lookout")
	_marlow = cast[0]
	var moss := cast[1]
	if _lever:
		_marlow.look(_lever)
	_marlow.suit.shaped.connect(_hands)
	# The hand is on it already. It sticks, and then it goes.
	shot(0.0, Vector3(41.35, 1.25, -86.1), Vector3(39.95, 1.42, -87.0), {to = Vector3(41.15, 1.5, -86.25), look_to = Vector3(39.9, 1.6, -86.95), fov = 44.0, ease = 1.0})
	# The lights go before Marlow, lamp by lamp to the far end of the hall.
	var hall := LEVER + 0.7
	shot(hall, Vector3(38.1, 2.0, -86.7), Vector3(39.9, 1.5, -78.0), {to = Vector3(38.35, 2.35, -85.3), look_to = Vector3(39.3, 0.7, -72.0), fov = 62.0, ease = -1.4})
	act(hall, func() -> void:
		_on_bar = 0.0
		_marlow.look(null)
		_marlow.rotation_degrees.y = 150.0
		_marlow.walk(PackedVector3Array([Vector3(39.5, 0, -84.6), AT_STAIRS])))
	act(hall - 0.4, tully.walk.bind(PackedVector3Array([TULLY_AT])))
	# Good morning. Nobody is there; the canteen lights up all the same, from the far end.
	var canteen := on(&"power_01", 1.85)
	shot(canteen, Vector3(2.0, 1.45, -25.4), Vector3(2.0, 1.9, -40.0), {to = Vector3(2.0, 1.55, -27.6), fov = 52.0, ease = 1.0})
	for i in 5:
		_strike(["Light_strip9", "Light_strip10", "Light_strip11", "Light_strip8", "Light_strip7"][i], canteen + 0.4 + 0.38 * i)
	# Days since last incident.
	shot(on(&"power_01", 4.75), Vector3(5.2, 0.9, -7.2), Vector3(5.2, 1.3, -19.6), {to = Vector3(5.2, 1.4, -13.2), look_to = Vector3(5.2, 1.95, -19.6), fov = 32.0, fov_to = 26.0})
	# Listen.
	var quiet := on(&"power_03", -1.7)
	shot(quiet, Vector3(40.25, 0.6, -77.9), Vector3(40.0, 1.22, -81.3), {to = Vector3(40.1, 0.8, -78.7), look_to = Vector3(39.98, 1.2, -81.3), fov = 47.0, ease = 1.0})
	act(quiet, func() -> void:
		var warm := lamp(Vector3(42.0, 2.6, -78.6), Color("ffd2a0"), 1.0, 5.5)
		warm.light_specular = 0.4
		# There by now, however long the walk took
		_marlow.walk(PackedVector3Array())
		_marlow.play(&"idle")
		_marlow.position = AT_STAIRS
		_marlow.rotation_degrees.y = 176.0
		tully.position = TULLY_AT
		tully.rotation_degrees.y = 180.0
		_marlow.look(Vector3(40.7, 1.0, -76.0)))
	act(on(&"power_03", -0.35), func() -> void:
		_marlow.look(DARK)
		_raise(1.0, 0.45))
	act(on(&"power_03", 0.25), tully.play.bind(&"idle_look", 0.4))
	# The knock.
	act(after(&"power_03", 0.62), tully.play.bind(&"startled", 0.22))
	if moss:
		act(after(&"power_03", 0.8), moss.look.bind(DARK))
	act(after(&"power_03", 1.5), _raise.bind(0.0, 0.8))
	# Tully knows generators, and turns round to say so.
	var says := on(&"power_04", -0.6)
	shot(says, Vector3(38.45, 1.5, -83.45), Vector3(40.1, 1.2, -81.25), {to = Vector3(38.6, 1.42, -83.15), look_to = Vector3(40.2, 1.15, -81.25), fov = 48.0, ease = 1.0})
	act(says, func() -> void:
		var warm := lamp(Vector3(39.9, 1.9, -83.0), Color("ffd2a0"), 0.7, 3.5)
		warm.light_specular = 0.3
		tully.rotation_degrees.y = 112.0
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(tully, "rotation_degrees:y", 80.0, 0.7))
	act(on(&"power_04", 0.1), func() -> void: _marlow.look(tully.global_position + Vector3.UP * 1.0))
	act(after(&"power_04", -0.35), func() -> void: _marlow.look(DARK))
	# Something has its arms round the pipe in the middle of the hall, and looks out from behind it.
	var watched := after(&"power_04", 0.5)
	shot(watched, Vector3(35.08, 2.7, -76.0), Vector3(39.4, 0.95, -81.1), {to = Vector3(34.85, 2.95, -76.95), look_to = Vector3(39.75, 1.0, -81.1), fov = 38.0, fov_to = 30.0, roll = 4.0})
	act(watched, func() -> void: tully.rotation_degrees.y = 165.0)
	sound(watched + 0.45, &"skitter_idle", Vector3(35.6, 2.8, -76.8), 0.0)
	sound(watched + 1.8, &"skitter_idle", Vector3(35.4, 2.6, -76.4), 3.0)
	# Back behind Marlow's eyes, on the dark doorway: from beside the helmet, so that it leaves the picture at the edge.
	var stands := Transform3D(Basis(Vector3.UP, deg_to_rad(163.0)), AT_STAIRS + Vector3.UP * 0.05)
	var from := stands * Vector3(1.25, PlayerMotor.EYE + 0.1, 0.36)
	into_eyes(watched + 3.1, from, from - stands.basis.z * 12.0 + Vector3.DOWN * 1.5, stands, {fov = 52.0, ease = -2.0})

func _raise(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_hush", to, seconds)

## This one before its turn in the level's row.
func _strike(lamp_: String, at: float) -> void:
	var fixture := Game.level.find_child(lamp_) as LightFixture
	if fixture:
		act(at, fixture.power.bind(true))

func _hands() -> void:
	var suit := _marlow.suit
	if _on_bar > 0.01 and _lever:
		var bar := suit.bones.global_transform.affine_inverse() * _lever.to_global(BAR)
		var over := clampf(rad_to_deg(_lever.rotation.x) / 120.0, 0.0, 1.0)
		# The back goes into it
		suit.turn("chest", Basis(Vector3.RIGHT, -0.16 * sin(over * PI) * _on_bar))
		var sight := Basis(Vector3.RIGHT, lerpf(-0.5, 0.5, over)) * Basis(Vector3.BACK, PI * 0.5)
		_put(1, bar, Vector3(0.5, -1.0, 0.3), sight, _on_bar, true)
	if _hush > 0.01:
		_put(1, Vector3(0.36, 1.5, -0.42), Vector3(0.6, -1.0, 0.1), HUSH, _hush, false)

## The palm, not the wrist, comes to `to`.
func _put(side: int, to: Vector3, pole: Vector3, sight: Basis, weight: float, closed: bool) -> void:
	var suit := _marlow.suit
	var grip := "prop_r" if side else "prop_l"
	var wrist := to
	for i in 2:
		suit.reach(&"arm", side, wrist, pole, weight)
		suit.hold(side, sight, weight, closed)
		wrist = to - (suit.at(grip).origin - suit.limb("hand", side))
