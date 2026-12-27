class_name RailwayPuzzle extends QuietPuzzle
# The model village. Three little trains wait in a roundhouse; the turntable chooses which goes next. Books for the school,
# fish for the harbour, flour for the bakery. There are three sets of points, which may be set beforehand but lock as soon as
# a train is out; and every train throws the points behind it. So trains go left, right, left: the one that belongs on a side
# by itself has to go second. If anything is delivered wrongly they all come home and the points go back as they were set.
# For two, one drives in front and the other holds the points from behind the table: signal_frame.gd.

const BOOKS := 0
const FISH := 1
const FLOUR := 2
const NAMES := ["books", "fish", "flour"]
## Which train stands in which stall.
const STALLS := [FLOUR, FISH, BOOKS]
## Where each belongs. Places are 0 school, 1 harbour, 2 bakery, 3 the quarry, which is shut.
const HOME_OF := [0, 1, 2]
const BEGIN := [1, 1, 1]
const TOP := 0.82
const HUB := Vector3(-2.35, TOP, -5.7)
const DECK := 0.44
const CAR := 0.235
const FAN := 32.0
const POINTS := [Vector3(-0.95, TOP, -5.7), Vector3(0.55, TOP, -6.5), Vector3(0.55, TOP, -4.9)]
const ENDS := [Vector3(3.05, TOP, -7.0), Vector3(3.05, TOP, -6.0), Vector3(3.05, TOP, -5.4), Vector3(3.05, TOP, -4.4)]
const COLORS := ["paint_blue", "paint_red", "paint_yellow"]

## Set by a test that has both players on one machine.
static var for_two := false

## Only with two players.
var frame: SignalFrame
## [[train, place]...] in the order they left.
var sent: Array = []
## Points as they were when the first left.
var set_to: Array = BEGIN.duplicate()
var busy := false

var _trains: Array = [[], [], []]
var _paths: Array = []
var _deck := Node3D.new()
var _turn := 0.0
var _hum: AudioStreamPlayer3D
var _windows: StandardMaterial3D
var _wheel: Node3D
var _flags: Array[Node3D] = []
var _party := 0.0

# ---- the plan ----------------------------------------------------------

## Where a train goes with the points like this, and how they stand after it.
static func route(p: Array) -> Array:
	var after := p.duplicate()
	var side: int = p[0]
	var inner: int = p[1 + side]
	after[0] = 1 - side
	after[1 + side] = 1 - inner
	return [side * 2 + inner, after]

static func belongs(row: Array) -> bool:
	return HOME_OF[row[0]] == row[1]

## How the points must have been set for the trains to have gone where they are; best so that the others can still be sent
## right. `otherwise` if they cannot have been.
static func plan_for(rows: Array, otherwise: Array) -> Array:
	var found := otherwise
	for a in 8:
		var plan := [a & 1, a >> 1 & 1, a >> 2 & 1]
		var p := plan
		var left := [BOOKS, FISH, FLOUR]
		var well := true
		for row: Array in rows:
			var next := route(p)
			well = well and next[0] == row[1]
			p = next[1]
			left.erase(row[0])
		if well:
			found = plan
			if _can_finish(p, left):
				return plan
	return found

static func _can_finish(p: Array, left: Array) -> bool:
	var next := route(p)
	return left.is_empty() or left.any(func(t: int) -> bool: return HOME_OF[t] == next[0] and _can_finish(next[1], left.filter(func(o: int) -> bool: return o != t)))

func points_now() -> Array:
	if frame and not frame.one:
		return frame.points()
	var p := set_to.duplicate() if sent else [at("Points_0"), at("Points_1"), at("Points_2")]
	for i in sent.size():
		p = route(p)[1]
	return p

func _is_right() -> bool:
	return sent.size() == 3 and not busy and sent.all(func(row: Array) -> bool: return HOME_OF[row[0]] == row[1])

func next_move() -> Array:
	if busy:
		return []
	var p := set_to if sent else points_now()
	var order := [BOOKS, FLOUR, FISH] if p[1] == 0 else [FISH, FLOUR, BOOKS]
	if sent:
		for i in sent.size():
			if sent[i][0] != order[i] or HOME_OF[sent[i][0]] != sent[i][1]:
				return [piece("Home"), 0]
	else:
		if p[0] != 0:
			return [piece("Points_0"), 0]
		if p[2] != 0:
			return [piece("Points_2"), 0]
	if sent.size() >= 3:
		return []
	var stall := STALLS.find(order[sent.size()])
	if at("Turntable") != stall:
		return [piece("Turntable"), stall]
	return [piece("Send"), 0]

func _hint_branch() -> String:
	if frame and not frame.one:
		return "_d"
	return "_b" if sent else ""

func _more() -> Dictionary:
	return {sent = sent.duplicate(true), set_to = set_to.duplicate()}

func _more_back(data: Dictionary) -> void:
	busy = frame != null and not frame.one and frame.train >= 0
	sent = []
	for row: Array in data.get("sent", []):
		sent.append([int(row[0]), int(row[1])])
	set_to = data.get("set_to", BEGIN).map(func(v: Variant) -> int: return int(v))
	if data.is_empty() or sent:
		var p := points_now() if sent else BEGIN
		for i in 3:
			piece("Points_%d" % i).place(p[i], true)
	for t in 3:
		if not busy or t != frame.train:
			stand(t)

