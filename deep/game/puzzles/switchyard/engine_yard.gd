class_name EngineYard extends CoopPiece
# The Switchyard for two. The engine is driven from its cab, by whoever stands in it and holds a lever; its gauge tells what it
# pushes or pulls. The points are worked from the frame, on springs: they lie for the near road and are held over for the far one.
# The hook is a lever on the engine's nose, to be thrown by hand from the ground. Both wagons are under canvas and look alike.
# So whoever drives knows the load and how the points lie, for the signals face along the rails, and whoever is outside knows where
# everything stands, and has the points in hand while the engine goes over them.
# The yard itself, its cells and its rules are those of one player: SwitchyardPuzzle. Here the engine goes cell by cell for as
# long as the lever is held, and rolls to the end of the cell when it is let go.
# One player has no yard of this kind. Whoever is left alone, or lets Tully do it, gets the frame with all five handles: `one`.

## Floor of the cab and what is over the head of whoever stands in it.
const DECK := 0.4
const ROOF := 2.42
## Lower edge of the slits in the cab's ends. Eyes are at 2.04: through them one sees signals, and no wagon.
const SLIT := 2.06
## Where the covers of the wagons are roped down.
const ROPES: Array[float] = [-0.6, 0.0, 0.6]
const SIDES := ["PointsWest", "PointsEast"]
const POINT := ["P", "Q"]

var puzzle: SwitchyardPuzzle
## The host's word for all of it.
var one := false
## Who is on which cell when the present step is done; `way` is where to, 0 at rest, and `k` how much of the step is behind it.
var next: Array = SwitchyardPuzzle.START.duplicate()
var way := 0
var k := 0.0
var over := [false, false]
## How the points lie that something stands on; -1 while they are free.
var kept := [-1, -1]
var load := 0.0
## Counts every time it touched a wagon, and every time it could go no further.
var bumps := 0
var stops := 0
## Somebody is on the rails before it.
var blown := false

var _alone := 0.0
var _pace := 0.0
## Touched or stuck: the lever has to be let go first.
var _latch := false
var _first := 0
var _was: Array = []
var _covers: Array[Node3D] = []
var _signals: Array[Node3D] = []
var _posts: Array[Node3D] = []
var _holes: Node3D
var _hook := Interactable.new()
var _levers: Array[Handle] = []
var _drive: Array[Handle] = []
var _plates: Array[Node3D] = []
var _dial: PressureDial
var _seen: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF]
var _rolled := 0.0

## A lever of the cab. From the ground it can be seen and reached, but not held.
class CabLever extends Handle:
	var yard: EngineYard

	func prompt(player: Player) -> String:
		return super(player) if holder == player or yard.in_cab(player) else yard.puzzle.say("climb_in")

	func grab(player: Player) -> void:
		if yard.in_cab(player):
			super(player)

# ---- the truth ---------------------------------------------------------

func cells() -> Array:
	return puzzle.cells

## How a set of points lies at this moment.
func lies(i: int) -> int:
	return int(kept[i]) if kept[i] >= 0 else int(over[i])

## One cell further: [where all three are then, who moves]; nothing if there is no way on.
static func step(s: Array, dir: int, p: int, q: int, hooked: bool) -> Array:
	var chain := [0]
	var c: String = s[0]
	while true:
		var n := SwitchyardPuzzle.next_cell(c, dir, p, q)
		if n == "":
			return []
		if n not in s:
			break
		chain.append(s.find(n))
		c = n
	var behind := SwitchyardPuzzle.next_cell(s[0], -dir, p, q)
	var tail: int = s.find(behind) if hooked and behind != "" else -1
	var out := s.duplicate()
	for i: int in chain:
		out[i] = SwitchyardPuzzle.next_cell(s[i], dir, p, q)
	if tail >= 0:
		out[tail] = s[0]
	return [out, chain + ([tail] if tail >= 0 else []), chain.size()]

func hooked() -> bool:
	return puzzle.at("Hook") == 1

