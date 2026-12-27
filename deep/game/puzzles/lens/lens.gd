class_name LensPuzzle extends QuietPuzzle
# The lamp room of the lighthouse, and the sun coming up. Seven slats let in seven bars of light; the great lens turns them
# over and spreads them; three prisms on a brass ring bend whatever meets them; four marks along the coast want light.
# What misses the marks goes out to sea, where ships would believe it, so no more bars than marks.
# The lowest mark and the highest are beyond the ends of the fan. Only a prism reaches them, and the bar that is lent to the
# highest is the one that would have fallen on the third: something else must be bent to do that one's work.
# All of it stands in one plane, like a drawing on a wall. Directions are steps of nine degrees above and below level.

const STEP := 9.0
const FOCUS := Vector3(0.55, 3.05, -7.4)
const BACK := 2.0
const RING := 1.9
const COAST := 3.45
const SUN := -4.3
const MARKS := [-5, -1, 2, 4]
const NAMES := {-5: "SOUTH BUOY", -1: "HARBOUR", 2: "THE STAIR", 4: "NORTH HEAD"}
## Which way each prism bends, in steps. Their fat edge shows it.
const BEND := [-2, 2, 2]
const RIGHT_AT := [0, 3, 5]
const RIGHT_OPEN := [-2, 0, 1, 3]
const BEGIN_AT := [2, 3, 4]
const GOLD := Color("ffc266")

## Two on one machine, for tests.
static var for_two := false

## Only with two: the board before the sun and the sheet before the marks.
var shutter: SunShutter
var _beams := MeshInstance3D.new()
var _lit := {}
var _marks := {}
var _strays: Array[MeshInstance3D] = []
var _halo: LightFixture
var _dawn: Array[LightFixture] = []
var _dust: GPUParticles3D

static func slat_y(j: int) -> float:
	return FOCUS.y + BACK * tan(deg_to_rad(j * STEP))

static func toward(step: float, far: float) -> Vector3:
	var a := deg_to_rad(step * STEP)
	return FOCUS + Vector3(cos(a), sin(a), 0) * far

## Where each open slat's light ends, in steps: {slat: [direction, mark or place it falls on, bent]}.
func follow() -> Dictionary:
	var out := {}
	for j in range(-3, 4):
		if at("Slat_%d" % (j + 3)) == 1:
			var d := -j
			var end := d
			for i in 3:
				if at("Prism_%d" % i) - 3 == d:
					end = d + BEND[i]
			out[j] = [d, end, end != d]
	return out

func _is_right() -> bool:
	if not sunny():
		return false
	var ends := []
	for row: Array in follow().values():
		if row[1] not in MARKS or row[1] in ends:
			return false
		ends.append(row[1])
	return ends.size() == MARKS.size()

func sunny() -> bool:
	return not shutter or shutter.sun

## The board has swung open or shut. In the dark nothing is right yet, however it stands.
func sun_changed(now: bool) -> void:
	_refresh(now)
	if not now:
		check()

func _aim(player: Player) -> void:
	super(player)
	if aimed is RingPiece and shutter and not shutter.reaches(to_local(player.view.aim_origin())):
		aimed = null

func next_move() -> Array:
	# Prisms first; they cannot pass each other, so the ones in front go first.
	for i in 3:
		var p := piece("Prism_%d" % i)
		if p.value > RIGHT_AT[i]:
			return [p, RIGHT_AT[i]]
	for i: int in [2, 1, 0]:
		var p := piece("Prism_%d" % i)
		if p.value < RIGHT_AT[i]:
			return [p, RIGHT_AT[i]]
	for j in range(-3, 4):
		var s := piece("Slat_%d" % (j + 3))
		var want := int(j in RIGHT_OPEN)
		if s.value != want:
			return [s, want]
	return []

func _hint_branch() -> String:
	if shutter and not shutter.one:
		return "_d"
	var hit := follow().values().map(func(r: Array) -> int: return r[1])
	return "_b" if -5 in hit or 4 in hit else ""

## Prisms share the rail and cannot pass.
func _clear(p: PuzzlePiece, from: int, to: int) -> bool:
	for i in 3:
		var other := piece("Prism_%d" % i)
		if other and other != p and other.value >= mini(from, to) and other.value <= maxi(from, to):
			return false
	return true

