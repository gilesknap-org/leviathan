class_name SwitchyardPuzzle extends QuietPuzzle
# The ore shed at full size. One engine, one full wagon, one empty, a passing loop, and a weighbridge that opens the gate for
# a full wagon and for nothing else. An engine can only push what is in front of it, so to get the full wagon on to the
# weighbridge it has to go round behind it. That is the whole idea, and it is needed twice.
# The model is in cells; tools/puzzles/yard_search.py found this yard and showed that no state in it is a dead end.
# For two, one drives from the cab and the other works points and hook on the ground: engine_yard.gd.

## West to east. P and Q are the points; M is the near road, L the far one.
const COLUMN := {"W0": -1.0, "P": 0.0, "M0": 1.0, "M1": 2.0, "L0": 1.0, "L1": 2.0, "Q": 3.0, "S0": 4.0, "S1": 5.0}
const START := ["W0", "S0", "M0"]
const ROLL := 2.4
const MIDDLE := -9.6
const BOW := 1.35
const FRAME := Vector3(0, 0.6, -3.7)
const WEIGHT := [3.0, 6.0, 1.0]
## Length of the weighbridge's plate, and how far a vehicle's axles are from its middle.
const PLATE := 2.5
const AXLE := 0.58

## Where engine, full wagon and empty wagon are.
var cells: Array[String] = ["W0", "S0", "M0"]
var busy := false

## Set by a test that has both players on one machine.
static var for_two := false
## The yard for two; one player has none.
var yard: EngineYard

var _vehicles: Array[Node3D] = []
var _u: Array[float] = [0.0, 0.0, 0.0]
var _branch: Array[String] = ["M", "M", "M"]
var _wheels: Array = [[], [], []]
var _table := {}
var _dial: PressureDial
## The weight the scale last came to rest with.
var _heard := 0.0
var _gate: Node3D
var _arrows := {}
var _blades := {}
var _hooks: Array[Node3D] = []
var _rumble: AudioStreamPlayer3D
var _long := 0.0
var _arc: PackedFloat32Array
var _glow: LightFixture

# ---- the model ---------------------------------------------------------

func state() -> Array:
	return [cells[0], cells[1], cells[2], at("PointsWest"), at("PointsEast"), at("Hook")]

static func next_cell(c: String, way: int, p: int, q: int) -> String:
	match c:
		"W0": return "P" if way > 0 else ""
		"P": return "W0" if way < 0 else ("L0" if p else "M0")
		"Q": return "S0" if way > 0 else ("L1" if q else "M1")
		"S0": return "S1" if way > 0 else "Q"
		"S1": return "" if way > 0 else "S0"
	var far := int(c[0] == "L")
	if c[1] == "0":
		return c[0] + "1" if way > 0 else ("P" if p == far else "")
	return c[0] + "0" if way < 0 else ("Q" if q == far else "")

## Drive until something happens: it touches a wagon, it can go no further, or it has crossed the points and stands clear of them.
## Returns the cells of all three after every step.
static func drive(s: Array, way: int) -> Array:
	var where := [s[0], s[1], s[2]]
	var steps := []
	var crossed := false
	var first := 0
	while steps.size() < 12:
		var chain := [0]
		var c: String = where[0]
		var free := true
		while true:
			var n := next_cell(c, way, s[3], s[4])
			if n == "":
				free = false
				break
			if n not in where:
				break
			chain.append(where.find(n))
			c = n
		if not free:
			break
		var behind := next_cell(where[0], -way, s[3], s[4])
		var tail: int = where.find(behind) if s[5] and behind != "" else -1
		if steps.is_empty():
			first = chain.size()
		elif chain.size() > first:
			break
		var moving: Array = chain + ([tail] if tail >= 0 else [])
		var on_points := moving.any(func(i: int) -> bool: return where[i] in ["P", "Q"])
		if steps and crossed and not on_points:
			break
		var was: String = where[0]
		for i in range(chain.size() - 1, -1, -1):
			where[chain[i]] = next_cell(where[chain[i]], way, s[3], s[4])
		if tail >= 0:
			where[tail] = was
		crossed = crossed or moving.any(func(i: int) -> bool: return where[i] in ["P", "Q"])
		steps.append(where.duplicate())
	return steps

## Everything that can be done, as [what, state after].
static func choices(s: Array) -> Array:
	var out := []
	for way: int in [-1, 1]:
		var steps := drive(s, way)
		if steps:
			out.append(["West" if way < 0 else "East", steps[-1] + [s[3], s[4], s[5]]])
	if "P" not in s.slice(0, 3):
		out.append(["PointsWest", [s[0], s[1], s[2], 1 - s[3], s[4], s[5]]])
	if "Q" not in s.slice(0, 3):
		out.append(["PointsEast", [s[0], s[1], s[2], s[3], 1 - s[4], s[5]]])
	out.append(["Hook", [s[0], s[1], s[2], s[3], s[4], 1 - s[5]]])
	return out

## For every state that can be reached, the first step of a shortest answer.
func _work_out(start := START + [0, 0, 0]) -> void:
	_table.clear()
	var todo := [start]
	var back := {}
	var seen := {str(start): start}
	var ends := []
	while todo:
		var s: Array = todo.pop_back()
		if s[1] == "W0":
			ends.append(s)
		for c: Array in choices(s):
			var key := str(c[1])
			if not back.has(key):
				back[key] = []
			back[key].append([c[0], s])
			if not seen.has(key):
				seen[key] = c[1]
				todo.append(c[1])
	var wave := ends
	for s: Array in ends:
		_table[str(s)] = ""
	while wave:
		var next := []
		for s: Array in wave:
			for b: Array in back.get(str(s), []):
				if not _table.has(str(b[1])):
					_table[str(b[1])] = b[0]
					next.append(b[1])
		wave = next
	_table["reachable"] = seen.size()

func next_move() -> Array:
	if busy or is_solved:
		return []
	if _table.is_empty():
		_work_out()
	# Two leave it in places where one never does, and the one who carries on alone after a load has no yard for two any more
	if not _table.has(str(state())):
		_work_out(state())
	var what: String = _table.get(str(state()), "")
	if not what:
		return []
	var p := piece(what)
	return [p, 1 - p.value if p.count > 1 else 0]

func _is_right() -> bool:
	return cells[1] == "W0" and not busy