func in_cab(player: Player) -> bool:
	var at := engine().to_local(player.global_position)
	return at.x > -0.3 and at.x < 1.1 and absf(at.z) < 0.75 and at.y > DECK - 0.25 and at.y < DECK + 1.0

func engine() -> Node3D:
	return puzzle._vehicles[0]

func state() -> Variant:
	return [one, cells().duplicate(), next.duplicate(), way, snappedf(k, 0.001), over.duplicate(), kept.duplicate(), load, bumps, stops, blown, puzzle.at("Hook"), puzzle.helping]

func take(value: Variant, _now: bool) -> void:
	one = value[0]
	if not one:
		for i in 3:
			puzzle.cells[i] = value[1][i]
	next = value[2]
	way = value[3]
	k = value[4]
	over = value[5]
	kept = value[6]
	load = value[7]
	bumps = value[8]
	stops = value[9]
	blown = value[10]
	puzzle.helping = value[12]
	if not one:
		puzzle.piece("Hook").place(int(value[11]), false)
		puzzle.busy = way != 0

## Where everything stands is saved with the puzzle.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func run(delta: float) -> void:
	var here := Coop.together() or SwitchyardPuzzle.for_two
	_alone = 0.0 if here or Game.is_busy() else _alone + delta
	var alone := not here and (one or _alone >= CoopTale.ALONE)
	var want := alone or puzzle.helping or puzzle.is_solved
	if want != one and (want or not puzzle.busy):
		one = want
		if one:
			_to_one()
		else:
			_to_two()
	if one:
		return
	for i in 2:
		over[i] = hands(SIDES[i]) > 0
	_mind_points()
	var pull := _pulled()
	if way == 0:
		if pull == 0:
			_latch = false
		elif not _latch:
			_first = 0
			_set_off(pull)
	else:
		_roll(delta, pull)

## Only from the cab: the levers can be reached from the ground, but nobody drives it from there, or keeps the driver from it.
func _pulled() -> int:
	for i in 2:
		for slot: int in _held.get(["West", "East"][i], {}):
			var player := Pair.by_slot(slot)
			if player and in_cab(player):
				return -1 if i == 0 else 1
	return 0

## Points are held by whatever stands on them, or is on its way to or from them.
func _mind_points() -> void:
	for i in 2:
		if POINT[i] in cells() or way != 0 and POINT[i] in next:
			if kept[i] < 0:
				kept[i] = int(over[i])
		else:
			kept[i] = -1

func _set_off(dir: int) -> void:
	var go := step(cells(), dir, lies(0), lies(1), hooked())
	if go.is_empty():
		_latch = true
		_pace = 0.0
		way = 0
		stops += 1
		puzzle.busy = false
		return
	if _first and go[2] > _first:
		_latch = true
		_pace = 0.0
		way = 0
		bumps += 1
		puzzle.busy = false
		return
	_first = go[2]
	way = dir
	k = 0.0
	next = go[0]
	load = 0.0
	for i: int in go[1]:
		if i > 0:
			load += SwitchyardPuzzle.WEIGHT[i]
	_mind_points()
	puzzle.busy = true

func _roll(delta: float, pull: int) -> void:
	blown = _someone_ahead()
	# Heavy goes slowly, and is slow to start and to stop.
	var most := 1.75 - load * 0.09
	_pace = move_toward(_pace, 0.0 if blown else (1.0 if pull == way else 0.6), delta * ((4.0 if blown else 1.5) - load * 0.1))
	k += _pace * most * delta / SwitchyardPuzzle.ROLL
	if k < 1.0:
		_place()
		return
	k -= 1.0
	for i in 3:
		puzzle.cells[i] = next[i]
	var on := pull == way
	var dir := way
	way = 0
	_mind_points()
	puzzle._weigh(false)
	puzzle.changed.emit()
	if puzzle.cells[1] == "W0":
		on = false
	if on:
		_set_off(dir)
	if way == 0:
		k = 0.0
		_pace = 0.0
	puzzle.busy = way != 0
	_place()
	if way == 0:
		puzzle.check()