func _free(p: PuzzlePiece, _from: int, _to: int) -> bool:
	if frame and not frame.one:
		return not busy and p.name == "Turntable"
	return not busy and (sent.is_empty() or p.name == "Turntable")

# ---- running -----------------------------------------------------------

func _send() -> void:
	var t: int = STALLS[at("Turntable")]
	if busy or is_solved or sent.any(func(row: Array) -> bool: return row[0] == t):
		PuzzleSound.play(&"stuck", HUB + global_position, -12.0, 1.6)
		return
	if sent.is_empty():
		set_to = points_now()
	var now := points_now()
	var go: Array = route(now)
	sent.append([t, go[0]])
	busy = true
	changed.emit()
	PuzzleSound.play(&"toy_whistle", _trains[t][0].global_position, -6.0)
	await _run(t, go[0], false, now)
	if not busy or not is_inside_tree():
		return
	PuzzleSound.play(&"toy_bell", to_global(ENDS[go[0]]), -5.0 if HOME_OF[t] == go[0] else -14.0)
	if sent.size() == 3 and not _all_well():
		await get_tree().create_timer(1.0, false).timeout
		await _bring_home()
	busy = false
	_refresh(false)
	changed.emit()
	check()

func _all_well() -> bool:
	return sent.all(func(row: Array) -> bool: return HOME_OF[row[0]] == row[1])

func _call_home() -> void:
	if frame and not frame.one:
		if Coop.host:
			frame.recall()
		return
	if busy or is_solved or sent.is_empty():
		PuzzleSound.play(&"stuck", HUB + global_position, -12.0, 1.6)
		return
	busy = true
	await _bring_home()
	busy = false
	_refresh(false)
	changed.emit()

func _bring_home() -> void:
	var list := sent.duplicate()
	list.reverse()
	var back := set_to.duplicate()
	sent = []
	for i in 3:
		piece("Points_%d" % i).place(back[i], false)
	PuzzleSound.play(&"toy_click", HUB + global_position, -4.0)
	for row: Array in list:
		PuzzleSound.play(&"toy_whistle", _trains[row[0]][0].global_position, -12.0, 0.8)
		await _run(row[0], row[1], true, [])
		if not is_inside_tree():
			return

## One train out or home. The points it passes are thrown as its last wagon leaves them.
func _run(t: int, place: int, home: bool, p: Array) -> void:
	var path: Array = _paths[place]
	var end: float = path[1][-1] - CAR * 1.7
	var stall := _stall_angle(STALLS.find(t))
	var speed := 1.9 if home else 0.85
	var thrown := 0
	_hum.volume_db = -10.0
	var s := end if home else -1.02
	var goal := 0.0
	# Three parts: over the stall rails to the deck, round with the deck, and away.
	for part: int in ([2, 1, 0] if home else [0, 1, 2]):
		match part:
			0:
				goal = -1.02 if home else 0.0
				while absf(s - goal) > 0.001 and is_inside_tree():
					s = move_toward(s, goal, get_process_delta_time() * speed * 0.6)
					_put(t, s, null, stall)
					_hum.position = HUB
					await get_tree().process_frame
			1:
				PuzzleSound.play(&"turntable", HUB + global_position, -6.0)
				var k := 0.0
				while k < 1.0 and is_inside_tree():
					k = minf(k + get_process_delta_time() * (2.4 if home else 1.5), 1.0)
					var a := lerpf(0.0, stall, smoothstep(0, 1, k)) if home else lerpf(stall, 0.0, smoothstep(0, 1, k))
					_turn = a - _stall_angle(at("Turntable"))
					_deck.rotation.y = _turn
					_put(t, 0.0, null, a)
					await get_tree().process_frame
			2:
				goal = 0.0 if home else end
				if home:
					create_tween().tween_property(_deck, "rotation:y", -_stall_angle(at("Turntable")), 0.4)
				while absf(s - goal) > 0.001 and is_inside_tree():
					var near := clampf(minf(absf(s - goal) * 2.2, 1.0), 0.12, 1.0)
					s = move_toward(s, goal, get_process_delta_time() * speed * near)
					_put(t, s, path, 0.0)
					_hum.position = _trains[t][0].position
					if not home and thrown < 2 and s - CAR * 1.6 > path[2][thrown]:
						var which := 0 if thrown == 0 else 1 + int(place >= 2)
						piece("Points_%d" % which).place(1 - int(p[which]), false)
						PuzzleSound.play(&"toy_click", to_global(POINTS[which]), 0.0)
						thrown += 1
					await get_tree().process_frame
				if not home:
					create_tween().tween_property(_deck, "rotation:y", 0.0, 0.5)
	_hum.volume_db = -60.0

