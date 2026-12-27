class_name SunShutter extends CoopPiece
# The lamp room for two. A board stands between the panes and the slats, and falls to by itself: there is sun for as long as somebody
# at the window hangs on to the cord. And a dust sheet hangs before the marks. From the window one looks in behind it, along the
# board, and sees which mark is lit and what goes out to sea; whoever is at the prisms sees the bars and how they bend, but not
# what they fall on. So one gives light and tells, and the other turns.
# What is right, and where everything stands, is the puzzle of one player: LensPuzzle. Alone, or when Tully does it, and once it is
# solved, the board stays open and the sheet is down: `one`.

## The sun shines in for so long as they first come in, so that they see what there is to be seen.
const WELCOME := 7.0
const CORD := Vector3(-4.02, 1.32, -5.95)
## The sheet: how far before the board, and its edge from below: [height, how far to the left].
const SHEET := -6.98
const EDGE := [Vector2(2.12, 0.12), Vector2(2.16, 1.55), Vector2(2.66, 1.95), Vector2(2.66, 3.2), Vector2(2.52, 3.6), Vector2(2.36, 4.4), Vector2(2.3, 5.72)]
const RIGHT := 4.44
## A drawing of the coast for whoever holds the cord: on the planks, where they need only turn their head. From there the plates by
## the marks stand edge-on.
const CHART := Vector3(-2.62, 1.36, LensPuzzle.FOCUS.z - 0.385)
const BOW := 0.5
## Whoever turns the prisms stands before them, where the sheet hides the marks: this near, and no farther to the left.
const PRISM_REACH := 1.0
const STAND := 1.2

var puzzle: LensPuzzle
## The host's word for all of it.
var one := false
var sun := false
var met := false
## Held without a break, for the hints.
var tried := 0.0

var _alone := 0.0
var _greeting := 0.0
var _was_sun := false
var _was_one := false
var _swing := 0.0
var _down := 0.0
var _pull := 0.0
var _cord := Handle.new()
var _knob := Node3D.new()
var _board := Node3D.new()
var _cloth := Node3D.new()
var _wall := CollisionShape3D.new()

# ---- the truth ---------------------------------------------------------

func state() -> Variant:
	return [one, sun, met, puzzle.helping]

func take(value: Variant, now: bool) -> void:
	one = value[0]
	sun = value[1]
	met = value[2]
	puzzle.helping = value[3]
	if now:
		_was_one = one
		_was_sun = sun
		_down = float(one)
		_swing = float(sun)
		if puzzle.is_inside_tree():
			puzzle.sun_changed(true)

## Where the slats and prisms are is saved with the puzzle; all the rest is the hand of the moment.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func run(delta: float) -> void:
	var here := Coop.together() and Coop.paired or LensPuzzle.for_two
	_alone = 0.0 if here or Game.is_busy() else _alone + delta
	one = not here and (one or _alone >= CoopTale.ALONE) or puzzle.helping or puzzle.is_solved
	if not met and puzzle.occupied():
		met = true
		_greeting = WELCOME
	_greeting -= delta
	sun = one or hands("Cord") > 0 or _greeting > 0.0

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	# A save in which it is solved: so it was, and nothing happens now
	var loading := Game.is_busy()
	if sun != _was_sun:
		_was_sun = sun
		if loading:
			_swing = float(sun)
		else:
			PuzzleSound.play(&"shutter", puzzle.to_global(Vector3(LensPuzzle.SUN, 3.0, -7.0)), -2.0, 0.62 if sun else 0.5)
		puzzle.sun_changed(loading)
	if one != _was_one:
		_was_one = one
		if loading:
			_down = float(one)
		else:
			PuzzleSound.play(&"paper", puzzle.to_global(Vector3(3.4, 2.5, SHEET)), -2.0, 0.7)
	_cord.enabled = not one
	_wall.disabled = one
	for i in 3:
		puzzle.piece("Prism_%d" % i).extra_reach = 2.4 if one else PRISM_REACH
	_swing = move_toward(_swing, float(sun), delta * (5.0 if sun else 7.0))
	_board.position.z = LensPuzzle.FOCUS.z + 0.23 + 0.47 * smoothstep(0.0, 1.0, _swing)
	_pull = lerpf(_pull, float(sun and not one), 1.0 - exp(-14.0 * delta))
	_knob.position.y = CORD.y - 0.22 * _pull
	_down = move_toward(_down, float(one), delta * 0.9)
	# It lets go of its line and lies in a heap under the marks
	_cloth.scale.y = lerpf(1.0, 0.05, smoothstep(0.0, 1.0, _down))
	_cloth.position.z = SHEET + 0.12 * _down

