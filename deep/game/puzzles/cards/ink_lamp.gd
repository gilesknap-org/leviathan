class_name InkLamp extends CoopPiece
# The word cards for two. The strips are written in an ink that shows only under her violet lamp, and the lamp and the string they
# wait on are behind a sheet, along the left wall. The lamp's switch is on a spring, under her log on the right wall. So whoever
# holds it reads what was happening, and whoever is behind the sheet sees the notes; and a strip is blank once it is carried out.
# What hangs where, and what is right, is the puzzle of one player: CardsPuzzle. Alone, or when Tully does it, and once it is
# solved, the sheet is drawn aside and the ink is there for good: `one`.

const SHEET := -2.35
## From where to where the sheet hangs, and how high.
const FROM := -0.9
const TO := -4.45
## The string is shorter than for one, to leave a way round the sheet at the far end too.
const STRING := 3.4
const HIGH := 2.3
## The lamp burns for so long as they first come in, so that they see what there is to be seen.
const WELCOME := 6.0
const SWITCH := Vector3(3.93, 0.92, -3.01)
const VIOLET := Color("9a5cff")

var puzzle: CardsPuzzle
## The host's word for all of it.
var one := false
var lit := false
var met := false

var _alone := 0.0
var _greeting := 0.0
var _was_lit := false
var _was_one := false
var _burn := 0.0
var _aside := 0.0
var _inks: Array[ShaderMaterial] = []
var _switch := Handle.new()
var _arm := Node3D.new()
var _cloth := Node3D.new()
var _wall := CollisionShape3D.new()
var _linen := StandardMaterial3D.new()
var _bulb := StandardMaterial3D.new()
var _beams: Array[SpotLight3D] = []

# ---- the truth ---------------------------------------------------------

func state() -> Variant:
	return [one, lit, met, puzzle.helping]

func take(value: Variant, now: bool) -> void:
	one = value[0]
	lit = value[1]
	met = value[2]
	puzzle.helping = value[3]
	if now:
		_was_one = one
		_was_lit = lit
		_aside = float(one)
		_burn = float(lit)

## What hangs where is saved with the puzzle; all the rest is the hand of the moment.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func run(delta: float) -> void:
	var here := Coop.together() and Coop.paired or CardsPuzzle.for_two
	_alone = 0.0 if here or Game.is_busy() else _alone + delta
	one = not here and (one or _alone >= CoopTale.ALONE) or puzzle.helping or puzzle.is_solved
	if not met and puzzle.occupied():
		met = true
		_greeting = WELCOME
	_greeting -= delta
	lit = not one and (hands("Lamp") > 0 or _greeting > 0.0)

## Whether what is at this place, in the room's own measure, lies under the lamp.
static func behind(at: Vector3) -> bool:
	return at.x < SHEET and at.z < FROM + 0.45 and at.z > TO - 0.45

## Whether the sheet is between the two. Nobody reaches through it.
func between(a: Vector3, b: Vector3) -> bool:
	if one or (a.x - SHEET) * (b.x - SHEET) >= 0.0:
		return false
	var at := a.lerp(b, (SHEET - a.x) / (b.x - a.x))
	return at.z < FROM and at.z > TO and at.y < HIGH

## Whether these notes can be read, and so heard, where they are.
func shows(strip: CarryPiece) -> bool:
	return one or lit and behind(puzzle.to_local(strip.body.global_position))

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	if lit != _was_lit:
		_was_lit = lit
		PuzzleSound.play(&"clunk", puzzle.to_global(SWITCH), -8.0, 1.3 if lit else 1.1)
	if one != _was_one:
		_was_one = one
		PuzzleSound.play(&"paper", puzzle.to_global(Vector3(SHEET, 1.6, -3.0)), -2.0, 0.7)
	_switch.enabled = not one
	_wall.disabled = one
	_burn = move_toward(_burn, float(lit), delta * (6.0 if lit else 3.5))
	_aside = move_toward(_aside, float(one), delta * 1.2)
	_arm.rotation.x = lerpf(_arm.rotation.x, deg_to_rad(38.0 if lit else -30.0), 1.0 - exp(-18.0 * delta))
	_cloth.scale.z = lerpf(1.0, 0.1, smoothstep(0.0, 1.0, _aside))
	for beam in _beams:
		beam.light_energy = 5.0 * _burn
		beam.visible = _burn > 0.01
	_bulb.emission_energy_multiplier = 0.15 + 5.0 * _burn
	_linen.emission_energy_multiplier = 0.55 * _burn
	for i in puzzle.pegs.items.size():
		var under := behind(puzzle.to_local(puzzle.pegs.items[i].body.global_position))
		_inks[i].set_shader_parameter(&"lit", _burn if under else 0.0)
		_inks[i].set_shader_parameter(&"plain", _aside)

# ---- building ----------------------------------------------------------

## What the strip of this number is written with.
func ink(i: int, word: StringName) -> ShaderMaterial:
	while _inks.size() <= i:
		_inks.append(ShaderMaterial.new())
	_inks[i].shader = preload("res://puzzles/cards/ink.gdshader")
	_inks[i].set_shader_parameter(&"page", PuzzleLook.picture("strip_" + word).albedo_texture)
	return _inks[i]

func _ready() -> void:
	super()
	_hang_sheet()
	_hang_lamp()
	_set_switch()