## For two: a train at `u` on its way, which is how far SignalFrame counts.
func show_run(t: int, u: float, place: int, moving: bool) -> void:
	var stall := _stall_angle(STALLS.find(t))
	var a := lerpf(stall, 0.0, smoothstep(0.0, SignalFrame.TURN, u))
	_put(t, minf(u, 0.0) + maxf(u - SignalFrame.TURN, 0.0), _paths[place] if u > SignalFrame.TURN else null, a)
	_deck.rotation.y = a - _stall_angle(at("Turntable"))
	_hum.volume_db = -10.0 if moving else -60.0
	_hum.position = _trains[t][0].position

## Nothing runs: quiet, and the deck back to the stall it is turned to.
func hush() -> void:
	_hum.volume_db = -60.0
	_deck.rotation.y = lerpf(_deck.rotation.y, 0.0, 0.1)

func road(place: int) -> Array:
	return _paths[place]

func car(t: int, i: int) -> Node3D:
	return _trains[t][i]

func _until_still() -> void:
	while busy and is_inside_tree():
		await get_tree().process_frame

static func _stall_angle(stall: int) -> float:
	return deg_to_rad((stall - 1) * FAN)

## Places engine and wagons. Middle of the train at `s` from the hub; on a road, or on the straight through the hub at an angle.
func _put(t: int, s: float, path: Variant, angle: float) -> void:
	for i in 3:
		var at_s := s + (1 - i) * CAR
		var p: Vector3
		var d: Vector3
		if path == null or at_s <= 0.0:
			d = Vector3(cos(angle), 0, -sin(angle))
			p = HUB + d * at_s
		else:
			p = _along(path, at_s)
			d = (_along(path, at_s + 0.03) - _along(path, at_s - 0.03)).normalized()
		var car: Node3D = _trains[t][i]
		car.position = p + Vector3(0, 0.022, 0)
		car.rotation.y = -atan2(d.z, d.x)

func stand(t: int) -> void:
	for row: Array in sent:
		if row[0] == t:
			_put(t, _paths[row[1]][1][-1] - CAR * 1.7, _paths[row[1]], 0.0)
			return
	_put(t, -1.02, null, _stall_angle(STALLS.find(t)))

static func _along(path: Array, s: float) -> Vector3:
	var far: PackedFloat32Array = path[1]
	var k := clampi(far.bsearch(s) - 1, 0, far.size() - 2)
	return (path[0][k] as Vector3).lerp(path[0][k + 1], clampf(inverse_lerp(far[k], far[k + 1], s), 0.0, 1.0))