# ---- building ----------------------------------------------------------

func _ready() -> void:
	super()
	_hang_board()
	_hang_cord()
	_hang_sheet()
	_hang_chart()

## A narrow sliding door on two rails, right before the slats. Open it stands before the next pane.
func _hang_board() -> void:
	const X := LensPuzzle.SUN - 0.085
	_board.name = "Board"
	_board.position = Vector3(X, LensPuzzle.FOCUS.y, LensPuzzle.FOCUS.z + 0.23)
	add_child(_board)
	var m := Mold.new()
	m.grime = 0.15
	for i in 3:
		m.block("paint_red", Vector3(0.028, 2.84, 0.146), Vector3(0, 0, -0.08 - 0.15 * i), 0.004)
	for y: float in [-1.15, 0.0, 1.15]:
		m.block("steel_dark", Vector3(0.012, 0.05, 0.46), Vector3(0.02, y, -0.23), 0.002)
	for y: float in [-1.36, 1.36]:
		for z: float in [-0.08, -0.38]:
			m.ball("brass", 0.03, Vector3(0.03, y, z), 10)
	m.build(_board, "Mesh")
	var r := Mold.new()
	for y: float in [-1.45, 1.45]:
		r.block("brass", Vector3(0.05, 0.03, 0.98), Vector3(X, LensPuzzle.FOCUS.y + y, LensPuzzle.FOCUS.z + 0.24), 0.004)
	r.build(self, "Rails")

## From a ring by the window, up over a wheel under the ceiling and down to the rail of the board.
func _hang_cord() -> void:
	var top := puzzle.size.y - 0.35
	var m := Mold.new()
	var wheel := Vector3(CORD.x, top, CORD.z)
	var far := Vector3(LensPuzzle.SUN - 0.03, top, LensPuzzle.FOCUS.z + 0.3)
	m.tube("rope", [wheel, far], 0.007, 6)
	m.tube("rope", [far, Vector3(far.x, LensPuzzle.FOCUS.y + 1.46, LensPuzzle.FOCUS.z + 0.3)], 0.007, 6)
	for at: Vector3 in [wheel, far]:
		m.hoop("brass", 0.055, 0.014, Mold.along(at, Vector3.RIGHT), 20, 6)
		m.tube("steel_dark", [at, Vector3(at.x, puzzle.size.y - 0.02, at.z)], 0.012, 6)
	m.build(self, "Line")
	_knob.name = "Ring"
	_knob.position = CORD
	add_child(_knob)
	var k := Mold.new()
	k.tube("rope", [Vector3(0, 0.06, 0), Vector3(0, top - CORD.y, 0)], 0.007, 6)
	# White china, or it is lost against the sill and the wall under it
	k.hoop("ceramic", 0.074, 0.017, Mold.along(Vector3.ZERO, Vector3.RIGHT), 24, 8)
	k.build(_knob, "Mesh")
	# The name it is counted by: nothing else here may have it
	_cord.name = "Cord"
	_cord.verb = puzzle.say("cord")
	_cord.extra_reach = 0.7
	_cord.position = CORD
	add_child(_cord)