func _hint_branch() -> String:
	if yard and not yard.one:
		return "_d"
	return "_b" if cells[1] in ["M0", "M1", "L0", "L1"] else ""

func _more() -> Dictionary:
	return {cells = cells.duplicate()}

func _more_back(data: Dictionary) -> void:
	var list: Array = data.get("cells", START)
	busy = false
	for i in 3:
		cells[i] = list[i]
		_set_on(i, cells[i])
	if yard:
		yard.keep_points()
	_weigh(_age < 0.5)

# ---- driving -----------------------------------------------------------

func _go(way: int) -> void:
	if busy or is_solved:
		return
	var steps := drive(state(), way)
	if steps.is_empty():
		PuzzleSound.play(&"stuck", _vehicles[0].global_position, -2.0, 0.8, 7.0)
		create_tween().tween_property(_vehicles[0], "rotation:x", 0.0, 0.3).from(0.03 * way).set_trans(Tween.TRANS_ELASTIC)
		return
	busy = true
	var from := cells.duplicate()
	for i in 3:
		cells[i] = steps[-1][i]
	changed.emit()
	PuzzleSound.play(&"engine_start", _vehicles[0].global_position, -3.0, 1.0, 8.0)
	var time := 0.0
	var long := steps.size() * 0.95 + 0.7
	var path := [from] + steps
	var hit := -1
	while time < long and is_inside_tree() and busy:
		var delta := get_physics_process_delta_time() if yard else get_process_delta_time()
		time += delta
		# Heavy: slow to start, slow to stop.
		var t := smoothstep(0.0, 1.0, time / long)
		var k := t * steps.size()
		var n := mini(int(k), steps.size() - 1)
		for i in 3:
			var a: String = path[n][i]
			var b: String = path[n + 1][i]
			if a != b:
				_between(i, a, b, k - n)
		if n != hit:
			hit = n
			PuzzleSound.play(&"rail_joint", _vehicles[0].global_position, -7.0, 1.0, 6.0)
		_rumble.volume_db = lerpf(-30.0, -8.0, sin(PI * clampf(time / long, 0.0, 1.0)))
		_rumble.pitch_scale = 0.8 + 0.35 * sin(PI * clampf(time / long, 0.0, 1.0))
		await (get_tree().physics_frame if yard else get_tree().process_frame)
	_rumble.volume_db = -60.0
	if not busy or not is_inside_tree():
		return
	for i in 3:
		_set_on(i, cells[i])
	PuzzleSound.play(&"wagon_touch", _vehicles[0].global_position, -4.0, 1.0, 8.0)
	busy = false
	changed.emit()
	check()

func _until_still() -> void:
	while busy and is_inside_tree():
		await get_tree().process_frame

## How much of a vehicle the plate carries: half of it by each axle.
func _on_plate(i: int) -> float:
	var off := _vehicles[i].position.x - on_rails(-1.0, "M").x
	var part := 0.0
	for axle: float in [-AXLE, AXLE]:
		part += 0.5 * clampf((PLATE * 0.5 + 0.12 - absf(off + axle)) / 0.24, 0.0, 1.0)
	return part

## The dial goes by where the wheels are seen to be, on every machine alike, so nobody has to tell anybody.
func _weigh(now: bool) -> void:
	var w := 0.0
	var whole := not busy
	for i in 3:
		var part := _on_plate(i)
		w += WEIGHT[i] * part
		whole = whole and part in [0.0, 1.0]
	if now:
		_dial.show_now(w)
		_heard = w
	else:
		_dial.reading = w
		if whole and not is_equal_approx(_heard, w):
			_heard = w
			PuzzleSound.play(&"clunk", _dial.global_position, -5.0, 1.0, 6.0)
	_dial.please(whole and w == WEIGHT[1] and cells[1] == "W0")