func _refresh(now: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lit := {}
	var stray := []
	for j: int in follow() if sunny() else {}:
		var row: Array = follow()[j]
		var a := Vector3(SUN, slat_y(j), FOCUS.z)
		var b := Vector3(FOCUS.x - BACK, slat_y(j), FOCUS.z)
		_beam(st, a, b, 0.115, 0.105, 0.55)
		_beam(st, b, FOCUS, 0.105, 0.02, 0.8)
		var ring := toward(row[0], RING)
		_beam(st, FOCUS, ring, 0.02, 0.09, 0.8)
		var end := toward(row[1], COAST)
		_beam(st, ring, end, 0.09, 0.15, 0.6)
		if row[1] in MARKS:
			lit[row[1]] = true
		else:
			stray.append(end)
	st.generate_normals()
	_beams.mesh = st.commit()
	for m: int in MARKS:
		var on: bool = lit.has(m)
		if on == _lit.get(m, false) and not now:
			continue
		_lit[m] = on
		var glow: StandardMaterial3D = _marks[m]
		if now:
			glow.emission_energy_multiplier = 3.5 if on else 0.05
		else:
			create_tween().tween_property(glow, "emission_energy_multiplier", 3.5 if on else 0.05, 0.4)
			if on:
				PuzzleSound.play(&"prism", toward(m, COAST), -4.0, 1.0 + 0.06 * MARKS.find(m), 6.0)
	for i in _strays.size():
		_strays[i].visible = i < stray.size()
		if i < stray.size():
			_strays[i].position = stray[i] + Vector3(0.02, 0, 0.03)

## A bar of light seen from the front: bright along the middle, nothing at the edges.
func _beam(st: SurfaceTool, a: Vector3, b: Vector3, wa: float, wb: float, bright: float) -> void:
	var d := (b - a).normalized()
	var n := Vector3(-d.y, d.x, 0)
	for depth: float in [-0.05, 0.05]:
		var z := Vector3(0, 0, depth)
		for s: float in [-1.0, 1.0]:
			var row := [[a, bright], [b, bright], [b + n * wb * s, 0.0], [a + n * wa * s, 0.0]]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(GOLD, row[i][1] * 0.5))
				st.add_vertex((row[i][0] as Vector3) + z)

func _celebrate(now: bool) -> void:
	if now:
		for l in _dawn:
			l.base_energy = 3.0
		return
	for i in MARKS.size():
		await get_tree().create_timer(0.9, false).timeout
		if not is_inside_tree():
			return
		# Far off, along the coast, each answers.
		PuzzleSound.play(&"far_horn", Vector3(9.0, 2.0 + i, FOCUS.z), 0.0, [1.0, 1.0, 1.0, 1.0][i], 14.0)
		create_tween().tween_property(_dawn[i], "base_energy", 3.0, 2.0)

# ---- the lamp room -----------------------------------------------------

func _build() -> void:
	if Coop.active and Coop.paired or for_two:
		shutter = SunShutter.new()
		shutter.name = "SunShutter"
		shutter.puzzle = self
	var m := Mold.new()
	Shell.station(m, size, {lower = "paint_red", upper = "paint_cream", trim = "wood_dark", floor = "wood", boards = true, surface = &"wood", dado = 1.0, rib = 1.5, open = ["left"]})
	_window(m)
	m.build(self, "Shell")
	_apparatus()
	_slats()
	_prisms()
	_coast()
	_furnish()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.vertex_color_use_as_albedo = true
	glow.disable_receive_shadows = true
	_beams.name = "Beams"
	_beams.material_override = glow
	_beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beams)
	if shutter:
		add_child(shutter)

## The left wall is panes, and beyond them the morning.
func _window(m: Mold) -> void:
	var x := -4.5
	m.grime = 0.15
	m.solid_box(Vector3(0.3, 8.0, 9.6), Vector3(x - 0.15, 4.0, -4.5), &"metal")
	m.block("paint_red", Vector3(0.3, 0.9, 9.6), Vector3(x - 0.15, 0.45, -4.5), 0.0)
	m.block("wood_dark", Vector3(0.42, 0.08, 9.6), Vector3(x - 0.1, 0.93, -4.5), 0.01)
	for i in 7:
		m.block("wood_dark", Vector3(0.12, 7.1, 0.1), Vector3(x - 0.06, 4.45, -1.5 * i), 0.012)
	for y: float in [2.6, 4.4, 6.2, 7.92]:
		m.block("wood_dark", Vector3(0.1, 0.09, 9.0), Vector3(x - 0.06, y, -4.5), 0.012)
	var sky := ShaderMaterial.new()
	sky.shader = load("res://puzzles/lens/dawn.gdshader")
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(9.6, 7.2)
	quad.material = sky
	pane.mesh = quad
	pane.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x - 0.2, 4.45, -4.5))
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)