func _hang_sheet() -> void:
	var m := Mold.new()
	m.tube("rope", [Vector3(SHEET, HIGH + 0.05, -0.02), Vector3(SHEET, HIGH + 0.02, -3.0), Vector3(SHEET, HIGH + 0.05, -5.93)], 0.006, 6)
	m.build(self, "Line")
	_linen.albedo_color = Color("d8cfb8")
	_linen.roughness = 0.95
	_linen.cull_mode = BaseMaterial3D.CULL_DISABLED
	_linen.emission_enabled = true
	_linen.emission = VIOLET
	_linen.emission_energy_multiplier = 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const WIDE := 90
	const TALL := 10
	for j in TALL + 1:
		var y := lerpf(HIGH + 0.04, 0.16, float(j) / TALL)
		for i in WIDE + 1:
			var z := (TO - FROM) * -float(i) / WIDE
			var loose := 0.35 + 0.65 * float(j) / TALL
			st.add_vertex(Vector3((sin(z * 7.3) * 0.045 + sin(z * 17.0 + 1.0) * 0.018) * loose, y + 0.012 * sin(z * 7.3) * loose, z))
	for j in TALL:
		for i in WIDE:
			var a := j * (WIDE + 1) + i
			for k: int in [a, a + 1, a + WIDE + 1, a + 1, a + WIDE + 2, a + WIDE + 1]:
				st.add_index(k)
	st.generate_normals()
	var sheet := MeshInstance3D.new()
	sheet.mesh = st.commit()
	sheet.material_override = _linen
	_cloth.name = "Sheet"
	# Drawn aside it hangs together at the far end
	_cloth.position = Vector3(SHEET, 0, TO)
	add_child(_cloth)
	_cloth.add_child(sheet)
	var pegs_ := Mold.new()
	for i in 9:
		pegs_.block("wood", Vector3(0.018, 0.07, 0.014), Vector3(0, HIGH + 0.045, (FROM - TO) * (i + 0.5) / 9.0), 0.003)
	pegs_.build(_cloth, "Pegs")
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"flesh")
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, HIGH, FROM - TO)
	_wall.shape = box
	_wall.position = Vector3(SHEET, HIGH * 0.5, (FROM + TO) * 0.5)
	body.add_child(_wall)
	add_child(body)

## Two shades on one bar over the string, and a cable from there to the switch: along the ceiling, for all to see.
func _hang_lamp() -> void:
	_bulb.albedo_color = Color("3a2a55")
	_bulb.emission_enabled = true
	_bulb.emission = VIOLET
	var m := Mold.new()
	var top := puzzle.size.y - 0.02
	const X := -2.75
	m.tube("steel_dark", [Vector3(X, 2.62, -1.2), Vector3(X, 2.62, -4.0)], 0.014, 8)
	for z: float in [-1.4, -3.8]:
		m.tube("steel_dark", [Vector3(X, 2.62, z), Vector3(X, top, z)], 0.008, 6)
	for z: float in [-1.75, -3.45]:
		var tilt := Transform3D(Basis(Vector3.BACK, deg_to_rad(-38.0)), Vector3(X, 2.56, z))
		m.lathe("paint_green", [Vector2(0.02, 0.05), Vector2(0.05, 0.03), Vector2(0.13, -0.09), Vector2(0.12, -0.09), Vector2(0.045, 0.02), Vector2(0.0, 0.03)], tilt, 20)
		m.ball("bulb", 0.045, tilt * Vector3(0, -0.04, 0), 12)
		var beam := SpotLight3D.new()
		beam.light_color = VIOLET
		beam.spot_range = 3.6
		beam.spot_angle = 58.0
		beam.spot_attenuation = 0.7
		beam.light_energy = 0.0
		add_child(beam)
		beam.look_at_from_position(Vector3(X, 2.5, z), Vector3(-3.95, 1.35, z), Vector3.UP)
		_beams.append(beam)
	m.tube("cable_yellow", [Vector3(X, 2.63, -3.0), Vector3(X, top - 0.05, -3.0), Vector3(3.94, top - 0.05, -3.0), Vector3(3.97, top - 0.25, -3.0), Vector3(3.97, 2.3, -3.48), Vector3(3.97, 1.1, -3.48), Vector3(3.97, SWITCH.y + 0.02, -3.12)], 0.009, 6, true, 3)
	m.build(self, "Shades", {bulb = _bulb})

func _set_switch() -> void:
	var m := Mold.new()
	m.block("wood_dark", Vector3(0.03, 0.26, 0.2), SWITCH + Vector3(0.05, 0, 0), 0.006)
	for z: float in [-0.04, 0.04]:
		m.block("brass", Vector3(0.03, 0.05, 0.012), SWITCH + Vector3(0.025, 0, z), 0.002)
	m.build(self, "Switch_mount")
	# The same violet over it, to say what it belongs to
	var pilot := Mold.new()
	pilot.ball("bulb", 0.016, SWITCH + Vector3(0.03, 0.1, 0), 10)
	pilot.build(self, "Pilot", {bulb = _bulb})
	_arm.name = "Arm"
	_arm.position = SWITCH + Vector3(0.02, 0, 0)
	_arm.rotation = Vector3(deg_to_rad(-30.0), PI * 0.5, 0)
	add_child(_arm)
	var l := Mold.new()
	for x: float in [-0.028, 0.028]:
		l.tube("brass", [Vector3(x, 0, 0), Vector3(x, 0, -0.15)], 0.005, 8)
	l.tube("ceramic", [Vector3(-0.045, 0, -0.16), Vector3(0.045, 0, -0.16)], 0.016, 12)
	l.build(_arm, "Mesh")
	# The name it is counted by: nothing else here may have it
	_switch.name = "Lamp"
	_switch.verb = puzzle.say("lamp")
	_switch.extra_reach = 0.7
	_switch.position = SWITCH + Vector3(-0.08, 0, 0)
	add_child(_switch)