func _refresh(now: bool) -> void:
	for f in _flags:
		var down := not sent.is_empty() and (not frame or frame.one)
		if now:
			f.rotation.x = 0.0 if down else -1.4
		else:
			create_tween().tween_property(f, "rotation:x", 0.0 if down else -1.4, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if _wheel and _party > 0.0:
		_wheel.rotate_z(delta * 0.5 * _party)

func _celebrate(now: bool) -> void:
	if now:
		_windows.emission_energy_multiplier = 3.0
		_party = 1.0
		return
	for i in 3:
		PuzzleSound.play(&"toy_whistle", to_global(ENDS[i]), -6.0)
		await get_tree().create_timer(0.35, false).timeout
	if not is_inside_tree():
		return
	create_tween().tween_property(_windows, "emission_energy_multiplier", 3.0, 1.6)
	create_tween().tween_property(self, "_party", 1.0, 3.0)
	for i in 5:
		PuzzleSound.play(&"toy_bell", to_global(Vector3(1.6, TOP + 0.6, -5.7)), -6.0, [1.0, 1.0, 1.5, 1.33, 1.0][i])
		await get_tree().create_timer(0.42, false).timeout

# ---- building ----------------------------------------------------------

func _build() -> void:
	for place in 4:
		var side := place / 2
		var a: Vector3 = POINTS[0]
		var b: Vector3 = POINTS[1 + side]
		var c: Vector3 = ENDS[place]
		var line := Mold.curve([HUB, HUB.lerp(a, 0.5), a, a.lerp(b, 0.5) + Vector3(0, 0, 0), b - Vector3(0.12, 0, 0), b + Vector3(0.25, 0, (c.z - b.z) * 0.12), Vector3(1.75, TOP, c.z), c], 12)
		var far := PackedFloat32Array([0.0])
		var pass_ := [0.0, 0.0]
		var fork := [0.0, 0.0]
		for i in line.size() - 1:
			far.append(far[-1] + (line[i] as Vector3).distance_to(line[i + 1]))
			if line[i].x <= a.x + 0.2:
				pass_[0] = far[-1]
			if line[i].x <= b.x + 0.2:
				pass_[1] = far[-1]
			if line[i].x <= a.x:
				fork[0] = far[-1]
			if line[i].x <= b.x:
				fork[1] = far[-1]
		_paths.append([line, far, pass_, fork])
	var m := Mold.new()
	Shell.station(m, size, {lower = "mat_lower-orange", upper = "paint_mint", trim = "wood_dark", floor = "wood", boards = true, surface = &"wood", dado = 1.2, rib = 0.0})
	m.build(self, "Shell")
	_table()
	_controls()
	_make_trains()
	for t in 3:
		stand(t)
	if Coop.active and Coop.paired or for_two:
		frame = SignalFrame.new()
		frame.name = "Frame"
		frame.puzzle = self
		add_child(frame)
	_village()
	_hall()

func _table() -> void:
	var m := Mold.new()
	m.grime = 0.05
	m.block("wood_dark", Vector3(7.7, 0.16, 4.1), Vector3(0, TOP - 0.1, -5.7), 0.02, true, &"wood")
	m.solid_box(Vector3(7.6, 0.7, 4.0), Vector3(0, 0.35, -5.7), &"wood")
	for x: float in [-3.5, -1.2, 1.2, 3.5]:
		for z: float in [-4.0, -7.4]:
			m.block("wood_dark", Vector3(0.14, 0.7, 0.14), Vector3(x, 0.35, z), 0.015)
	m.block("grass", Vector3(7.46, 0.03, 3.86), Vector3(0, TOP - 0.018, -5.7), 0.0)
	# Rails: sleepers and two bright lines for each road.
	var drawn := {}
	for path: Array in _paths:
		var last: float = path[1][-1]
		var s := DECK
		while s < last:
			var p := _along(path, s)
			var key := Vector3i(p * 26.0)
			if not drawn.has(key):
				drawn[key] = true
				var d := (_along(path, s + 0.02) - _along(path, s - 0.02)).normalized()
				m.block("wood_dark", Vector3(0.022, 0.012, 0.14), Transform3D(Basis(Vector3.UP, -atan2(d.z, d.x)), p + Vector3(0, 0.002, 0)), 0.002)
			s += 0.05
		_rails(m, func(q: float) -> Vector3: return _along(path, q), DECK, last)
	for k in 3:
		var a := _stall_angle(k)
		var d := Vector3(cos(a), 0, -sin(a))
		_rails(m, func(q: float) -> Vector3: return HUB + d * q, -1.45, -DECK)
		for i in 20:
			m.block("wood_dark", Vector3(0.022, 0.012, 0.14), Transform3D(Basis(Vector3.UP, a), HUB - d * (DECK + 0.03 + i * 0.05) + Vector3(0, 0.002, 0)), 0.002)
	# The roundhouse: a curved shed with a roof, and three doors.
	for k in 4:
		var a := deg_to_rad((k - 1.5) * FAN)
		var d := Vector3(cos(a), 0, -sin(a))
		m.block("brick", Vector3(0.72, 0.26, 0.03), Transform3D(Basis(Vector3.UP, a), HUB - d * 1.12 + Vector3(0, 0.13, 0)), 0.004)
	for k in 3:
		var a := _stall_angle(k)
		m.block("roof", Vector3(0.8, 0.03, 0.72), Transform3D(Basis(Vector3.UP, a), HUB - Vector3(cos(a), 0, -sin(a)) * 1.2 + Vector3(0, 0.275 + 0.012 * (k % 2), 0)), 0.006)
	for i in 4:
		m.lathe("brass", [Vector2(0.012, 0), Vector2(0.022, 0), Vector2(0.022, 0.012), Vector2(0.012, 0.012)], ENDS[i] + Vector3(-0.03, 0.03, 0), 10)
		m.block("paint_red", Vector3(0.03, 0.05, 0.14), ENDS[i] + Vector3(0.0, 0.03, 0), 0.004)
	m.lathe("steel_dark", [Vector2(DECK, 0.0), Vector2(DECK + 0.03, 0.0), Vector2(DECK + 0.03, 0.012), Vector2(DECK, 0.012)], HUB, 48)
	m.build(self, "Table", _paints())

func _rails(m: Mold, line: Callable, from: float, to: float) -> void:
	for side: float in [-0.042, 0.042]:
		var pts := []
		var n := maxi(int((to - from) / 0.06), 1)
		for i in n + 1:
			var q := lerpf(from, to, float(i) / n)
			var d: Vector3 = ((line.call(q + 0.01) as Vector3) - (line.call(q - 0.01) as Vector3)).normalized()
			pts.append((line.call(q) as Vector3) + Vector3(-d.z, 0, d.x) * side + Vector3(0, 0.015, 0))
		m.tube("steel", pts, 0.0045, 4)

static var _own := {}
static func _paints() -> Dictionary:
	if _own.is_empty():
		for row: Array in [["grass", "4f7a3a", 0.95], ["grass2", "6b8f45", 0.95], ["brick", "a5563c", 0.9], ["roof", "3f4650", 0.7], ["roof2", "a8452e", 0.8], ["wall1", "efe3c2", 0.9], ["wall2", "d8e2dc", 0.9], ["wall3", "efc9a0", 0.9], ["leaf", "39623a", 1.0], ["leaf2", "7d9a3c", 1.0], ["pond", "3f86a0", 0.08], ["skin", "e8c39a", 0.8], ["bread", "d9a55c", 0.9]]:
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color(row[1])
			paint.roughness = row[2]
			_own[row[0]] = paint
		_own.grass = PuzzleLook.green(Color("355428"), Color("7d8850"), 2.2, 0.55)
	return _own

func _controls() -> void:
	# The deck, turned by a wheel on the edge of the table that stands right in front of it.
	var t := TurnPiece.new()
	t.verb = "Turn the turntable"
	t.count = 3
	t.wraps = false
	t.axis = Vector3(0, 0.6, 0.8)
	t.step_degrees = 60.0
	t.from_degrees = -60.0
	t.tick_sound = &"turntable"
	t.rest_sound = &""
	t.extra_reach = 0.8
	t.box = AABB(Vector3(-0.2, -0.14, -0.14), Vector3(0.4, 0.3, 0.32))
	t.allowed = _free
	add_piece(t, "Turntable", Vector3(HUB.x, TOP - 0.02, -3.58))
	var m := Mold.new()
	var up := Mold.along(Vector3.ZERO, t.axis)
	m.hoop("brass", 0.17, 0.014, up, 36, 8)
	for i in 5:
		var a := TAU * i / 5.0
		m.tube("brass", [up * Vector3.ZERO, up * (Vector3(cos(a), 0, sin(a)) * 0.17)], 0.008, 6)
	m.drum("brass", 0.03, 0.03, up, 16)
	m.ball("wood", 0.024, up * Vector3(0, 0.02, -0.17), 12)
	m.build(t.body, "Wheel")
	_deck.name = "Deck"
	var seat := Node3D.new()
	seat.position = HUB
	add_child(seat)
	var spin := Node3D.new()
	seat.add_child(spin)
	spin.add_child(_deck)
	var d := Mold.new()
	d.drum("wood_dark", DECK - 0.012, 0.014, Vector3(0, -0.008, 0), 48)
	for s: float in [-0.042, 0.042]:
		d.tube("steel", [Vector3(-DECK + 0.02, 0.015, s), Vector3(DECK - 0.02, 0.015, s)], 0.0045, 4)
	d.plate("paint_yellow", PackedVector2Array([Vector2(-0.4, -0.03), Vector2(-0.32, 0), Vector2(-0.4, 0.03)]), 0.004, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.008, 0.09)))
	d.build(_deck, "Mesh")
	t.moved.connect(func(_p: PuzzlePiece) -> void: create_tween().tween_property(spin, "rotation:y", _stall_angle(t.value), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	ready.connect(func() -> void: spin.rotation.y = _stall_angle(t.value))
	start_at(t, 1)
	# Send, and home.
	for row: Array in [["Send", HUB.x + 0.85, "GO", "paint_yellow"], ["Home", HUB.x + 1.5, "ALL HOME", "paint_blue"]]:
		var key := KeyPiece.new()
		key.verb = "Send the train" if row[0] == "Send" else "Call every train home"
		key.give = Vector3(0, -0.03, 0)
		key.box = AABB(Vector3(-0.09, -0.04, -0.09), Vector3(0.18, 0.16, 0.18))
		key.extra_reach = 0.6
		add_piece(key, row[0], Vector3(row[1], TOP - 0.0, -3.72))
		var k := Mold.new()
		k.lathe(row[3], [Vector2(0, 0.075), Vector2(0.05, 0.07), Vector2(0.062, 0.05), Vector2(0.062, 0.02), Vector2(0, 0.02)], Vector3.ZERO, 24)
		k.build(key.body, "Button")
		var base := Mold.new()
		base.lathe("brass", [Vector2(0.085, 0), Vector2(0.085, 0.02), Vector2(0.068, 0.03), Vector2(0.06, 0.03)], Vector3.ZERO, 24)
		base.build(key, "Base")
		_plate(row[2], Vector3(row[1], TOP - 0.09, -3.645))
	(piece("Send") as KeyPiece).pressed.connect(func(_k: KeyPiece) -> void: _send())
	(piece("Home") as KeyPiece).pressed.connect(func(_k: KeyPiece) -> void: _call_home())
	_plate("WHO GOES NEXT", Vector3(HUB.x + 0.42, TOP - 0.09, -3.645))
	if not (Coop.active and Coop.paired or for_two):
		_plate("POINTS LOCK WHILE A TRAIN IS OUT", Vector3(0.95, TOP - 0.09, -3.645))
	# Points: a lever beside each, that lies the way the rails lead.
	for i in 3:
		var p := SlidePiece.new()
		p.verb = "Set the points"
		p.lean = -70.0
		p.hinge = Vector3.LEFT
		p.travel = Vector3(0, 0, 0.2)
		p.tick_sound = &"toy_click"
		p.rest_sound = &""
		p.extra_reach = 1.7
		p.allowed = _free
		p.box = AABB(Vector3(-0.09, -0.02, -0.15), Vector3(0.18, 0.24, 0.3))
		add_piece(p, "Points_%d" % i, POINTS[i] + Vector3(0.05, 0.0, 0.0) + Vector3(0, 0.03, 0))
		start_at(p, BEGIN[i])
		var l := Mold.new()
		l.block("brass", Vector3(0.02, 0.17, 0.012), Vector3(0, 0.1, 0), 0.003)
		l.plate("paint_yellow", Mold.disc(0.045, 18), 0.012, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.006, 0.2, 0)), 0.002)
		l.build(p.body, "Lever")
		var f := Node3D.new()
		f.position = POINTS[i] + Vector3(-0.12, 0.012, 0.12)
		add_child(f)
		_flags.append(f)
		var g := Mold.new()
		g.block("paint_red", Vector3(0.16, 0.012, 0.012), Vector3(0.08, 0.06, 0), 0.002)
		g.block("steel_dark", Vector3(0.012, 0.07, 0.012), Vector3(0, 0.03, 0), 0.002)
		g.build(f, "Bar")
	_hum = PuzzleSound.loop(&"toy_loop", self, -60.0, 1.6)

