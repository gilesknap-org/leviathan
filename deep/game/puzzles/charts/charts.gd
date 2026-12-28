class_name ChartsPuzzle extends QuietPuzzle
# Kit's three surveys of the island, spring, summer and autumn: one pinned to a lit drawing board, two on tracing film, each
# carried by a rail along the bottom, a rail up the side and a dial. Kit has tried again and again to match the corners.
# Then the coasts disagree. Match the coasts, and it is the corners that will not: and the three red marks of the light on the
# mainland, which cannot move, lie along a curve. Something did. Kit blames the paper.
# Origin 1.3 m in front of the board, on the floor, -Z towards it. Needs 3.2 x 2.8 m; brings no walls.

## Metres and degrees for one place. pictures.py draws the sheets with these and the answers below.
const STEP := 0.05
const TURN := 6.0
const MID := {x = 4, y = 3, t = 3}
## Places away from square at which each coast lies on the first one.
const ANSWER := {2: {x = 2, y = 1, t = 1}, 3: {x = 3, y = 2, t = 3}}
const BEGIN := {2: {x = -2, y = 2, t = -2}, 3: {x = 1, y = -3, t = -1}}
const SHEET := Vector2(1.3, 0.9)
const MIDDLE := Vector3(0, 0.09, 0)
const TILT := 24.0
## The mainland light on every sheet, from the sheet's middle.
const MARK := Vector3(-0.5, 0.32, 0)

## How much of the light that falls on them the sheets throw back. Kit's lamp hangs over them and whoever works here brings
## another: white paper would burn out. tools/kettle/charts.sh shows what it does.
const PAPER := 0.6

var _board := Node3D.new()
var _sheets := {}
var _lamp_under: StandardMaterial3D
var _track: Array[MeshInstance3D] = []
var _glow: LightFixture

func right(sheet: int) -> bool:
	for way: String in ["x", "y", "t"]:
		if at("%s_%d" % [way, sheet]) != MID[way] + ANSWER[sheet][way]:
			return false
	return true

func _is_right() -> bool:
	return right(2) and right(3)

func next_move() -> Array:
	for sheet: int in [2, 3]:
		for way: String in ["t", "x", "y"]:
			var p := piece("%s_%d" % [way, sheet])
			if p.value != MID[way] + ANSWER[sheet][way]:
				return [p, MID[way] + ANSWER[sheet][way]]
	return []

func _hint_branch() -> String:
	return "_b" if right(2) or right(3) else ""

func _refresh(now: bool) -> void:
	if now or is_solved:
		return
	for sheet: int in [2, 3]:
		var good := right(sheet)
		if good and not _sheets[sheet].get_meta(&"good", false):
			PuzzleSound.play(&"paper", _sheets[sheet].global_position, -2.0, 0.85)
		_sheets[sheet].set_meta(&"good", good)

func _process(_delta: float) -> void:
	for sheet: int in _sheets:
		var x := piece("x_%d" % sheet).shown - MID.x
		var y := piece("y_%d" % sheet).shown - MID.y
		var t := piece("t_%d" % sheet).shown - MID.t
		var film: Node3D = _sheets[sheet]
		film.position = MIDDLE + Vector3(x * STEP, y * STEP, 0.004 * (sheet - 1))
		film.rotation.z = -deg_to_rad(t * TURN)

func _celebrate(now: bool) -> void:
	var tween := create_tween().set_parallel()
	var time := 0.01 if now else 2.2
	tween.tween_property(_lamp_under, "emission_energy_multiplier", 0.5, time)
	tween.tween_property(_glow, "base_energy", 0.7, time)
	# A thread of light from mark to mark: where the light went, if it was the light that went.
	for i in _track.size():
		var paint: StandardMaterial3D = _track[i].material_override
		tween.tween_property(paint, "albedo_color:a", 1.0, 0.01 if now else 0.25).set_delay(0.0 if now else 1.0 + i * 0.16)
	if not now:
		for i in 3:
			tween.tween_callback(func() -> void: PuzzleSound.play(&"tick", _board.to_global(_mark(i + 1)), 0.0, 1.0 + 0.2 * i)).set_delay(1.0 + i * 1.1)

# ---- the board ---------------------------------------------------------

static func _mark(sheet: int) -> Vector3:
	if sheet == 1:
		return MIDDLE + MARK
	var a: Dictionary = ANSWER[sheet]
	return MIDDLE + Vector3(a.x * STEP, a.y * STEP, 0) + Basis(Vector3.BACK, -deg_to_rad(a.t * TURN)) * MARK