func _apparatus() -> void:
	var m := Mold.new()
	m.grime = 0.05
	# The board it all stands on: tarred planks, so light shows.
	for i in 21:
		m.grime = 0.1 + 0.1 * (i % 3)
		m.block("wood_dark", Vector3(8.7, 0.27, 0.05), Vector3(0, 0.72 + i * 0.275, FOCUS.z - 0.42), 0.006)
	m.block("steel_dark", Vector3(8.7, 5.8, 0.02), Vector3(0, 3.45, FOCUS.z - 0.45), 0.0)
	for x: float in [-4.2, 0.0, 4.2]:
		m.block("wood_dark", Vector3(0.14, size.y, 0.1), Vector3(x, size.y * 0.5, FOCUS.z - 0.5), 0.006)
	m.grime = 0.05
	var c := Vector3(FOCUS.x - BACK, FOCUS.y, FOCUS.z)
	# The lens: a drum of prisms in a brass frame, seen from its side... from the front it is a great almond of glass.
	var edge := PackedVector2Array()
	for i in 21:
		var a := lerpf(-1.0, 1.0, i / 20.0)
		edge.append(Vector2(0.27 * (1.0 - a * a), a * 1.32))
	for i in range(19, 0, -1):
		var a := lerpf(-1.0, 1.0, i / 20.0)
		edge.append(Vector2(-0.27 * (1.0 - a * a), a * 1.32))
	var glass := Mold.new()
	glass.plate("", edge, 0.34, c + Vector3(0, 0, -0.17), 0.02)
	var clear := PuzzleLook.glass(Color(1.0, 0.93, 0.75, 0.24))
	glass.build(self, "Lens", {"": clear})
	for k in range(-5, 6):
		var y := k * 0.235
		var w := 0.27 * (1.0 - pow(y / 1.32, 2.0))
		m.tube("brass", [c + Vector3(-w, y, 0.18), c + Vector3(w, y, 0.18)], 0.006, 6)
	for z: float in [-0.19, 0.19]:
		for s: float in [-1.0, 1.0]:
			var line := []
			for i in 21:
				var a := lerpf(-1.0, 1.0, i / 20.0)
				line.append(c + Vector3(s * 0.285 * (1.0 - a * a), a * 1.34, z))
			m.tube("brass", line, 0.018, 8)
	for s: float in [-1.0, 1.0]:
		m.block("brass", Vector3(0.2, 0.1, 0.5), c + Vector3(0, s * 1.38, 0), 0.02)
		m.tube("brass", [c + Vector3(0, s * 1.4, 0), Vector3(c.x, 0.0 if s < 0 else size.y, c.z)], 0.045, 12)
	# A small brass eye where the light crosses over.
	m.hoop("brass", 0.075, 0.012, Mold.along(FOCUS, Vector3.RIGHT), 24, 8)
	m.tube("brass", [FOCUS + Vector3(0, -0.08, 0), Vector3(FOCUS.x, 0, FOCUS.z)], 0.018, 8)
	for y: float in [0.1, 1.5]:
		m.tube("brass", [FOCUS + Vector3(0, -y, 0), FOCUS + Vector3(0, -y, -0.42)], 0.014, 8)
	# The ring rail, with a notch for every place.
	for r: float in [RING - 0.12, RING + 0.12]:
		var line := []
		for i in 41:
			line.append(toward(lerpf(-4.0, 4.0, i / 40.0), r) + Vector3(0, 0, -0.2))
		m.tube("brass", line, 0.016, 8)
	for d in range(-3, 4):
		m.block("brass", Vector3(0.26, 0.014, 0.03), Transform3D(Basis(Vector3.BACK, deg_to_rad(d * STEP)), toward(d, RING) + Vector3(0, 0, -0.2)), 0.003)
	for d: float in [-4.0, 4.0]:
		m.tube("brass", [toward(d, RING - 0.14) + Vector3(0, 0, -0.2), toward(d, RING + 0.14) + Vector3(0, 0, -0.2), toward(d, RING + 0.14) + Vector3(0, 0, -0.4)], 0.016, 8)
	# The coast: a long black bow the light falls on.
	var shore := []
	for i in 61:
		shore.append(toward(lerpf(-6.0, 6.0, i / 60.0), COAST + 0.09))
	# Its foot is on the floor, its head is stayed to the board, and so is its middle
	var foot: Vector3 = shore[0]
	shore.push_front(Vector3(foot.x - 0.08, 0, foot.z))
	m.tube("steel_dark", shore, 0.055, 8)
	for i: int in [16, 46, 61]:
		m.tube("steel_dark", [shore[i], shore[i] + Vector3(0, 0, -0.42)], 0.03, 8)
	m.solid_box(Vector3(8.8, 6.0, 0.7), Vector3(0, 3.0, FOCUS.z - 0.1), &"wood")
	# A rail to lean on.
	m.tube("brass", [Vector3(-4.3, 0.95, -6.5), Vector3(4.3, 0.95, -6.5)], 0.024, 10)
	for x: float in [-4.3, -2.15, 0.0, 2.15, 4.3]:
		m.tube("steel_dark", [Vector3(x, 0, -6.5), Vector3(x, 0.95, -6.5)], 0.018, 8)
	m.solid_box(Vector3(8.7, 1.0, 0.08), Vector3(0, 0.5, -6.5))
	m.build(self, "Apparatus")