func _plate(text: String, at_: Vector3) -> void:
	var m := Mold.new()
	m.block("ceramic", Vector3(text.length() * 0.027 + 0.05, 0.062, 0.008), at_, 0.002)
	m.build(self, "Plate")
	Shell.letters(self, text, 0.026, at_ + Vector3(0, 0, 0.0055))

func _make_trains() -> void:
	for t in 3:
		# The boards have the colours of the trains. For two that would say where each belongs without a word.
		var paint: String = "paint_green" if Coop.active and Coop.paired or for_two else COLORS[t]
		for i in 3:
			var car := Node3D.new()
			car.name = "%s_%d" % [NAMES[t], i]
			add_child(car)
			_trains[t].append(car)
			var m := Mold.new()
			m.grime = 0.02
			m.block("steel_dark", Vector3(0.2, 0.02, 0.08), Vector3(0, 0.03, 0), 0.004)
			for x: float in [-0.06, 0.06]:
				for z: float in [-0.043, 0.043]:
					m.drum("steel", 0.022, 0.008, Mold.along(Vector3(x, 0.02, z), Vector3(0, 0, signf(z))), 14)
			if i == 0:
				m.drum(paint, 0.034, 0.13, Mold.along(Vector3(-0.04, 0.078, 0), Vector3.RIGHT), 18)
				m.block(paint, Vector3(0.075, 0.1, 0.086), Vector3(-0.062, 0.09, 0), 0.006)
				m.block("steel_dark", Vector3(0.09, 0.01, 0.1), Vector3(-0.062, 0.145, 0), 0.003)
				m.lathe("brass", [Vector2(0.008, 0), Vector2(0.01, 0.03), Vector2(0.017, 0.045), Vector2(0.012, 0.046)], Vector3(0.06, 0.105, 0), 12)
				m.ball("brass", 0.014, Vector3(0.015, 0.113, 0), 10)
			else:
				m.block(paint, Vector3(0.18, 0.045, 0.088), Vector3(0, 0.062, 0), 0.004)
				match t:
					BOOKS:
						for k in 6:
							m.block(["paint_red", "paint_green", "paint_cream"][k % 3], Vector3(0.022, 0.05, 0.06), Mold.turned(Vector3(-0.065 + k * 0.026, 0.1, 0), 0, 0, 4 * (k % 2)), 0.002)
					FISH:
						for k in 4:
							m.ball("steel", 0.017, Mold.turned(Vector3(-0.055 + k * 0.036, 0.094, 0.012 * (1 if k % 2 else -1)), 25 * (k - 1), 0, 90), 10, 2.0)
					FLOUR:
						for k in 3:
							m.ball("fabric_white", 0.03, Vector3(-0.055 + k * 0.055, 0.1, 0), 12, 0.95)
			m.build(car, "Mesh", _paints())