func _build() -> void:
	music = &""
	_board.name = "Board"
	_board.position = Vector3(0, 1.04, -1.78)
	_board.rotation.x = -deg_to_rad(90.0 - TILT)
	add_child(_board)
	var m := Mold.new()
	m.grime = 0.08
	# A frame with an opal pane, lit from beneath.
	for s: float in [-1.0, 1.0]:
		m.block("wood", Vector3(2.1, 0.13, 0.06), Vector3(0, s * 0.625, -0.02), 0.01)
		m.block("wood", Vector3(0.2, 1.12, 0.06), Vector3(s * 0.95, 0, -0.02), 0.01)
	m.block("steel_dark", Vector3(1.72, 1.14, 0.05), Vector3(0, 0, -0.065), 0.005)
	m.build(_board, "Frame")
	_lamp_under = PuzzleLook.glow(Color("ffe9c4"), 0.3, true)
	_lamp_under.albedo_color = Color("d8cfb8") * Color(PAPER, PAPER, PAPER)
	var pane := Mold.new()
	pane.card("", Vector2(1.72, 1.14), Vector3(0, 0, -0.012))
	pane.build(_board, "Pane", {"": _lamp_under})
	_stand()
	for sheet: int in [1, 2, 3]:
		var film := Node3D.new()
		film.name = "Sheet_%d" % sheet
		film.position = MIDDLE
		_board.add_child(film)
		var quad := MeshInstance3D.new()
		var shape := QuadMesh.new()
		shape.size = SHEET
		quad.mesh = shape
		quad.material_override = _film(sheet)
		quad.sorting_offset = 0.1 * sheet
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		film.add_child(quad)
		if sheet > 1:
			_sheets[sheet] = film
			_controls(sheet)
	_thread()
	_things()