## A body on the rails before whatever is moving. Nobody is ever run over here.
func _someone_ahead() -> bool:
	var moving := []
	for i in 3:
		if next[i] != cells()[i]:
			moving.append(i)
	for p in Pair.players():
		if in_cab(p):
			continue
		for i: int in moving:
			var at := puzzle._vehicles[i].to_local(p.global_position)
			if at.x * way > 0.7 and at.x * way < 2.2 and absf(at.z) < 1.0 and at.y < 1.6:
				return true
	return false

func _place() -> void:
	for i in 3:
		if way != 0 and next[i] != cells()[i]:
			puzzle._between(i, cells()[i], next[i], k)
		else:
			puzzle._set_on(i, cells()[i])

## The frame of one player from here on. What was under way arrives.
func _to_one() -> void:
	if way != 0 and not puzzle.is_solved:
		for i in 3:
			puzzle.cells[i] = next[i] if k > 0.5 else cells()[i]
	way = 0
	k = 0.0
	_pace = 0.0
	blown = false
	_mind_points()
	over = [false, false]
	puzzle.busy = false
	_place()
	if puzzle.is_solved:
		return
	for i in 2:
		puzzle.piece(SIDES[i]).place(maxi(kept[i], 0), false)
	puzzle._weigh(false)
	puzzle.changed.emit()

func _to_two() -> void:
	_latch = true
	keep_points()

## What stands on points holds them as they lie. That is not in `over`, which is the hand of the moment: after a load it is told
## by the levers.
func keep_points() -> void:
	kept = [-1, -1]
	for i in 2:
		if POINT[i] in cells():
			kept[i] = puzzle.at(SIDES[i])
	next = cells().duplicate()

func _throw_hook(player: Player) -> void:
	if Coop.guest or one or way != 0 or puzzle.is_solved or in_cab(player):
		return
	puzzle.piece("Hook").place(1 - puzzle.at("Hook"), false)
	puzzle.changed.emit()

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	var now := [one, way, [lies(0), lies(1)], over.duplicate(), bumps, stops, blown, puzzle.at("Hook"), load]
	if now != _was:
		if _was:
			_tell_of(_was, now)
		_was = now
	var free := not one and not puzzle.is_solved
	for h: Handle in _levers + _drive:
		h.enabled = free
	_hook.enabled = free and way == 0
	_hook.verb = puzzle.say("unhook") if hooked() else puzzle.say("hook")
	if not puzzle.is_solved:
		for id: String in ["PointsWest", "PointsEast", "Hook", "West", "East"]:
			puzzle.piece(id).enabled = one
	for id: String in ["Hook", "West", "East"]:
		puzzle.piece(id).body.visible = one
	_holes.visible = not one
	if not one:
		for i in 2:
			puzzle.piece(SIDES[i]).place(lies(i), false)
	var ease := 1.0 - exp(-9.0 * delta)
	for i in 2:
		puzzle._arrows[SIDES[i]].visible = one
		puzzle._blades[SIDES[i]].visible = one
		_posts[i].visible = not one
		_signals[i].rotation.x = lerpf(_signals[i].rotation.x, PI if lies(i) else 0.0, 1.0 - exp(-12.0 * delta))
		var on := hands(["West", "East"][i]) > 0 if not Coop.guest else way == (-1 if i == 0 else 1)
		_plates[i].position.z = lerpf(_plates[i].position.z, -0.05 if on else 0.0, 1.0 - exp(-20.0 * delta))
	for c in _covers:
		c.scale.y = lerpf(c.scale.y, 0.0 if one else 1.0, ease)
		c.visible = c.scale.y > 0.05
	for h in puzzle._hooks:
		h.rotation.z = lerpf(h.rotation.z, -0.15 if hooked() else -1.2, 1.0 - exp(-14.0 * delta))
	_roll_wheels(delta)