## A village that would fit in a wheelbarrow. Everyone in it is looking the same way.
func _village() -> void:
	var m := Mold.new()
	m.grime = 0.02
	_windows = PuzzleLook.glow(Color("ffc768"), 0.35, true)
	var own := _paints().duplicate()
	own["lit"] = _windows
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var free := func(p: Vector3, r: float) -> bool:
		if p.distance_to(HUB) < 1.75 + r and p.x < -1.6:
			return false
		for path: Array in _paths:
			for i in range(0, path[0].size(), 2):
				if (path[0][i] as Vector3).distance_to(p) < r + 0.1:
					return false
		for e: Vector3 in ENDS:
			if p.distance_to(e) < r + 0.42:
				return false
		return true
	var taken := []
	var put := func(r: float) -> Vector3:
		for tries in 200:
			var p := Vector3(rng.randf_range(-3.4, 3.4), TOP, rng.randf_range(-7.4, -4.05))
			if free.call(p, r) and taken.all(func(q: Array) -> bool: return (q[0] as Vector3).distance_to(p) > r + q[1]):
				taken.append([p, r])
				return p
		return Vector3.INF
	# Church, pond, wheel, then houses, trees and people wherever there is room.
	var pond := Vector3(-0.55, TOP, -7.0)
	taken.append([pond, 0.4])
	m.drum("pond", 0.34, 0.006, pond + Vector3(0, -0.003, 0), 28, 0.001)
	var fair := Vector3(-0.3, TOP, -4.45)
	taken.append([fair, 0.42])
	for z: float in [-0.05, 0.05]:
		for s: float in [-1.0, 1.0]:
			m.tube("steel", [fair + Vector3(0, 0.36, z), fair + Vector3(s * 0.16, 0, z)], 0.006, 6)
	_wheel = Node3D.new()
	_wheel.position = fair + Vector3(0, 0.36, 0)
	add_child(_wheel)
	var w := Mold.new()
	w.hoop("paint_red", 0.29, 0.007, Mold.along(Vector3.ZERO, Vector3.BACK), 40, 6)
	for i in 10:
		var a := TAU * i / 10.0
		w.tube("steel", [Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.29], 0.003, 5)
		w.ball("lit", 0.012, Vector3(cos(a), sin(a), 0) * 0.29, 8)
		w.block(COLORS[i % 3], Vector3(0.034, 0.03, 0.04), Vector3(cos(a), sin(a), 0) * 0.31, 0.004)
	w.build(_wheel, "Wheel", own)
	# Fields, ploughed in rows.
	for i in 5:
		var p: Vector3 = put.call(0.27)
		if p == Vector3.INF:
			continue
		var turn := rng.randf_range(-20, 20)
		m.block("bread" if i % 2 else "grass2", Vector3(0.44, 0.008, 0.3), Mold.turned(p, turn), 0.002)
		for k in 7:
			m.block("leaf2" if i % 2 else "leaf", Vector3(0.42, 0.014, 0.016), Mold.turned(p, turn) * Transform3D(Basis.IDENTITY, Vector3(0, 0.004, -0.126 + k * 0.042)), 0.002)
	for i in 15:
		var p: Vector3 = put.call(0.2)
		if p == Vector3.INF:
			continue
		var turn := [0.0, 90.0, 180.0, 270.0][rng.randi() % 4] as float
		var box := Vector3(rng.randf_range(0.17, 0.26), rng.randf_range(0.13, 0.2), 0.15)
		var xf := Mold.turned(p, turn + rng.randf_range(-6, 6))
		_house(m, xf, box, "wall%d" % (1 + i % 3), "roof2" if i % 3 else "roof")
	var hill: Vector3 = Vector3(-3.15, TOP, -7.1)
	m.lathe("grass2", [Vector2(0.62, 0), Vector2(0.5, 0.1), Vector2(0.3, 0.22), Vector2(0.12, 0.28), Vector2(0, 0.29)], hill, 24, 70.0)
	_house(m, Mold.turned(hill + Vector3(0, 0.27, 0), 20), Vector3(0.16, 0.16, 0.11), "wall1", "roof")
	m.lathe("roof", [Vector2(0.05, 0), Vector2(0, 0.2)], hill + Vector3(0.09, 0.45, 0.02), 4)
	for i in 46:
		var p: Vector3 = put.call(0.07)
		if p == Vector3.INF:
			break
		var tall := rng.randf_range(0.13, 0.28)
		m.tube("wood_dark", [p, p + Vector3(0, tall * 0.4, 0)], 0.008, 5)
		m.lathe("leaf" if i % 3 else "leaf2", [Vector2(0.0, 0.0), Vector2(tall * 0.27, 0.02), Vector2(tall * 0.16, tall * 0.42), Vector2(0, tall * 0.85)], p + Vector3(0, tall * 0.22, 0), 9, 70.0)
	for i in 26:
		var p: Vector3 = put.call(0.035)
		if p == Vector3.INF:
			break
		m.tube(COLORS[i % 3], [p, p + Vector3(0, 0.035, 0)], [0.012, 0.008], 7)
		m.ball("skin", 0.009, p + Vector3(0, 0.045, 0), 8)
		m.block("skin", Vector3(0.003, 0.003, 0.006), p + Vector3(0, 0.045, 0.01), 0.0)
	# Stations at the four ends, each with what it wants painted on a board one can read from the wheel.
	for i in 4:
		var e: Vector3 = ENDS[i] + Vector3(-0.28, 0, 0.21 if i % 2 else -0.21)
		m.block("concrete", Vector3(0.62, 0.03, 0.12), e + Vector3(0, 0.015, 0), 0.004)
		_house(m, Mold.turned(e + Vector3(0.16, 0.03, -0.0), 0 if i % 2 else 0), Vector3(0.24, 0.12, 0.1), "wall%d" % (1 + i % 3), "roof2")
		var post: Vector3 = ENDS[i] + Vector3(0.3, 0, 0)
		m.tube("brass", [post, post + Vector3(0, 0.26, 0)], 0.007, 6)
		if frame:
			frame.add_board(post + Vector3(0.0, 0.34, 0.0), "@rail_%s" % ["school", "harbour", "bakery", "quarry"][i])
			continue
		m.card("@rail_%s" % ["school", "harbour", "bakery", "quarry"][i], Vector2(0.52, 0.24), Mold.turned(post + Vector3(0.0, 0.34, 0.0), -30, -14), false)
		m.block("wood_dark", Vector3(0.54, 0.26, 0.012), Mold.turned(post + Vector3(0.0, 0.34, 0.0), -30, -14) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)), 0.003)
	m.build(self, "Village", own)