func _film(sheet: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var path := "res://puzzles/pictures/chart_%d.webp" % sheet
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	m.albedo_color = Color(PAPER, PAPER, PAPER)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.35
	m.metallic_specular = 0.3
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.render_priority = sheet
	return m

## Two rails and a dial for each film: the second sheet's on the left, the third's on the right. Each wears its line.
func _controls(sheet: int) -> void:
	var s := -1.0 if sheet == 2 else 1.0
	var paint := "paint_blue" if sheet == 2 else "paint_red"
	var rails := Mold.new()
	rails.grime = 0.03
	var x0 := Vector3(s * 0.46 - 0.2, -0.61, 0.03)
	var y0 := Vector3(s * 0.95, -0.12, 0.03)
	rails.block("brass", Vector3(0.52, 0.03, 0.012), x0 + Vector3(0.2, 0, -0.012), 0.003)
	rails.block("brass", Vector3(0.03, 0.42, 0.012), y0 + Vector3(0, 0.15, -0.012), 0.003)
	for i in 9:
		rails.block("steel_dark", Vector3(0.003, 0.016, 0.002), x0 + Vector3(i * STEP, 0.026, -0.008))
	for i in 7:
		rails.block("steel_dark", Vector3(0.016, 0.003, 0.002), y0 + Vector3(-s * 0.026, i * STEP, -0.008))
	rails.build(_board, "Rails_%d" % sheet)
	for way: String in ["x", "y"]:
		var slide := SlidePiece.new()
		slide.verb = "Slide the blue sheet" if sheet == 2 else "Slide the red sheet"
		slide.count = 9 if way == "x" else 7
		slide.travel = (Vector3.RIGHT * 8.0 if way == "x" else Vector3.UP * 6.0) * STEP
		add_piece(slide, "%s_%d" % [way, sheet], x0 if way == "x" else y0, _board)
		slide.box_follows(AABB(Vector3(-0.05, -0.05, -0.01), Vector3(0.1, 0.1, 0.08)))
		var m := Mold.new()
		m.grime = 0.03
		m.block("brass", Vector3(0.06, 0.06, 0.014), Vector3(0, 0, 0.004), 0.004)
		m.lathe(paint, [Vector2(0.012, 0), Vector2(0.012, 0.018), Vector2(0.026, 0.026), Vector2(0.027, 0.038), Vector2(0.02, 0.044), Vector2(0, 0.045)], Mold.turned(Vector3(0, 0, 0.01), 0, 90), 20)
		m.build(slide.body, "Knob")
		start_at(slide, MID[way] + BEGIN[sheet][way])
	var dial := TurnPiece.new()
	dial.wraps = false
	dial.verb = "Turn the blue sheet" if sheet == 2 else "Turn the red sheet"
	dial.count = 7
	dial.step_degrees = 24.0
	dial.from_degrees = -72.0
	dial.box = AABB(Vector3(-0.075, -0.075, 0), Vector3(0.15, 0.15, 0.05))
	add_piece(dial, "t_%d" % sheet, Vector3(s * 0.93, -0.5, 0.01), _board)
	var d := Mold.new()
	d.grime = 0.03
	d.lathe("brass", [Vector2(0.066, 0), Vector2(0.066, 0.014), Vector2(0.058, 0.02), Vector2(0.03, 0.022), Vector2(0.028, 0.034), Vector2(0, 0.036)], Mold.turned(Vector3.ZERO, 0, 90), 40)
	d.plate(paint, PackedVector2Array([Vector2(-0.012, 0.018), Vector2(0.012, 0.018), Vector2(0, 0.056)]), 0.008, Vector3(0, 0, 0.018), 0.001)
	d.build(dial.body, "Dial")
	start_at(dial, MID.t + BEGIN[sheet].t)
	Shell.letters(_board, str(sheet), 0.034, Vector3(s * 0.93, -0.40, 0.012), Color("2a2622"))

func _thread() -> void:
	var points := []
	for i in 13:
		var t := i / 12.0 * 2.0
		var k := mini(int(t), 1)
		points.append(_mark(k + 1).lerp(_mark(k + 2), t - k) + Vector3(0, 0, 0.014))
	for i in 12:
		var paint := PuzzleLook.veil(Color(1.0, 0.42, 0.16, 0.0), true)
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		paint.render_priority = 5
		var bead := MeshInstance3D.new()
		var box := BoxMesh.new()
		var from: Vector3 = points[i]
		var to: Vector3 = points[i + 1]
		box.size = Vector3(from.distance_to(to) * 0.72, 0.009, 0.002)
		bead.mesh = box
		bead.material_override = paint
		bead.position = (from + to) * 0.5
		bead.rotation.z = atan2(to.y - from.y, to.x - from.x)
		bead.sorting_offset = 1.0
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_board.add_child(bead)
		_track.append(bead)

func _stand() -> void:
	var m := Mold.new()
	m.grime = 0.15
	for s: float in [-1.0, 1.0]:
		m.block("wood_dark", Vector3(0.07, 0.86, 0.07), Vector3(s * 0.8, 0.43, -1.38), 0.01)
		m.block("wood_dark", Vector3(0.07, 1.2, 0.07), Vector3(s * 0.8, 0.6, -2.18), 0.01)
		m.block("wood_dark", Vector3(0.05, 0.06, 0.8), Vector3(s * 0.8, 0.25, -1.78), 0.01)
	m.block("wood_dark", Vector3(1.6, 0.06, 0.05), Vector3(0, 0.25, -2.18), 0.01)
	for s: float in [-0.95, 0.95]:
		m.block("wood_dark", Vector3(0.05, 1.29, 0.05), Vector3(s, 0.645, -2.55), 0.008)
	m.block("wood", Vector3(1.66, 0.03, 0.5), Vector3(0, 0.30, -1.95), 0.006)
	m.solid_box(Vector3(2.1, 1.0, 1.0), Vector3(0, 0.5, -1.82), &"wood")
	m.build(self, "Stand")

func _things() -> void:
	# Rolled charts on the shelf beneath, pencils in a tin, and what Kit has pinned up at the top.
	var m := Mold.new()
	m.grime = 0.05
	for i in 5:
		var x := -0.6 + i * 0.13
		m.lathe("paper", [Vector2(0.028, 0), Vector2(0.034, 0), Vector2(0.034, 0.62), Vector2(0.028, 0.62)], Mold.along(Vector3(x, 0.35, -1.76), Vector3(0.05 * (i - 2), 0, -1)), 16)
	m.card("@charts_note", Vector2(0.34, 0.27), _board.transform * Mold.turned(Vector3(-0.62, 0.70, 0.02), 0, 0, 4))
	m.build(self, "Things")
	var pencils := Mold.new()
	for i in 6:
		pencils.tube("paint_yellow" if i % 2 else "paint_red", [Vector3(0.0, 0.0, 0), Vector3(0.03 * cos(i * 1.1), 0.17, 0.03 * sin(i * 1.1))], 0.004, 6)
	pencils.lathe("steel_galv", [Vector2(0.036, 0), Vector2(0.036, 0.1), Vector2(0.034, 0.1), Vector2(0.034, 0.005), Vector2(0, 0.005)], Vector3.ZERO, 20)
	pencils.build(self, "Pencils").position = Vector3(0.62, 1.32, -2.52)
	var shelf := Mold.new()
	shelf.block("wood", Vector3(2.1, 0.03, 0.2), Vector3(0, 1.30, -2.52), 0.006)
	shelf.build(self, "Shelf")
	Shell.prop(self, "mug", Vector3(0.36, 1.32, -2.52), 40.0)
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(0.88, 1.32, -2.52)
	lamp.energy = 0.8
	lamp.reach = 4.0
	add_child(lamp)
	_glow = Shell.light(self, Vector3(0, 1.75, -1.7), Color("ffe3b4"), 0.4, 2.6)

func way_in() -> Vector3:
	return Vector3(0, 0, -0.75)

func stand_for(p: PuzzlePiece) -> Vector3:
	return Vector3(clampf(_board.transform.origin.x + p.position.x, -0.6, 0.6), 0, -0.8)

func views() -> Array:
	return [
		["board", Vector3(0, 0, -0.55), 0.0, -30.0, ""],
		["corners", Vector3(0, 0, -0.85), 0.0, -38.0, "square"],
		["coast", Vector3(0, 0, -0.85), 0.0, -38.0, "solve", 8.0],
	]

## What Kit has been doing: everything square.
func square() -> void:
	for sheet: int in [2, 3]:
		for way: String in ["x", "y", "t"]:
			piece("%s_%d" % [way, sheet]).try_value(MID[way])