## The wheels go by what is seen to move: on the other machine the bodies come from the host.
func _roll_wheels(delta: float) -> void:
	var fast := 0.0
	for i in 3:
		var v := puzzle._vehicles[i]
		if _seen[i] != Vector3.INF:
			var on := (v.position - _seen[i]).dot(v.basis.x)
			if absf(on) < 1.0:
				for w: Node3D in puzzle._wheels[i]:
					w.rotate_object_local(Vector3.UP, on / 0.19)
				if i == 0:
					fast = absf(on) / delta
					_rolled += absf(on)
		_seen[i] = v.position
	if _rolled > 1.2:
		_rolled = 0.0
		PuzzleSound.play(&"rail_joint", engine().global_position, -7.0, 1.0, 6.0)
	if one:
		return
	var loud := clampf(fast / 1.7, 0.0, 1.0)
	puzzle._rumble.volume_db = lerpf(puzzle._rumble.volume_db, lerpf(-34.0, -7.0, sqrt(loud)) if loud > 0.02 else -60.0, 1.0 - exp(-6.0 * delta))
	puzzle._rumble.pitch_scale = lerpf(puzzle._rumble.pitch_scale, 0.75 + 0.4 * loud - load * 0.02, 1.0 - exp(-6.0 * delta))

func _tell_of(was: Array, now: Array) -> void:
	var nose := engine().global_position
	if now[0] != was[0]:
		PuzzleSound.play(&"clunk", nose, -4.0, 0.8)
		puzzle._refresh(false)
		return
	for i in 2:
		if now[2][i] != was[2][i]:
			PuzzleSound.play(&"points", _posts[i].global_position + Vector3.DOWN * 2.5, 0.0, 1.0, 9.0)
		if now[3][i] != was[3][i]:
			PuzzleSound.play(&"clunk", _levers[i].global_position, -8.0, 1.3)
	if now[1] != 0 and was[1] == 0:
		PuzzleSound.play(&"engine_start", nose, -3.0, 1.0, 8.0)
	if now[4] != was[4]:
		PuzzleSound.play(&"wagon_touch", nose, -2.0, 1.0, 8.0)
		feel(0.2, 0.5, 0.2)
	elif now[5] != was[5]:
		PuzzleSound.play(&"stuck", nose, -2.0, 0.8, 7.0)
		feel(0.3, 0.1, 0.12)
	elif now[1] == 0 and was[1] != 0:
		PuzzleSound.play(&"clunk", nose, -8.0, 0.8, 7.0)
	if now[6] and not was[6]:
		PuzzleSound.play(&"toy_whistle", nose, 4.0, 0.42, 10.0)
	if now[7] != was[7]:
		PuzzleSound.play(&"wagon_touch", nose, -8.0, 1.4, 7.0)
	if now[8] != was[8]:
		_dial.reading = now[8]

# ---- building ----------------------------------------------------------