func _refresh(now: bool) -> void:
	for id: String in _arrows:
		var far: bool = at(id) == 1
		var turn := -0.5 if far else 0.5
		if id == "PointsWest":
			turn = -turn
		var arrow: Node3D = _arrows[id]
		var blade: Node3D = _blades[id]
		if now:
			arrow.rotation.y = turn
			blade.position.z = -0.07 if far else 0.07
		elif not is_equal_approx(blade.position.z, -0.07 if far else 0.07):
			PuzzleSound.play(&"points", blade.global_position, 0.0, 1.0, 9.0)
			create_tween().tween_property(arrow, "rotation:y", turn, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			create_tween().tween_property(blade, "position:z", -0.07 if far else 0.07, 0.25)
	for h in _hooks:
		var lean := -0.15 if at("Hook") else -1.2
		if now:
			h.rotation.z = lean
		else:
			create_tween().tween_property(h, "rotation:z", lean, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _free(p: PuzzlePiece, _from: int, _to: int) -> bool:
	if busy:
		return false
	return not (p.name == "PointsWest" and "P" in cells or p.name == "PointsEast" and "Q" in cells)

func _celebrate(now: bool) -> void:
	_glow.base_energy = 4.0
	if now:
		_gate.position.y = 2.7
		return
	await get_tree().create_timer(0.7, false).timeout
	PuzzleSound.play(&"handbell", _dial.global_position, 0.0, 0.8, 9.0)
	await get_tree().create_timer(0.8, false).timeout
	PuzzleSound.play(&"gate_lift", _gate.global_position, 2.0, 1.0, 10.0)
	create_tween().tween_property(_gate, "position:y", 2.7, 3.4).set_trans(Tween.TRANS_SINE)

# ---- where the rails are -----------------------------------------------

## The road between the points bows out to each side. `t` 0 to 1.
func _bow(t: float) -> float:
	return BOW * pow(maxf(sin(PI * clampf(t, 0.0, 1.0)), 0.0), 1.3)

## Length along x between the points, so that three wagon lengths fit on each road.
func _measure() -> void:
	var low := 4.0
	var high := 3.0 * ROLL
	for i in 24:
		_long = (low + high) * 0.5
		var length := 0.0
		_arc = PackedFloat32Array([0.0])
		for k in 60:
			length += Vector2(_long / 60.0, _bow((k + 1) / 60.0) - _bow(k / 60.0)).length()
			_arc.append(length)
		if length > 3.0 * ROLL:
			high = _long
		else:
			low = _long

func on_rails(u: float, branch: String) -> Vector3:
	var west := -_long * 0.5 - 0.6
	if u <= 0.0:
		return Vector3(west + u * ROLL, 0, MIDDLE)
	if u >= 3.0:
		return Vector3(west + _long + (u - 3.0) * ROLL, 0, MIDDLE)
	var want := u / 3.0 * _arc[60]
	var k := clampi(_arc.bsearch(want) - 1, 0, 59)
	var t := (k + inverse_lerp(_arc[k], _arc[k + 1], want)) / 60.0
	return Vector3(west + t * _long, 0, MIDDLE + _bow(t) * (-1.0 if branch == "L" else 1.0))

func _sit(i: int, u: float, branch: String) -> void:
	# For two these are bodies that the host moves
	if yard and Coop.guest:
		return
	var a := on_rails(u - 0.3, branch)
	var b := on_rails(u + 0.3, branch)
	var v := _vehicles[i]
	var turned_ := (u - _u[i]) * ROLL / 0.19
	_u[i] = u
	_branch[i] = branch
	v.position = (a + b) * 0.5
	v.rotation.y = -atan2(b.z - a.z, b.x - a.x)
	if yard:
		return
	for w: Node3D in _wheels[i]:
		w.rotate_object_local(Vector3.UP, turned_)

func _set_on(i: int, cell: String) -> void:
	_sit(i, COLUMN[cell], cell[0] if cell[0] in ["M", "L"] else "M")

func _between(i: int, a: String, b: String, t: float) -> void:
	var road := a[0] if a[0] in ["M", "L"] else (b[0] if b[0] in ["M", "L"] else "M")
	_sit(i, lerpf(COLUMN[a], COLUMN[b], t), road)

# ---- building ----------------------------------------------------------

func _build() -> void:
	_measure()
	var m := Mold.new()
	Shell.station(m, size, {lower = "paint_teal", upper = "paint_cream", trim = "steel_dark", floor = "concrete", dado = 2.2, rib = 3.0, open = ["left", "right"]})
	_ends(m)
	_roof(m)
	_track(m)
	m.build(self, "Shell")
	_frame()
	if Coop.active and Coop.paired or for_two:
		yard = EngineYard.new()
		yard.name = "Yard"
		yard.puzzle = self
		add_child(yard)
	_rolling()
	_weighbridge()
	_signs()
	_things()
	_lights()
	# The yard's lamps end at its walls
	for lamp: LightFixture in find_children("*", "LightFixture", true, false):
		if lamp != _glow and not lamp.get_parent() in _vehicles:
			lamp.light.light_cull_mask &= ~YardBore.LAYER
	YardBore.ballast(self)
	YardBore.build(self)
	if yard:
		yard.fit()
	_weigh(true)

func _process(_delta: float) -> void:
	_weigh(false)

## The end walls, each with a mouth for the rails. They stay solid all along: what stands in the mouth is flush with them.
func _ends(m: Mold) -> void:
	for s: float in [-1.0, 1.0]:
		var face := Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * size.x * 0.5, 0, -size.z * 0.5))
		var mouth := s * (MIDDLE + size.z * 0.5)
		var half := size.z * 0.5
		var solids := m._solids.size()
		for part: Vector2 in [Vector2(-half, mouth - YardBore.WIDE * 0.5), Vector2(mouth + YardBore.WIDE * 0.5, half)]:
			Shell.wall(m, face * Transform3D(Basis.IDENTITY, Vector3((part.x + part.y) * 0.5, 0, 0)), part.y - part.x, size.y, "~paint_teal", "~paint_cream", "steel_dark", 2.2, 3.0)
		m._solids.resize(solids)
		m.grime = 0.1
		m.block("~paint_cream", Vector3(YardBore.WIDE, size.y - YardBore.HIGH, Shell.THICK), face * Transform3D(Basis.IDENTITY, Vector3(mouth, (size.y + YardBore.HIGH) * 0.5, -Shell.THICK * 0.5)), 0.0)
		m.block("steel_dark", Vector3(YardBore.WIDE, 0.09, 0.06), face * Transform3D(Basis.IDENTITY, Vector3(mouth, size.y - 0.045, 0)), 0.012)
		m.solid_box(Vector3(size.z + Shell.THICK * 2.0, size.y, Shell.THICK), face * Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5, -Shell.THICK * 0.5)))

func _roof(m: Mold) -> void:
	# Timber frames across, big enough to have been a ship. The third stands clear of the rails and of both mouths.
	m.grime = 0.3
	for z: float in [-2.4, -6.4, -12.0, -14.4]:
		for s: float in [-1.0, 1.0]:
			m.block("wood_dark", Vector3(0.34, 6.4, 0.34), Vector3(s * 11.75, 3.2, z), 0.03, true, &"wood")
			m.tube("wood_dark", [Vector3(s * 11.7, 4.2, z), Vector3(s * 8.6, 6.6, z)], 0.13, 6)
		m.block("wood_dark", Vector3(23.8, 0.42, 0.34), Vector3(0, 6.6, z), 0.03)