func _house(m: Mold, xf: Transform3D, box: Vector3, wall: String, roof: String) -> void:
	m.block(wall, box, xf * Transform3D(Basis.IDENTITY, Vector3(0, box.y * 0.5, 0)), 0.002)
	var slope := PackedVector2Array([Vector2(-box.z * 0.62, 0), Vector2(box.z * 0.62, 0), Vector2(0, box.z * 0.55)])
	m.plate(roof, slope, box.x * 1.08, xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-box.x * 0.54, box.y, 0)))
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.28, 0.28]:
			m.block("lit", Vector3(0.032, 0.036, 0.004), xf * Transform3D(Basis.IDENTITY, Vector3(x * box.x, box.y * 0.62, s * box.z * 0.5)), 0.0)
	m.block("wood_dark", Vector3(0.032, 0.06, 0.004), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, box.z * 0.5)), 0.0)
	m.block(roof, Vector3(0.025, 0.07, 0.025), xf * Transform3D(Basis.IDENTITY, Vector3(box.x * 0.3, box.y + box.z * 0.45, 0)), 0.002)

func _hall() -> void:
	for i in 5:
		Shell.prop(self, "chair", Vector3(-4.6 + i * 0.75, 0, -1.2 - 0.05 * (i % 2)), 180.0 + (i % 3 - 1) * 7.0, true)
	Shell.prop(self, "bench", Vector3(5.2, 0, -9.5), 0.0, true)
	Shell.prop(self, "bench", Vector3(-4.8, 0, -9.5), 0.0, true)
	Shell.prop(self, "plant_pots", Vector3(6.3, 0, -8.9), 0.0)
	Shell.prop(self, "shelf", Vector3(6.6, 0, -4.2), -90.0, true)
	Shell.strung(self, "string_lights", Vector3(-6.9, 4.3, -3.4), 0.0, 5.0)
	Shell.strung(self, "string_lights", Vector3(0.6, 4.3, -3.4), 0.0, 5.0)
	Shell.strung(self, "string_lights", Vector3(-6.9, 4.3, -8.0), 0.0, 5.0)
	Shell.strung(self, "string_lights", Vector3(0.6, 4.3, -8.0), 0.0, 5.0)
	Shell.prop(self, "poster_family", Vector3(-3.4, 2.0, -9.98), 0.0)
	Shell.prop(self, "poster_deeper_together", Vector3(3.2, 2.0, -9.98), 0.0)
	Shell.prop(self, "table_mess", Vector3(-6.2, 0, -5.2), 90.0, true)
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(3.55, TOP - 0.02, -3.85)
	lamp.reach = 8.0
	add_child(lamp)
	for x: float in [-2.2, 1.6]:
		var s := Shell.light(self, Vector3(x, 4.4, -4.9), Color("ffe6b8"), 5.0, 7.0, true, "spot")
		s.angle = 52.0
	for p: Vector3 in [Vector3(-5.0, 3.4, -3.0), Vector3(5.0, 3.4, -3.0), Vector3(0, 3.5, -7.6)]:
		Shell.light(self, p, Color("ffd9a0"), 3.4, 9.0)