## The engine for two: a battery box, and behind it a cab one can stand in, open to the frame's side. Its ends are blind but for a
## slit under the roof.
func engine_mesh(m: Mold) -> void:
	m.block("paint_yellow", Vector3(0.86, 1.0, 0.96), Vector3(-0.52, 1.02, 0), 0.05)
	for n in 5:
		m.block("steel_dark", Vector3(0.05, 0.5, 0.02), Vector3(-0.84 + n * 0.1, 0.98, 0.485), 0.004)
	m.block("paint_stripe", Vector3(0.02, 0.2, 0.9), Vector3(-0.96, 0.72, 0), 0.004)
	m.tube("brass", [Vector3(-0.72, 1.5, 0.25), Vector3(-0.72, 1.7, 0.25)], [0.02, 0.05], 12)
	# Floor, with a tread along the open side
	m.block("floor_plate", Vector3(1.06, 0.06, 1.12), Vector3(0.42, DECK - 0.03, 0.02), 0.008)
	m.block("paint_stripe", Vector3(1.06, 0.065, 0.06), Vector3(0.42, DECK - 0.03, 0.57), 0.004)
	m.block("steel_dark", Vector3(1.0, 0.1, 0.9), Vector3(0.42, DECK - 0.11, 0), 0.01)
	# Ends, each with its slit; the far side; the roof
	for row: Array in [[0.93, DECK], [-0.09, 1.5]]:
		m.block("paint_yellow", Vector3(0.05, SLIT - float(row[1]), 1.06), Vector3(row[0], (SLIT + float(row[1])) * 0.5, 0), 0.01)
		m.block("steel_dark", Vector3(0.07, 0.03, 1.08), Vector3(row[0], SLIT, 0), 0.006)
		for z: float in [-0.51, 0.51]:
			m.block("steel_dark", Vector3(0.06, ROOF - DECK, 0.06), Vector3(row[0], (ROOF + DECK) * 0.5, z), 0.01)
	m.block("paint_yellow", Vector3(1.02, ROOF - DECK, 0.05), Vector3(0.42, (ROOF + DECK) * 0.5, -0.52), 0.01)
	m.block("paint_yellow", Vector3(1.3, 0.06, 1.24), Vector3(0.42, ROOF + 0.03, 0.02), 0.02)
	m.block("steel_dark", Vector3(0.94, 0.3, 0.12), Vector3(0.42, DECK + 0.95, -0.44), 0.02)
	m.tube("brass", [Vector3(0.92, DECK + 0.7, 0.55), Vector3(0.92, DECK + 1.5, 0.55)], 0.018, 8)
	m.tube("brass", [Vector3(-0.08, 1.55, 0.55), Vector3(-0.08, DECK + 1.6, 0.55)], 0.018, 8)

## A vehicle that carries whoever stands on it, on both machines.
func body(title: String) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.name = title
	b.sync_to_physics = false
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	b.set_meta(&"surface", &"metal")
	b.add_to_group(&"nav_ignore")
	if title == "Engine":
		_box(b, Vector3(0.9, 1.4, 0.98), Vector3(-0.53, 0.82, 0))
		_box(b, Vector3(1.06, 0.24, 1.14), Vector3(0.42, DECK - 0.12, 0.03))
		_box(b, Vector3(0.07, 1.94, 1.08), Vector3(0.94, 1.37, 0))
		_box(b, Vector3(0.07, 0.9, 1.08), Vector3(-0.11, 1.95, 0))
		_box(b, Vector3(1.06, 2.0, 0.07), Vector3(0.42, 1.4, -0.53))
		_box(b, Vector3(1.3, 0.08, 1.24), Vector3(0.42, ROOF + 0.04, 0.02))
	else:
		_box(b, Vector3(2.2, 1.75, 1.2), Vector3(0, 0.98, 0))
	return b

func _box(to: Node3D, size: Vector3, at: Vector3) -> void:
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	s.shape = shape
	s.position = at
	to.add_child(s)

## Once the yard stands: what is new for two.
func fit() -> void:
	_fit_cab()
	_fit_frame()
	_fit_signals()
	for i: int in [1, 2]:
		_fit_cover(puzzle._vehicles[i])
	follow(0.0)