func _slats() -> void:
	for j in range(-3, 4):
		var s := SlidePiece.new()
		s.verb = "Open or shut the slat"
		s.count = 2
		s.lean = 84.0
		s.hinge = Vector3.LEFT
		s.travel = Vector3.UP * 0.4
		s.tick_sound = &"shutter"
		s.rest_sound = &""
		s.extra_reach = 2.4
		s.pitch = 1.0 + 0.03 * j
		s.box = AABB(Vector3(-0.32, -0.15, -0.2), Vector3(0.64, 0.3, 0.5))
		add_piece(s, "Slat_%d" % (j + 3), Vector3(SUN + 0.28, slat_y(j), FOCUS.z))
		start_at(s, 1)
		var m := Mold.new()
		# Shut it stands up and stops the light; open it lies flat, edge on.
		m.block("brass", Vector3(0.5, 0.3, 0.018), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-48)), Vector3.ZERO), 0.004)
		m.tube("brass", [Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0)], 0.014, 8)
		m.build(s.body, "Slat")
		var h := Mold.new()
		h.tube("brass", [Vector3(0.3, 0, 0), Vector3(0.3, 0.0, 0.16)], 0.011, 8)
		h.ball("wood", 0.034, Vector3(0.3, 0.0, 0.18), 12)
		h.build(s.body, "Knob")
	var f := Mold.new()
	for x: float in [SUN - 0.04, SUN + 0.6]:
		f.block("wood_dark", Vector3(0.07, 2.9, 0.42), Vector3(x, FOCUS.y, FOCUS.z), 0.012)
	for s_: float in [-1.0, 1.0]:
		f.block("wood_dark", Vector3(0.72, 0.09, 0.42), Vector3(SUN + 0.28, FOCUS.y + s_ * 1.42, FOCUS.z), 0.012)
		for x: float in [SUN - 0.04, SUN + 0.6]:
			f.block("wood_dark", Vector3(0.09, 1.62, 0.09), Vector3(x, 0.81, FOCUS.z + s_ * 0.16), 0.008)
	f.build(self, "Frame")