func _track(m: Mold) -> void:
	m.grime = 0.35
	# The rails run on under both end walls
	var first := (-12.0 - on_rails(0.0, "M").x) / ROLL
	var last := 3.0 + (12.0 - on_rails(3.0, "M").x) / ROLL
	for branch: String in ["M", "L"]:
		var from := -1.75 - 0.235 * floorf((-1.75 - first) / 0.235) if branch == "M" else 0.35
		var to := last if branch == "M" else 2.65
		var u := from
		while u <= to:
			var a := on_rails(u - 0.05, branch)
			var b := on_rails(u + 0.05, branch)
			m.block("wood_dark", Vector3(0.2, 0.08, 1.35), Transform3D(Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x)), (a + b) * 0.5 + Vector3(0, 0.055, 0)), 0.012)
			u += 0.235
	for branch: String in ["M", "L"]:
		for s: float in [-0.42, 0.42]:
			var line := []
			var start := first if branch == "M" else 0.0
			var end := last if branch == "M" else 3.0
			var steps := ceili((end - start) / 0.06)
			for i in steps + 1:
				var u := lerpf(start, end, float(i) / steps)
				var a := on_rails(u - 0.02, branch)
				var b := on_rails(u + 0.02, branch)
				var across := Vector3(-(b.z - a.z), 0, b.x - a.x).normalized()
				line.append((a + b) * 0.5 + across * s + Vector3(0, 0.135, 0))
			m.tube("steel", line, 0.032, 6)
	_stops(m)
	for id: String in ["PointsWest", "PointsEast"]:
		var u := 0.0 if id == "PointsWest" else 3.0
		var side := 1.0 if id == "PointsWest" else -1.0
		var p := on_rails(u, "M")
		var blade := Node3D.new()
		blade.name = id + "Blade"
		add_child(blade)
		_blades[id] = blade
		var b := Mold.new()
		for s: float in [-0.33, 0.33]:
			b.tube("steel", [p + Vector3(side * 0.1, 0.15, s), p + Vector3(side * 1.0, 0.15, s * 1.12)], [0.012, 0.03], 6)
		b.block("steel_dark", Vector3(0.07, 0.04, 1.5), p + Vector3(side * 0.25, 0.1, 0), 0.008)
		b.build(blade, "Mesh")
		# An arrow on a post says which way they lie, large enough to read from the frame.
		m.tube("steel_dark", [p + Vector3(0, 0, -2.0), p + Vector3(0, 2.3, -2.0)], 0.045, 10)
		var arrow := Node3D.new()
		arrow.name = id + "Arrow"
		arrow.position = p + Vector3(0, 2.3, -2.0)
		add_child(arrow)
		_arrows[id] = arrow
		var a := Mold.new()
		var shape := PackedVector2Array([Vector2(-0.55, -0.1), Vector2(0.15, -0.1), Vector2(0.15, -0.28), Vector2(0.62, 0.0), Vector2(0.15, 0.28), Vector2(0.15, 0.1), Vector2(-0.55, 0.1)])
		if side < 0.0:
			for i in shape.size():
				shape[i].x = -shape[i].x
		a.plate("paint_yellow", shape, 0.04, Transform3D(Basis(Vector3.RIGHT, -PI * 0.32), Vector3(0, 0.12, 0)), 0.006)
		a.drum("brass", 0.07, 0.1, Vector3(0, -0.02, 0), 14)
		a.build(arrow, "Mesh")

## Why the engine goes no further. At the gate a beam lies across the line in two posts beside the rails, to be lifted out for a train, with
## wheel stops clamped to the rails under it. On the closed road stands a buffer for good.
func _stops(m: Mold) -> void:
	for u: float in [-1.78, 5.78]:
		var p := on_rails(u, "M")
		var beside := 0.72 if u < 0.0 else 0.5
		m.block("wood_dark", Vector3(0.24, 0.3, 1.6), p + Vector3(0, 0.75, 0), 0.03, true)
		for s: float in [-beside, beside]:
			m.block("steel_dark", Vector3(0.12, 0.8, 0.12), p + Vector3(0, 0.42, s), 0.015)
			m.tube("steel_dark", [p + Vector3(0, 0.75, s), p + Vector3(signf(u) * 0.55, 0.05, s)], 0.04, 8)
	var gate := on_rails(-1.78, "M")
	for s: float in [-0.72, 0.72]:
		# The irons it lies in
		for x: float in [-0.13, 0.13]:
			m.block("cable_red", Vector3(0.025, 0.36, 0.13), gate + Vector3(x, 0.77, s), 0.006)
		m.block("cable_red", Vector3(0.285, 0.025, 0.13), gate + Vector3(0, 0.59, s), 0.006)
	for s: float in [-0.42, 0.42]:
		m.plate("cable_red", PackedVector2Array([Vector2(-0.3, 0.0), Vector2(0.16, 0.0), Vector2(0.1, 0.24), Vector2(0.02, 0.27)]), 0.11, Transform3D(Basis(Vector3.UP, PI), gate + Vector3(0, 0.13, s + 0.055)), 0.01)
		for z: float in [-0.09, 0.09]:
			m.block("steel_dark", Vector3(0.4, 0.13, 0.04), gate + Vector3(0.05, 0.12, s + z), 0.006)
	m.tube("steel_dark", [gate + Vector3(-0.02, 0.2, -0.78), gate + Vector3(-0.02, 0.2, 0.78)], 0.03, 10)