func _fit_cab() -> void:
	var on := engine()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var x := 0.2 if i == 0 else 0.64
		var plate := Node3D.new()
		plate.name = "Push_%d" % i
		on.add_child(plate)
		_plates.append(plate)
		var m := Mold.new()
		m.plate("cable_red", PackedVector2Array([Vector2(-0.13 * s, -0.045), Vector2(0.02 * s, -0.045), Vector2(0.02 * s, -0.1), Vector2(0.15 * s, 0), Vector2(0.02 * s, 0.1), Vector2(0.02 * s, 0.045), Vector2(-0.13 * s, 0.045)]), 0.03, Transform3D(Basis.IDENTITY, Vector3(x, DECK + 0.96, -0.345)), 0.008)
		m.tube("brass", [Vector3(x, DECK + 0.96, -0.36), Vector3(x, DECK + 0.96, -0.44)], 0.025, 12)
		m.build(plate, "Mesh")
		var h := CabLever.new()
		h.yard = self
		h.name = ["West", "East"][i]
		h.verb = puzzle.say(["drive_west", "drive_east"][i])
		h.position = Vector3(x, DECK + 0.96, -0.32)
		on.add_child(h)
		_drive.append(h)
	_dial = PressureDial.new()
	_dial.name = "Load"
	_dial.radius = 0.15
	_dial.title = "TONS"
	_dial.position = Vector3(0.42, DECK + 1.4, -0.49)
	on.add_child(_dial)
	var lamp := Shell.light(on, Vector3(0.42, ROOF - 0.12, -0.2), Color("ffd08a"), 1.1, 3.0)
	lamp.name = "CabLamp"
	# The hook's lever, at the nose, where nobody in the cab gets at it
	_hook.name = "HookLever"
	_hook.position = Vector3(-0.86, 0.95, 0.56)
	_hook.extra_reach = 0.3
	_hook.used.connect(_throw_hook)
	on.add_child(_hook)
	var l := Mold.new()
	l.block("steel_dark", Vector3(0.12, 0.16, 0.04), Vector3(-0.86, 0.78, 0.5), 0.008)
	l.tube("cable_red", [Vector3(-0.86, 0.78, 0.53), Vector3(-0.86, 1.08, 0.58)], [0.018, 0.026], 10)
	l.ball("brass", 0.03, Vector3(-0.86, 1.1, 0.585), 12)
	l.build(on, "HookArm")

func _fit_frame() -> void:
	for i in 2:
		var h := Handle.new()
		h.name = SIDES[i]
		h.verb = puzzle.say("hold_points")
		h.extra_reach = 0.4
		h.position = puzzle.piece(SIDES[i]).position + Vector3(0, 0.6, 0.1)
		add_child(h)
		_levers.append(h)
	# Where three handles were
	_holes = Node3D.new()
	_holes.name = "Holes"
	add_child(_holes)
	var m := Mold.new()
	for x: float in [-0.78, 0.0, 0.78]:
		m.drum("steel", 0.06, 0.012, Vector3(x, SwitchyardPuzzle.FRAME.y + 0.65, -4.18), 18)
		m.drum("window_dark", 0.04, 0.014, Vector3(x, SwitchyardPuzzle.FRAME.y + 0.6505, -4.18), 18)
	m.build(_holes, "Mesh")

## A board over each set of points, edge on to the frame. It points to the road they lie for, whichever way one comes.
func _fit_signals() -> void:
	for i in 2:
		var p := puzzle.on_rails(0.0 if i == 0 else 3.0, "M") + Vector3(0, 0, -2.0)
		var post := Node3D.new()
		post.name = "Signal_%d" % i
		post.position = p + Vector3(0, 3.3, 0)
		add_child(post)
		_posts.append(post)
		var m := Mold.new()
		m.tube("steel_dark", [Vector3(0, -3.3, 0), Vector3(0, 0.5, 0)], 0.05, 10)
		m.drum("steel_dark", 0.44, 0.03, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.015, 0, 0)), 30)
		m.build(post, "Mesh")
		var arrow := Node3D.new()
		arrow.name = "Arrow"
		post.add_child(arrow)
		_signals.append(arrow)
		var shape := PackedVector2Array([Vector2(-0.34, -0.07), Vector2(0.06, -0.07), Vector2(0.06, -0.2), Vector2(0.38, 0.0), Vector2(0.06, 0.2), Vector2(0.06, 0.07), Vector2(-0.34, 0.07)])
		var glow := PuzzleLook.glow(Color("ffd27a"), 1.6)
		var a := Mold.new()
		for s: float in [-1.0, 1.0]:
			# Its nose to +Z, the near road
			a.plate("glow", shape, 0.02, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(s * 0.04, 0, 0)))
		a.build(arrow, "Mesh", {glow = glow})