## The same bow with the same four marks on it, and the open sea between them, small and with their names.
func _hang_chart() -> void:
	var m := Mold.new()
	m.grime = 0.05
	m.block("wood_dark", Vector3(1.06, 0.92, 0.02), CHART, 0.006)
	m.block("ceramic", Vector3(1.0, 0.86, 0.016), CHART + Vector3(0, 0, 0.012), 0.004)
	var from := CHART + Vector3(-0.09, 0.03, 0.024)
	var line := []
	for i in 25:
		var a := deg_to_rad(lerpf(-5.6, 4.6, i / 24.0) * LensPuzzle.STEP)
		line.append(from + Vector3(cos(a), sin(a), 0) * BOW)
	m.tube("steel_dark", line, 0.008, 6)
	for k: float in [-5.0, -1.0, 0.6, 2.0, 4.0]:
		var a := deg_to_rad(k * LensPuzzle.STEP)
		var at := from + Vector3(cos(a), sin(a), 0) * BOW
		var sea := k == 0.6
		var text: String = "OPEN SEA" if sea else LensPuzzle.NAMES[int(k)]
		if not sea:
			m.ball("brass", 0.026, at, 12)
		var l := Shell.letters(self, text, 0.058, at + Vector3(-0.055, 0, -0.012), Color("8a3a1e") if sea else Color("2a2622"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m.build(self, "Chart")

## How far left it reaches at a height.
static func edge(y: float) -> float:
	for i in range(1, EDGE.size()):
		if y <= EDGE[i].y:
			return lerpf(EDGE[i - 1].x, EDGE[i].x, clampf(inverse_lerp(EDGE[i - 1].y, EDGE[i].y, y), 0.0, 1.0))
	return EDGE[-1].x

## Whether a prism can be taken from there.
func reaches(eye: Vector3) -> bool:
	return one or eye.x > STAND

## Whether the sheet is between an eye and a place. The board behind it is never seen through it.
func hides(eye: Vector3, at: Vector3) -> bool:
	if one or (eye.z - SHEET) * (at.z - SHEET) >= 0.0:
		return false
	var through := eye.lerp(at, (SHEET - eye.z) / (at.z - eye.z))
	return through.x > edge(through.y) and through.y < EDGE[-1].y and through.y > EDGE[0].y

func _hang_sheet() -> void:
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color("cfc3a6")
	linen.roughness = 0.95
	linen.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const WIDE := 36
	const TALL := 40
	for j in TALL + 1:
		var y := lerpf(EDGE[0].y, EDGE[-1].y, float(j) / TALL)
		for i in WIDE + 1:
			var x := lerpf(edge(y), RIGHT, float(i) / WIDE)
			var loose := 1.0 - 0.6 * float(j) / TALL
			st.set_uv(Vector2(x, y))
			st.add_vertex(Vector3(x, y, (sin(x * 9.0) * 0.032 + sin(x * 21.0 + y * 1.3) * 0.012) * loose))
	for j in TALL:
		for i in WIDE:
			var a := j * (WIDE + 1) + i
			for k: int in [a, a + WIDE + 1, a + 1, a + 1, a + WIDE + 1, a + WIDE + 2]:
				st.add_index(k)
	st.generate_normals()
	var sheet := MeshInstance3D.new()
	sheet.mesh = st.commit()
	sheet.material_override = linen
	_cloth.name = "Sheet"
	_cloth.position.z = SHEET
	add_child(_cloth)
	_cloth.add_child(sheet)
	var m := Mold.new()
	var high: float = EDGE[-1].y
	m.tube("rope", [Vector3(EDGE[-1].x - 0.25, high + 0.03, SHEET), Vector3(3.4, high + 0.01, SHEET), Vector3(RIGHT + 0.05, high + 0.03, SHEET)], 0.007, 6)
	for x: float in [EDGE[-1].x - 0.25, RIGHT]:
		m.tube("steel_dark", [Vector3(x, high + 0.03, SHEET), Vector3(x, high + 0.03, LensPuzzle.FOCUS.z - 0.42)], 0.012, 6)
	for i in 6:
		m.block("wood", Vector3(0.014, 0.07, 0.018), Vector3(lerpf(EDGE[-1].x + 0.08, RIGHT - 0.12, i / 5.0), high + 0.01, SHEET), 0.003)
	m.build(self, "Rail")
	# Nobody reaches a mark, but a dropped thing should not fall through it either
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"flesh")
	var box := BoxShape3D.new()
	box.size = Vector3(RIGHT - 2.7, high - 0.12, 0.06)
	_wall.shape = box
	_wall.position = Vector3((RIGHT + 2.7) * 0.5, (high + 0.12) * 0.5, SHEET)
	body.add_child(_wall)
	add_child(body)