func _prisms() -> void:
	for i in 3:
		var p := RingPiece.new()
		p.verb = "Slide the prism"
		p.count = 7
		p.radius = RING
		p.from_degrees = -3 * STEP
		p.step_degrees = STEP
		p.reach_box = Vector3(0.36, 0.36, 0.4)
		p.tick_sound = &"tick"
		p.extra_reach = 2.4
		p.pitch = 1.1 + 0.1 * i
		p.allowed = _clear
		add_piece(p, "Prism_%d" % i, FOCUS)
		start_at(p, BEGIN_AT[i])
		var up := signf(BEND[i])
		var g := Mold.new()
		# A wedge: light leans towards the thick edge.
		g.plate("", PackedVector2Array([Vector2(-0.11, up * 0.135), Vector2(0.11, up * 0.135), Vector2(0.0, up * -0.14)]), 0.3, Vector3(0, 0, -0.15), 0.008)
		(g.build(p.body, "Glass", {"": PuzzleLook.glass(Color(0.72, 0.94, 1.0, 0.34))}).get_child(0) as Node).set_meta(&"no_rim", true)
		var m := Mold.new()
		for z: float in [-0.165, 0.165]:
			m.tube("brass", [Vector3(-0.12, up * 0.14, z), Vector3(0.12, up * 0.14, z), Vector3(0, up * -0.155, z), Vector3(-0.12, up * 0.14, z)], 0.009, 6)
		m.block("brass", Vector3(0.24, 0.02, 0.36), Vector3(0, up * 0.15, 0), 0.004)
		# An arrow head on the thick edge.
		m.plate("paint_red", PackedVector2Array([Vector2(-0.05, 0), Vector2(0.05, 0), Vector2(0, up * 0.07)]), 0.012, Vector3(0, up * 0.165, 0.15))
		m.tube("brass", [Vector3(0, up * 0.15, -0.16), Vector3(0, 0, -0.21)], 0.014, 8)
		m.build(p.body, "Frame")

func _coast() -> void:
	var m := Mold.new()
	for k: int in MARKS:
		var at_ := toward(k, COAST)
		var a := deg_to_rad(k * STEP)
		var face := Mold.along(at_ + Vector3(cos(a), sin(a), 0) * 0.02, Vector3(-cos(a), -sin(a), 0))
		m.lathe("brass", [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.2, 0.03), Vector2(0.2, 0.1), Vector2(0.17, 0.12), Vector2(0.15, 0.09)], face, 28)
		var glow := PuzzleLook.glow(GOLD, 0.05, true)
		_marks[k] = glow
		var eye := Mold.new()
		eye.ball("", 0.145, face * Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0)), 20, 0.55)
		eye.build(self, "Mark%d" % k, {"": glow})
		# What it is, on a small plate beside it.
		var name_: String = NAMES[k]
		var out := at_ + Vector3(cos(a), sin(a), 0) * 0.18
		m.block("ceramic", Vector3(name_.length() * 0.076 + 0.1, 0.15, 0.012), Vector3(minf(out.x - 0.05, 3.9), at_.y - 0.31, FOCUS.z + 0.1), 0.003)
		_stay(m, at_.y - 0.31)
		Shell.letters(self, name_, 0.07, Vector3(minf(out.x - 0.05, 3.9), at_.y - 0.31, FOCUS.z + 0.1075))
	var sea := toward(0.6, COAST + 0.35) + Vector3(-0.42, 0, 0)
	m.block("wood_dark", Vector3(0.72, 0.15, 0.012), sea + Vector3(0, 0, 0.11), 0.003)
	_stay(m, sea.y)
	Shell.letters(self, "OPEN SEA", 0.075, toward(0.6, COAST + 0.35) + Vector3(-0.42, 0, 0.12), Color("d9c79a"))
	m.build(self, "Coast")
	for i in 7:
		var spot := MeshInstance3D.new()
		spot.mesh = QuadMesh.new()
		(spot.mesh as QuadMesh).size = Vector2(0.34, 0.34)
		var paint := WorldEffect._dot(Color(1.0, 0.45, 0.2, 0.75), true, true)
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		spot.material_override = paint
		spot.visible = false
		add_child(spot)
		_strays.append(spot)

## Holds a plate to the bow, at the height of its middle.
func _stay(m: Mold, y: float) -> void:
	var x := FOCUS.x + sqrt(pow(COAST + 0.09, 2.0) - pow(y - FOCUS.y, 2.0))
	m.tube("brass", [Vector3(x, y, FOCUS.z), Vector3(x, y, FOCUS.z + 0.1)], 0.014, 8)