func _fit_cover(on: Node3D) -> void:
	# The cloth of every other cover, bleached. It goes with the wagon, so its weave is measured on the wagon
	var canvas := (load("res://world/materials/tarp.tres") as ShaderMaterial).duplicate() as ShaderMaterial
	for p: Array in [["tint", Color("a3946f")], ["local_space", true], ["wetness", 0.0], ["roughness", 0.95], ["relief", 1.0], ["scale", 1.6]]:
		canvas.set_shader_parameter(p[0], p[1])
	var cover := Node3D.new()
	cover.name = "Canvas"
	cover.position.y = 0.52
	on.add_child(cover)
	_covers.append(cover)
	var cloth := MeshInstance3D.new()
	cloth.name = "Cloth"
	cloth.mesh = _cloth()
	cloth.material_override = canvas
	cover.add_child(cloth)
	var m := Mold.new()
	for x: float in ROPES:
		var rope: Array[Vector3] = []
		for k in 17:
			rope.append(_on_cloth(x, k / 16.0) * Vector3(1, 1, 1.012) + Vector3(0, 0.008, 0))
		m.tube("wood_dark", rope, 0.012, 6)
	m.build(cover, "Ropes")

## A point of the cover: x along the wagon, t over it from hem to hem. Drawn in at the ropes, slack between them.
static func _on_cloth(x: float, t: float) -> Vector3:
	var a := (t - 0.5) * PI
	var high := 1.0 - absf(t - 0.5) * 2.0
	# Nearly upright at the sides, round on top
	var p := Vector3(x, 1.34 * pow(cos(a), 0.62), 0.69 * signf(a) * pow(absf(sin(a)), 0.55))
	var near := 1.0
	for r: float in ROPES:
		near = minf(near, absf(x - r) / 0.3)
	var slack := smoothstep(0.0, 1.0, near)
	p.y -= 0.045 * slack * smoothstep(0.5, 1.0, high)
	p.z += signf(a) * (0.03 * slack + 0.018 * sin(x * 17.0 + signf(a) * 1.3) * (1.0 - high)) * smoothstep(1.0, 0.4, high)
	# The hem hangs unevenly
	p.y -= (0.03 + 0.025 * sin(x * 9.0 + signf(a))) * smoothstep(0.12, 0.0, high)
	return p

static func _cloth() -> ArrayMesh:
	const LONG := 40
	const ROUND := 36
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in LONG + 1:
		for k in ROUND + 1:
			var t := float(k) / ROUND
			# Dirt has come up from the hem
			st.set_color(Color(0, 0.1 + 0.5 * smoothstep(0.3, 0.0, 1.0 - absf(t - 0.5) * 2.0), 0, 1))
			st.add_vertex(_on_cloth(-1.01 + 2.02 * i / LONG, t))
	for i in LONG:
		for k in ROUND:
			var a := i * (ROUND + 1) + k
			var b := a + ROUND + 1
			for n: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(n)
	# Its two ends, folded in flat
	for s: float in [-1.0, 1.0]:
		var first := (LONG + 1) * (ROUND + 1) + (0 if s < 0.0 else ROUND + 2)
		st.set_smooth_group(1 if s < 0.0 else 2)
		st.set_color(Color(0, 0.25, 0, 1))
		st.add_vertex(Vector3(s * 1.0, 0.5, 0))
		for k in ROUND + 1:
			st.add_vertex(_on_cloth(s * 1.01, float(k) / ROUND))
		for k in ROUND:
			for n: int in ([first, first + k + 1, first + k + 2] if s < 0.0 else [first, first + k + 2, first + k + 1]):
				st.add_index(n)
		# And across from hem to hem: the colour of the wagon must not show
		for n: int in ([first, first + ROUND + 1, first + 1] if s < 0.0 else [first, first + 1, first + ROUND + 1]):
			st.add_index(n)
	st.generate_normals()
	return st.commit()