## Five handles on a raised frame with the whole yard in front of them.
func _frame() -> void:
	var m := Mold.new()
	m.grime = 0.3
	m.block("wood", Vector3(6.2, 0.1, 2.3), Vector3(0, FRAME.y - 0.05, -3.35), 0.012, true, &"wood")
	m.block("wood_dark", Vector3(6.2, 0.5, 0.08), Vector3(0, 0.25, -4.42), 0.012)
	for s: float in [-1.0, 1.0]:
		m.block("wood_dark", Vector3(0.08, 0.5, 2.3), Vector3(s * 3.06, 0.25, -3.35), 0.012)
	for i in 2:
		m.block("wood", Vector3(2.4, 0.08, 0.36), Vector3(0, 0.2 * (i + 1) - 0.04, -1.5 - 0.35 * i), 0.012, true, &"wood")
		for s: float in [-0.9, 0.9]:
			m.block("wood_dark", Vector3(0.1, 0.2 * i + 0.13, 0.3), Vector3(s, 0.1 * i + 0.065, -1.5 - 0.35 * i), 0.01)
	# The frame and its rail.
	m.block("steel_dark", Vector3(3.9, 0.62, 0.34), Vector3(0, FRAME.y + 0.31, -4.18), 0.03, true)
	m.block("brass", Vector3(3.96, 0.03, 0.4), Vector3(0, FRAME.y + 0.635, -4.18), 0.008)
	for s: float in [-1.0, 1.0]:
		for x: float in [2.1, 3.02]:
			m.tube("steel_dark", [Vector3(s * x, FRAME.y, -4.35), Vector3(s * x, FRAME.y + 1.0, -4.35)], 0.022, 8)
		m.tube("steel_dark", [Vector3(s * 3.02, FRAME.y, -2.32), Vector3(s * 3.02, FRAME.y + 1.0, -2.32)], 0.022, 8)
		m.tube("brass", [Vector3(s * 2.0, FRAME.y + 1.0, -4.35), Vector3(s * 3.05, FRAME.y + 1.0, -4.35), Vector3(s * 3.05, FRAME.y + 1.0, -2.3)], 0.024, 10)
		m.solid_box(Vector3(1.1, 1.1, 0.06), Vector3(s * 2.55, FRAME.y + 0.55, -4.35))
	m.build(self, "Frame")
	for row: Array in [["PointsWest", -1.55, "WEST POINTS"], ["Hook", 0.0, "HOOK"], ["PointsEast", 1.55, "EAST POINTS"]]:
		var lever := SlidePiece.new()
		lever.verb = "Hook on or let go" if row[0] == "Hook" else "Throw the points"
		lever.lean = 46.0
		lever.hinge = Vector3.LEFT
		lever.travel = Vector3.FORWARD * 0.5
		lever.tick_sound = &"clunk"
		lever.rest_sound = &""
		lever.pitch = 1.3
		lever.box = AABB(Vector3(-0.1, 0.05, -0.32), Vector3(0.2, 0.75, 0.64))
		lever.allowed = _free
		add_piece(lever, row[0], Vector3(row[1], FRAME.y + 0.6, -4.18))
		var l := Mold.new()
		l.block("steel", Vector3(0.035, 0.6, 0.06), Vector3(0, 0.32, 0), 0.008)
		l.tube("brass" if row[0] != "Hook" else "cable_red", [Vector3(0, 0.55, 0), Vector3(0, 0.78, 0)], [0.026, 0.03, 0.024], 12)
		l.ball("brass", 0.032, Vector3(0, 0.79, 0), 12)
		l.build(lever.body, "Lever")
		_plate(row[2], Vector3(row[1], FRAME.y + 0.36, -4.0))
		if row[0] == "Hook":
			_plate("DOWN HOLDS", Vector3(row[1], FRAME.y + 0.2, -4.0), 0.032)
	# The engine: a push plate each way, shaped like the way it goes.
	for row: Array in [["West", -0.78, -1.0], ["East", 0.78, 1.0]]:
		var key := KeyPiece.new()
		key.verb = "Drive the engine"
		key.tick_sound = &""
		key.give = Vector3(0, -0.035, 0)
		key.box = AABB(Vector3(-0.2, -0.05, -0.16), Vector3(0.4, 0.16, 0.32))
		add_piece(key, row[0], Vector3(row[1], FRAME.y + 0.7, -4.18))
		var k := Mold.new()
		var s: float = row[2]
		k.plate("paint_yellow", PackedVector2Array([Vector2(-0.17 * s, -0.06), Vector2(0.02 * s, -0.06), Vector2(0.02 * s, -0.13), Vector2(0.19 * s, 0), Vector2(0.02 * s, 0.13), Vector2(0.02 * s, 0.06), Vector2(-0.17 * s, 0.06)]), 0.035,
			Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.35), Vector3.ZERO), 0.008)
		k.tube("brass", [Vector3(0, 0, 0), Vector3(0, -0.08, 0)], 0.03, 12)
		k.build(key.body, "Arrow")
		key.pressed.connect(func(_k: KeyPiece) -> void:
			PuzzleSound.play(&"clunk", key.global_position, -8.0, 1.6)
			_go(int(s)))
		_plate("ENGINE", Vector3(row[1], FRAME.y + 0.36, -4.0))

func _plate(text: String, at_: Vector3, tall := 0.042) -> void:
	var m := Mold.new()
	m.block("ceramic", Vector3(text.length() * tall * 0.95 + 0.08, tall * 2.3, 0.012), at_, 0.003)
	m.build(self, "Plate")
	Shell.letters(self, text, tall, at_ + Vector3(0, 0, 0.0075))

## The engine and its two wagons, 2.4 m from coupling to coupling, noses along X.
func _rolling() -> void:
	for i in 3:
		var title: String = ["Engine", "FullWagon", "EmptyWagon"][i]
		var v: Node3D = yard.body(title) if yard else Node3D.new()
		v.name = title
		(yard if yard else self).add_child(v)
		_vehicles.append(v)
		var m := Mold.new()
		m.grime = 0.28
		# Frame, buffers, axles
		# For two the cab has its floor where the frame was, and small wheels under it
		var low: bool = yard and i == 0
		m.block("steel_dark", Vector3(0.92 if low else 1.96, 0.16, 0.8), Vector3(-0.52 if low else 0.0, 0.46, 0), 0.02)
		for s: float in [-1.0, 1.0]:
			m.tube("steel_dark", [Vector3(s * 0.95, 0.47, 0), Vector3(s * 1.14, 0.47, 0)], 0.05, 10)
			m.drum("steel", 0.13, 0.05, Mold.along(Vector3(s * (1.15 if s > 0 else 1.15), 0.47, 0), Vector3(s, 0, 0)), 18)
			for z: float in [-1.0, 1.0]:
				var w := Node3D.new()
				w.transform = Mold.along(Vector3(s * AXLE, 0.33, z * 0.42), Vector3(0, 0, z))
				if low and s > 0.0:
					w.transform = Mold.along(Vector3(AXLE, 0.248, z * 0.42), Vector3(0, 0, z)).scaled_local(Vector3.ONE * 0.55)
				v.add_child(w)
				_wheels[i].append(w)
				var wheel := Mold.new()
				wheel.lathe("steel", [Vector2(0, -0.03), Vector2(0.22, -0.03), Vector2(0.22, 0.0), Vector2(0.19, 0.005), Vector2(0.185, 0.05), Vector2(0.15, 0.05), Vector2(0.13, 0.03), Vector2(0.05, 0.03), Vector2(0.05, 0.07), Vector2(0, 0.07)], Vector3.ZERO, 24)
				for k in 4:
					wheel.block("steel_dark", Vector3(0.11, 0.02, 0.035), Transform3D(Basis(Vector3.UP, TAU * k / 4.0), Basis(Vector3.UP, TAU * k / 4.0) * Vector3(0.09, 0.035, 0)), 0.003)
				wheel.build(w, "Wheel")
		if i == 0:
			_engine(m, v)
		else:
			_wagon(m, i == 1)
		if not yard:
			m.solid_box(Vector3(2.2, 1.4, 1.2), Vector3(0, 0.75, 0))
		var built := m.build(v, "Mesh")
		for body: Node in built.find_children("*", "StaticBody3D", true, false):
			body.add_to_group(&"nav_ignore")
	for i in 3:
		_set_on(i, cells[i])
	_rumble = PuzzleSound.loop(&"engine_loop", _vehicles[0], -60.0, 8.0)