func _furnish() -> void:
	var shelf := Mold.new()
	shelf.block("wood_dark", Vector3(0.85, 0.04, 1.0), Vector3(-4.05, 0.96, -4.0), 0.006)
	for z: float in [-4.35, -3.65]:
		shelf.tube("wood_dark", [Vector3(-3.72, 0.95, z), Vector3(-4.5, 0.4, z)], 0.02, 6)
	shelf.build(self, "Shelf")
	Shell.prop(self, "table_mess", Vector3(3.55, 0, -2.6), 90.0, true)
	Shell.prop(self, "chair", Vector3(2.6, 0, -2.2), 100.0, true)
	Shell.prop(self, "mug", Vector3(3.5, 0.77, -2.2), 20.0)
	Shell.prop(self, "book", Vector3(3.6, 0.77, -3.0), 40.0)
	Shell.prop(self, "bunk", Vector3(-3.3, 0, -0.7), 0.0, true)
	Shell.prop(self, "locker", Vector3(3.6, 0, -0.35), 180.0, true)
	Shell.prop(self, "shell_cluster", Vector3(-3.9, 0.98, -4.0), 0.0)
	Shell.prop(self, "plant_pots", Vector3(-3.9, 0, -4.9), 0.0)
	# Somebody sat here in the evenings and watched it work.
	Shell.prop(self, "vance_rug", Vector3(-0.3, 0.004, -3.9), -5.0, false, 2.0)
	Shell.prop(self, "chair", Vector3(-0.9, 0, -4.1), 12.0, true)
	Shell.prop(self, "crate_wood_small", Vector3(-0.1, 0, -4.2), 20.0, true)
	Shell.prop(self, "mug", Vector3(-0.15, 0.455, -4.15), 60.0)
	var m := Mold.new()
	m.card("@lens_rule", Vector2(0.9, 0.62), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(4.485, 1.75, -4.3)))
	m.build(self, "Rule")
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(3.55, 0.77, -2.75)
	lamp.reach = 7.0
	add_child(lamp)
	# The sun itself, low, through the panes.
	var sun := Shell.light(self, Vector3(-4.2, 3.4, -4.2), Color("ffb070"), 7.0, 13.0, true, "spot")
	sun.angle = 62.0
	sun.rotation_degrees = Vector3(80, -90, 0)
	Shell.light(self, Vector3(0.4, 5.6, -5.4), Color("ffcf9a"), 1.5, 7.0)
	for i in MARKS.size():
		var l := Shell.light(self, toward(MARKS[i], COAST - 0.4) + Vector3(0, 0, 0.7), GOLD, 0.01, 4.0)
		l.base_energy = 0.0
		_dawn.append(l)

func stand_for(p: PuzzlePiece) -> Vector3:
	if String(p.name).begins_with("Slat"):
		return Vector3(-3.3, 0, -5.9)
	return Vector3(1.7, 0, -5.9)

## For pictures: as if somebody had the cord.
func _shine() -> void:
	shutter._greeting = 1e6

func views() -> Array:
	if shutter:
		return [
			["dark", Vector3(0.0, 0, -2.6), 0.0, 14.0, ""],
			["cord", Vector3(-2.9, 0, -4.9), 50.0, 4.0, ""],
			["lit", Vector3(0.0, 0, -2.6), 0.0, 14.0, "_shine", 1.5],
			["behind", Vector3(-3.5, 0, -5.7), -77.0, 9.0, ""],
			["behind_low", Vector3(-3.5, 0, -5.7), -77.0, -8.0, ""],
			["chart", Vector3(-3.4, 0, -5.75), -21.0, -8.0, ""],
			["prisms", Vector3(1.7, 0, -5.9), -40.0, 22.0, ""],
			["prisms_left", Vector3(0.0, 0, -5.9), -60.0, 20.0, ""],
			["prisms_right", Vector3(3.9, 0, -5.9), 0.0, 20.0, ""],
			["down", Vector3(0.0, 0, -2.6), 0.0, 14.0, "solve", 9.0],
		]
	return [
		["all", Vector3(0.0, 0, -2.6), 0.0, 14.0, ""],
		["slats", Vector3(-2.6, 0, -5.7), 28.0, 32.0, ""],
		["ring", Vector3(1.4, 0, -5.4), -22.0, 26.0, ""],
		["room", Vector3(3.2, 0, -5.6), 140.0, -4.0, ""],
		["done", Vector3(0.0, 0, -3.0), 0.0, 14.0, "solve", 5.0],
	]
