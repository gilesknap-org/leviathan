class_name LongForm extends Node3D
# One of Mr Lamb's forms, coming off the desk. Origin on the floor below the back of the sheet, on the desk;
# it runs towards -Z: along the top, down the front, and out across the floor as far as it goes.

const TOP := 0.786
## From the origin to the edge of the desk, to where it lands, and out along the floor.
const EDGE := 0.36
const LAND := 0.42
const OUT := 2.55
const WIDE := 0.21
const STEP := 0.075
const THICK := 0.0012

var _sheets: Array[Node3D] = []
var _roll: Node3D
var _tween: Tween
var _length := EDGE + TOP + OUT

func _ready() -> void:
	var paper := Build.paint("e6dfc8", 0.0, 0.9)
	var ink := Build.paint("3a3630", 0.0, 0.9)
	var made := RandomNumberGenerator.new()
	made.seed = 5
	for i in ceili(_length / STEP):
		var from := _at(i * STEP)
		var to := _at((i + 1) * STEP)
		var sheet := Build.joint(self, "Sheet", (from + to) * 0.5)
		sheet.basis = Basis.looking_at(to - from, Vector3.UP if absf((to - from).normalized().y) < 0.9 else Vector3.FORWARD)
		Build.part(sheet, Build.block(Vector3(WIDE, THICK, from.distance_to(to) + 0.002)), paper)
		# Something to fill in, and a line to fill it in on
		var words := made.randf_range(0.04, 0.09)
		Build.part(sheet, Build.block(Vector3(words, 0.0004, 0.007)), ink, Vector3(-WIDE * 0.43 + words * 0.5, THICK * 0.6, 0))
		Build.part(sheet, Build.block(Vector3(WIDE * 0.4, 0.0004, 0.0016)), ink, Vector3(WIDE * 0.22, THICK * 0.6, -0.004))
		sheet.hide()
		_sheets.append(sheet)
	_roll = Build.joint(self, "Roll")
	Build.part(_roll, Build.tube(1.0, 1.0, WIDE, 24), paper, Vector3.ZERO, Vector3(0, 0, 90))
	Build.part(_roll, Build.tube(0.55, 0.55, WIDE + 0.002, 20), ink, Vector3.ZERO, Vector3(0, 0, 90))
	_show(0.0)

func unroll(time: float) -> void:
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT).tween_method(_show, 0.0, _length, time)

## All of it, at once.
func lie() -> void:
	if _tween:
		_tween.kill()
	_show(_length)

## Where the sheet is, this far along it.
func _at(along: float) -> Vector3:
	if along < EDGE:
		return Vector3(0, TOP, -along)
	if along < EDGE + TOP:
		var down := (along - EDGE) / TOP
		return Vector3(0, lerpf(TOP, 0.004, down), -lerpf(EDGE, LAND, down))
	return Vector3(0, 0.004, -LAND - (along - EDGE - TOP))

func _show(along: float) -> void:
	for i in _sheets.size():
		_sheets[i].visible = (i + 1) * STEP <= along + 0.001
	var thick := lerpf(0.034, 0.012, along / _length)
	var at := _at(minf(along, _length))
	_roll.position = at + (Vector3.UP if along < EDGE or along > EDGE + TOP else Vector3.FORWARD) * thick
	_roll.scale = Vector3(1, thick, thick)
	_roll.rotation.x = -along / 0.03