func _engine(m: Mold, v: Node3D) -> void:
	if yard:
		yard.engine_mesh(m)
	else:
		_small_engine(m)
	for s: float in [-1.0, 1.0]:
		var x := -0.98 if s < 0.0 else 0.98
		m.lathe("brass", [Vector2(0, 0), Vector2(0.07, 0.01), Vector2(0.1, 0.07), Vector2(0.105, 0.09), Vector2(0.085, 0.085)], Mold.along(Vector3(x - s * 0.03, 1.02, 0), Vector3(s, 0, 0)), 18)
		var eye := MeshInstance3D.new()
		var q := CylinderMesh.new()
		q.top_radius = 0.085
		q.bottom_radius = 0.085
		q.height = 0.01
		q.material = PuzzleLook.glow(Color("ffe2b0"), 4.0)
		eye.mesh = q
		eye.transform = Mold.along(Vector3(x + s * 0.045, 1.02, 0), Vector3(s, 0, 0))
		v.add_child(eye)
		var beam := LightFixture.new()
		beam.kind = "spot"
		beam.color = Color("ffe2b0")
		beam.energy = 2.2
		beam.reach = 9.0
		beam.shadow = "off"
		beam.position = Vector3(x + s * 0.1, 1.02, 0)
		beam.rotation = Vector3(0, -s * PI * 0.5, 0) + Vector3(PI * 0.5 - 0.2, 0, 0)
		v.add_child(beam)
		# Its hooks: up, it only pushes; down, it keeps hold.
		var hook := Node3D.new()
		hook.position = Vector3(s * 1.02, 0.62, 0)
		hook.rotation.y = 0.0 if s > 0.0 else PI
		v.add_child(hook)
		var arm := Node3D.new()
		hook.add_child(arm)
		_hooks.append(arm)
		var h := Mold.new()
		h.tube("cable_red", [Vector3.ZERO, Vector3(0.0, 0.32, 0)].map(func(p: Vector3) -> Vector3: return Vector3(p.y, 0, 0)), 0.03, 8)
		h.tube("cable_red", [Vector3(0.32, 0, 0), Vector3(0.36, -0.03, 0), Vector3(0.36, -0.12, 0)], 0.028, 8)
		h.build(arm, "Hook")

func _small_engine(m: Mold) -> void:
	# A small battery engine, yellow under the dirt, with a lamp at each end and a seat nobody is in.
	m.block("paint_yellow", Vector3(1.05, 0.62, 0.96), Vector3(-0.42, 0.86, 0), 0.05)
	m.block("paint_yellow", Vector3(0.36, 0.5, 0.96), Vector3(0.78, 0.8, 0), 0.05)
	m.block("steel_dark", Vector3(0.52, 0.06, 0.9), Vector3(0.36, 0.58, 0), 0.01)
	m.block("leather", Vector3(0.3, 0.09, 0.5), Vector3(0.3, 0.76, 0), 0.03)
	m.block("steel_dark", Vector3(0.24, 0.14, 0.4), Vector3(0.3, 0.65, 0), 0.01)
	for k in 5:
		m.block("steel_dark", Vector3(0.05, 0.3, 0.02), Vector3(-0.72 + k * 0.14, 0.88, 0.485), 0.004)
	m.block("paint_stripe", Vector3(0.02, 0.2, 0.9), Vector3(-0.96, 0.72, 0), 0.004)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.44, 0.44]:
			m.tube("steel_dark", [Vector3(0.36 + s * 0.42, 0.9, z), Vector3(0.36 + s * 0.38, 1.72, z)], 0.02, 8)
	m.block("steel_dark", Vector3(0.96, 0.04, 1.04), Vector3(0.36, 1.74, 0), 0.012)
	m.tube("brass", [Vector3(-0.35, 1.15, 0.25), Vector3(-0.35, 1.32, 0.25)], [0.02, 0.05], 12)

func _wagon(m: Mold, full: bool) -> void:
	var paint := "paint_red" if full else "paint_blue"
	# A hopper: sides that lean out, a rolled rim, straps.
	for s: float in [-1.0, 1.0]:
		m.block(paint, Vector3(1.8, 0.72, 0.05), Mold.turned(Vector3(0, 0.92, s * 0.47), 0, s * 12.0), 0.01)
		m.block(paint, Vector3(0.05, 0.72, 0.98), Mold.turned(Vector3(s * 0.88, 0.92, 0), 0, 0, -s * 6.0), 0.01)
		m.tube("steel_dark", [Vector3(-0.95, 1.28, s * 0.56), Vector3(0.95, 1.28, s * 0.56)], 0.03, 8)
		m.tube("steel_dark", [Vector3(s * 0.94, 1.28, -0.56), Vector3(s * 0.94, 1.28, 0.56)], 0.03, 8)
		for x: float in [-0.55, 0.0, 0.55]:
			m.block("steel_dark", Vector3(0.07, 0.7, 0.03), Mold.turned(Vector3(x, 0.92, s * 0.515), 0, s * 12.0), 0.006)
	m.block(paint, Vector3(1.75, 0.05, 0.85), Vector3(0, 0.57, 0), 0.01)
	if full:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for k in 46:
			var x := r.randf_range(-0.8, 0.8)
			var z := r.randf_range(-0.42, 0.42)
			var y := 1.16 + 0.26 * (1.0 - absf(x) / 0.9) * (1.0 - absf(z) / 0.6)
			var one := r.randf_range(0.14, 0.26)
			m.block("rock_prop", Vector3(one, one * 0.8, one * 0.9), Mold.turned(Vector3(x, y, z), r.randf() * 360.0, r.randf() * 90.0, r.randf() * 90.0), one * 0.22)