func stand_for(p: PuzzlePiece) -> Vector3:
	if String(p.name).begins_with("Points"):
		return Vector3(p.position.x, 0, -3.2) if p.position.z > -6.0 else Vector3(p.position.x, 0, -8.25)
	return Vector3(p.position.x, 0, -3.0)

## All forty-eight plans and every half-finished one, in the model; then random pressing of everything.
func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	var bad: Array[String] = []
	var good := 0
	for a in 8:
		for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
			var p := [a & 1, a >> 1 & 1, a >> 2 & 1]
			var well := true
			for t: int in order:
				var r := route(p)
				well = well and HOME_OF[t] == r[0]
				p = r[1]
			good += int(well)
	print("     railway: %d of 48 plans deliver everything" % good)
	if good != 2:
		bad.append("expected two right plans, found %d" % good)
	for i in mini(moves, 300):
		var p: PuzzlePiece = pieces[rng.randi() % pieces.size()]
		if p is KeyPiece:
			(p as KeyPiece).press()
		else:
			p.try_value(rng.randi() % p.count)
		if rng.randf() < 0.25:
			await _until_still()
		if is_solved:
			reset_after_test()
	for i in 40:
		await _until_still()
		if is_solved:
			break
		var move := next_move()
		if move:
			await make_move(move)
		else:
			await get_tree().process_frame
	if not is_solved:
		bad.append("lost after random pressing: %s" % [save_state()])
	return bad

func reset_after_test() -> void:
	is_solved = false
	for p in pieces:
		p.enabled = true
	reset()

func views() -> Array:
	return [
		["table", Vector3(0.0, 0, -2.5), 0.0, -17.0, ""],
		["wheel", Vector3(-2.2, 0, -2.85), 4.0, -32.0, ""],
		["ends", Vector3(1.9, 0, -3.1), -28.0, -30.0, ""],
		["running", Vector3(-0.7, 0, -3.1), 0.0, -30.0, "send_one", 3.0],
		["hall", Vector3(5.0, 0, -8.4), 130.0, -8.0, ""],
		["done", Vector3(1.0, 0, -2.8), 5.0, -22.0, "solve", 5.0],
	]

func send_one() -> void:
	(piece("Send") as KeyPiece).press()