## West end: a plate in the floor, a dial as big as a door, and a gate that knows what a full wagon weighs.
func _weighbridge() -> void:
	var p := on_rails(-1.0, "M")
	var m := Mold.new()
	m.grime = 0.25
	m.block("floor_plate", Vector3(PLATE, 0.05, 2.3), p + Vector3(0, 0.065, 0), 0.008)
	m.block("paint_stripe", Vector3(0.08, 0.06, 2.4), p + Vector3(1.28, 0.07, 0), 0.004)
	m.tube("steel_dark", [p + Vector3(-0.2, 0, -2.1), p + Vector3(-0.2, 2.3, -2.1)], 0.09, 12)
	m.lathe("steel_dark", [Vector2(0.09, 0), Vector2(0.22, 0), Vector2(0.22, 0.05), Vector2(0.09, 0.1)], p + Vector3(-0.2, 0, -2.1), 18)
	# The gate, in the left wall, with something warm behind it.
	var g := Vector3(-11.96, 0, MIDDLE)
	for s: float in [-1.0, 1.0]:
		m.block("steel_dark", Vector3(0.26, 5.6, 0.18), g + Vector3(0.12, 2.8, s * 1.4), 0.02)
	m.block("steel_dark", Vector3(0.3, 0.22, 3.0), g + Vector3(0.12, 5.6, 0), 0.02)
	m.build(self, "Weighbridge")
	_dial = PressureDial.new()
	_dial.name = "Dial"
	_dial.radius = 0.62
	_dial.wanted = 6.0
	_dial.title = "TONS"
	_dial.position = p + Vector3(-0.2, 2.75, -2.05)
	_dial.rotation_degrees.y = 14
	add_child(_dial)
	_plate("WEIGHBRIDGE", p + Vector3(-0.2, 1.88, -2.005), 0.1)
	_gate = Node3D.new()
	_gate.name = "Gate"
	_gate.position = g
	add_child(_gate)
	var b := Mold.new()
	b.grime = 0.3
	for z in 9:
		b.tube("steel", [Vector3(0.12, 0.05, -1.2 + z * 0.3), Vector3(0.12, 2.6, -1.2 + z * 0.3)], 0.035, 8)
	for y: float in [0.25, 1.35, 2.45]:
		b.block("steel_dark", Vector3(0.09, 0.12, 2.6), Vector3(0.12, y, 0), 0.012)
	b.build(_gate, "Bars")
	_bore_doors(g)
	_closed_road(Vector3(11.96, 0, MIDDLE))
	_glow = Shell.light(self, g + Vector3(0.6, 1.4, 0), Color("ffb45e"), 0.01, 7.0)
	_glow.base_energy = 0.0

## Behind the gate, flush with the wall, for when it is up: two barred leaves that a train pushes open and nobody else does. Their bars
## stand behind those of the gate, so that together they hide little of the bore.
func _bore_doors(g: Vector3) -> void:
	var m := Mold.new()
	m.grime = 0.35
	for s: float in [-1.0, 1.0]:
		var c := g + Vector3(-0.1, 0, s * 0.645)
		for z: float in [-0.61, 0.61]:
			m.tube("steel_dark", [c + Vector3(0, 0.06, z), c + Vector3(0, 2.64, z)], 0.024, 8)
		for y: float in [0.25, 1.35, 2.45]:
			m.tube("steel_dark", [c + Vector3(0, y, -0.61), c + Vector3(0, y, 0.61)], 0.02, 8)
		for k in 5:
			m.tube("steel_dark", [c + Vector3(0, 0.25, -0.61 + (k + 1) * 0.2033), c + Vector3(0, 2.45, -0.61 + (k + 1) * 0.2033)], 0.011, 6, false)
		# Where the buffers meet them
		m.block("paint_stripe", Vector3(0.05, 0.12, 1.16), c + Vector3(0.03, 0.25, 0), 0.01)
		for y: float in [0.5, 2.1]:
			m.drum("steel_dark", 0.04, 0.16, c + Vector3(0, y, s * 0.64), 12)
	m.block("cable_red", Vector3(0.035, 0.07, 0.9), g + Vector3(-0.05, 1.35, 0), 0.008)
	_both(m.build(self, "BoreDoors"))

## East: timber round the mouth, a barred gate on a chain, and a red lamp over it.
func _closed_road(g: Vector3) -> void:
	var m := Mold.new()
	m.grime = 0.4
	for s: float in [-1.0, 1.0]:
		m.block("wood_dark", Vector3(0.3, 2.72, 0.28), g + Vector3(-0.1, 1.36, s * 1.42), 0.03)
		m.block("wood_dark", Vector3(0.12, 0.7, 0.2), Mold.turned(g + Vector3(-0.12, 2.42, s * 1.12), 0, s * 45.0), 0.015)
	m.block("wood_dark", Vector3(0.34, 0.32, 3.5), g + Vector3(-0.11, 2.86, 0), 0.03)
	for i in 3:
		m.block("wood", Vector3(0.05, 0.2, 3.1), Mold.turned(g + Vector3(-0.0, 3.13 + i * 0.215, 0.04 * (i - 1)), 0, 0.8 * (i - 1)), 0.008)
	for s: float in [-1.0, 1.0]:
		var c := g + Vector3(0.06, 0, s * 0.63)
		for y: float in [0.16, 1.3, 2.5]:
			m.block("steel_dark", Vector3(0.05, 0.09, 1.2), c + Vector3(0, y, 0), 0.008)
		for k in 8:
			m.block("rust", Vector3(0.03, 2.5, 0.045), c + Vector3(-0.02, 1.33, -0.56 + k * 0.16), 0.006)
		m.tube("steel_dark", [c + Vector3(0, 0.2, s * 0.55), c + Vector3(0, 2.46, -s * 0.55)], 0.018, 6)
	# A chain round the two middle bars, and its padlock
	for k in 14:
		var a := TAU * k / 14.0
		var link := Vector3(0.05 * sin(a), 1.12 - 0.05 * sin(a), 0.125 * cos(a))
		m.hoop("steel_dark", 0.026, 0.008, Transform3D(Basis.looking_at(Vector3(0.05 * cos(a), -0.05 * cos(a), -0.125 * sin(a))) * Basis(Vector3.BACK, PI * 0.5 * (k % 2)) * Basis.from_scale(Vector3(0.75, 1.0, 1.5)), g + Vector3(0.04, 0, 0) + link), 10, 5)
	m.block("brass", Vector3(0.04, 0.1, 0.085), g + Vector3(-0.012, 1.03, 0), 0.01)
	m.tube("steel", [g + Vector3(-0.012, 1.07, -0.025), g + Vector3(-0.012, 1.18, -0.02), g + Vector3(-0.012, 1.18, 0.02), g + Vector3(-0.012, 1.07, 0.025)], 0.008, 6, true, 3)
	_both(m.build(self, "ClosedRoad"))
	var red := LightFixture.new()
	red.name = "StopLamp"
	red.kind = "emergency"
	red.style = "steady"
	red.energy = 0.7
	red.reach = 3.2
	red.position = g + Vector3(-0.0, 4.05, 0)
	red.rotation.y = PI * 0.5
	add_child(red)

## In the light of the yard and of the bore.
func _both(built: Node3D) -> void:
	for part: GeometryInstance3D in built.find_children("*", "GeometryInstance3D", true, false):
		part.layers |= YardBore.LAYER

func _signs() -> void:
	var m := Mold.new()
	m.card("@yard_rule", Vector2(1.5, 1.0), Transform3D(Basis(Vector3.UP, PI), Vector3(3.0, 2.0, -0.012)))
	m.block("wood_dark", Vector3(1.6, 1.1, 0.02), Vector3(3.0, 2.0, 0.002), 0.004)
	m.card("@yard_level", Vector2(0.5, 0.36), Mold.turned(Vector3(2.55, FRAME.y + 0.82, -4.31), 0, -8))
	m.build(self, "Signs")

func _things() -> void:
	Shell.prop(self, "locker", Vector3(-5.0, 0, -0.32), 180.0, true)
	Shell.prop(self, "bench", Vector3(5.6, 0, -0.35), 180.0, true)
	Shell.prop(self, "crate_wood", Vector3(8.8, 0, -1.2), 12.0, true)
	Shell.prop(self, "crate_wood_small", Vector3(9.9, 0, -1.6), 40.0, true)
	Shell.prop(self, "barrel_group", Vector3(-9.8, 0, -2.0), 30.0, true)
	Shell.prop(self, "toolbox", Vector3(4.4, 0, -5.6), 20.0, true)
	Shell.prop(self, "cable_reel", Vector3(10.4, 0, -4.4), 70.0, true)
	Shell.prop(self, "crate_stack", Vector3(9.6, 0, -14.6), 5.0, true)
	Shell.prop(self, "rubble", Vector3(-9.5, 0, -14.6), 60.0)
	Shell.prop(self, "mug", Vector3(2.75, FRAME.y + 0.01, -2.6), 15.0)
	Shell.prop(self, "chair", Vector3(2.6, FRAME.y, -3.2), 160.0, true)
	Shell.prop(self, "helmet", Vector3(5.2, 0.47, -0.35), 200.0)
	# Along the far wall, everything a yard collects.
	Shell.prop(self, "workbench", Vector3(3.4, 0, -15.35), 0.0, true)
	Shell.prop(self, "drill_pipe_stack", Vector3(-3.6, 0, -15.1), 90.0, true)
	Shell.prop(self, "generator", Vector3(6.6, 0, -15.2), 0.0, true)
	Shell.prop(self, "barrel_teal", Vector3(0.9, 0, -15.4), 0.0, true)
	Shell.prop(self, "barrel_teal", Vector3(0.2, 0, -15.5), 70.0, true)
	Shell.prop(self, "gas_bottles", Vector3(-6.6, 0, -15.4), 10.0, true)
	Shell.prop(self, "hose_reel_wall", Vector3(-1.0, 1.7, -15.985), 0.0)
	Shell.prop(self, "sign_days", Vector3(0.6, 3.1, -15.985), 0.0)
	Shell.prop(self, "poster_tidy_shaft", Vector3(-7.4, 2.7, -15.985), 0.0)
	for x: float in [-5.0, 2.0, 8.0]:
		Shell.prop(self, "lamp_cage", Vector3(x, 3.6, -15.985), 0.0)
		Shell.light(self, Vector3(x, 3.4, -15.3), Color("ffb868"), 1.6, 5.5)
	for i in 3:
		Shell.strung(self, "string_lights", Vector3(-6.0 + i * 4.0, 3.9, -1.0), 0.0, 7.0)
	Shell.prop(self, "poster_deeper_together", Vector3(-2.6, 1.7, -0.002), 180.0)

func _lights() -> void:
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(-2.5, FRAME.y, -3.0)
	lamp.reach = 8.0
	lamp.energy = 3.0
	add_child(lamp)
	var rods := Mold.new()
	for x: float in [-6.6, 0.0, 6.6]:
		rods.tube("steel_dark", [Vector3(x, 6.34, MIDDLE), Vector3(x, 7.02, MIDDLE)], 0.016, 8)
		var hang := Shell.light(self, Vector3(x, 6.3, MIDDLE), Color("ffcf90"), 9.0, 12.0, x == 0.0, "spot")
		hang.angle = 56.0
		Shell.prop(self, "lamp_caged", Vector3(x, 6.35, MIDDLE))
	rods.build(self, "LampRods")
	Shell.light(self, Vector3(0, 4.6, -3.2), Color("ffd6a0"), 3.6, 11.0)
	for x: float in [-9.0, 9.0]:
		Shell.light(self, Vector3(x, 3.6, -13.0), Color("ffc890"), 4.2, 12.0)
	Shell.light(self, Vector3(7.5, 3.0, -2.0), Color("ffc78c"), 1.2, 6.0)

func stand_for(p: PuzzlePiece) -> Vector3:
	return Vector3(p.position.x, FRAME.y, -3.2)

## Every state there is, not a sample: each must have a way on, and following it must end at the gate.
func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	var bad: Array[String] = []
	_work_out()
	if _table.size() - 1 != _table.reachable:
		bad.append("%d of %d states have no way out" % [_table.reachable - _table.size() + 1, _table.reachable])
	var s := START + [0, 0, 0]
	var most := 0
	for i in moves:
		var all := choices(s)
		s = all[rng.randi() % all.size()][1]
		if s[1] == "W0":
			s = START + [0, 0, 0]
		if i % 10 == 0:
			var t := s
			var n := 0
			while t[1] != "W0" and n < 60:
				var what: String = _table[str(t)]
				for c: Array in choices(t):
					if c[0] == what:
						t = c[1]
						break
				n += 1
			most = maxi(most, n)
			if t[1] != "W0":
				bad.append("no way from %s" % [s])
				break
	print("     switchyard: all %d states can be solved; %d random moves, never more than %d from the gate" % [_table.reachable, moves, most])
	return bad

func views() -> Array:
	return [
		["frame", Vector3(0, 0.6, -2.9), 0.0, -7.0, ""],
		["yard", Vector3(4.8, 0, -6.0), 38.0, -4.0, ""],
		["wagons", Vector3(-1.4, 0, -6.2), 8.0, -8.0, ""],
		["bridge", Vector3(-5.5, 0, -6.6), 44.0, 6.0, ""],
		["done", Vector3(-2.0, 0.6, -3.4), 33.0, 0.0, "solve", 5.0],
	]
