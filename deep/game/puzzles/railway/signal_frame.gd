class_name SignalFrame extends CoopPiece
# The model village for two. In front, as for one: the turntable and GO, which now has to be held; the freight is under canvas
# and chalked on a slate over each stall, which faces the front. Behind the table: a lever for each set of points, on a spring,
# and the boards at the four ends, which face this way. Whoever drives knows what a train carries and not where it belongs;
# whoever has the levers knows the opposite. A train that ends up wrong comes home by itself, the others stay.
# One player has no frame. Whoever is left alone, or lets Tully do it, gets the railway of one player: `one`.
#
# How far a train has come is one number, `u`: below 0 on the rails of its stall, then TURN for the deck coming round, then
# metres from the hub. Which way it goes is settled at each set of points as the engine gets there.

const TURN := 1.0
const START := -1.02
const BACK := -7.74
## Where the levers stand along the back of the table: too far apart to hold one and reach the next.
const LEVERS := [-1.9, 0.5, 2.75]
## In front of the engine's middle by this much a set of points can no longer be changed.
const NOSE := 0.22

var puzzle: RailwayPuzzle
## The host's word for all of it.
var one := false
var rest: Array = RailwayPuzzle.BEGIN.duplicate()
var over := [false, false, false]
var train := -1
var u := START
var side := -1
var inner := -1
var passed := 0
var home := false
var go := false

var _alone := 0.0
var _pace := 0.0
var _wait_home := 0.0
var _shown := START
var _was: Array = []
var _covers: Array[Node3D] = []
var _boards: Array[Node3D] = []
var _slates: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _arrows: Array[Node3D] = []
var _handles: Array[Handle] = []
var _go := Handle.new()

# ---- the truth ---------------------------------------------------------

## How a set of points lies at this moment.
func lies(i: int) -> int:
	if side >= 0 and i == 0 and passed < 1:
		return side
	if inner >= 0 and i == 1 + side and passed < 2:
		return inner
	return 1 - int(rest[i]) if over[i] else int(rest[i])

func points() -> Array:
	return [lies(0), lies(1), lies(2)]

## The end the train out there would come to if nobody touched anything more.
func place() -> int:
	var s := side if side >= 0 else lies(0)
	return s * 2 + (inner if inner >= 0 else lies(1 + s))

func state() -> Variant:
	return [one, rest.duplicate(), over.duplicate(), train, snappedf(u, 0.001), side, inner, passed, home, go, puzzle.helping, puzzle.sent.duplicate(true)]

func take(value: Variant, now: bool) -> void:
	one = value[0]
	rest = value[1]
	over = value[2]
	train = value[3]
	u = value[4]
	side = value[5]
	inner = value[6]
	passed = value[7]
	home = value[8]
	go = value[9]
	puzzle.helping = value[10]
	if not one and puzzle.sent != value[11]:
		puzzle.sent = value[11]
		stand()
	if not one:
		puzzle.busy = train >= 0
	if now:
		_shown = u

func save_state() -> Variant:
	return rest.duplicate()

func load_state(value: Variant) -> void:
	if value is Array and value.size() == 3:
		rest = value.map(func(v: Variant) -> int: return clampi(int(v), 0, 1))

func run(delta: float) -> void:
	# Whoever comes back after "Carrying on alone" finds the railway of one player, which their game has built
	var here := Coop.together() and Coop.paired or RailwayPuzzle.for_two
	_alone = 0.0 if here or Game.is_busy() else _alone + delta
	var alone := not here and (one or _alone >= CoopTale.ALONE)
	var want := alone or puzzle.helping or puzzle.is_solved
	if want != one and (want or not puzzle.busy):
		one = want
		if one:
			_to_one()
	if one:
		return
	# A game of one player's may have left trains standing where they do not belong.
	if not puzzle.sent.all(RailwayPuzzle.belongs):
		puzzle.sent = puzzle.sent.filter(RailwayPuzzle.belongs)
		stand()
	for i in 3:
		over[i] = hands("Lever_%d" % i) > 0
	var held := hands("Go") > 0
	if held and not go and train < 0:
		_start()
	go = held
	if train >= 0:
		_drive(delta)

func _start() -> void:
	var t: int = RailwayPuzzle.STALLS[puzzle.at("Turntable")]
	if puzzle.sent.any(func(row: Array) -> bool: return row[0] == t):
		return
	train = t
	u = START
	side = -1
	inner = -1
	passed = 0
	home = false
	_wait_home = 0.0
	puzzle.busy = true
	puzzle.changed.emit()

func _drive(delta: float) -> void:
	_pace = move_toward(_pace, 1.0 if go or home else 0.0, delta * 5.0)
	var speed := 1.9 if home else 0.85
	if u < 0.0:
		speed *= 0.6
	elif u < TURN:
		speed = 2.4 if home else 1.5
	if home:
		u = maxf(u - speed * _pace * delta, START)
		if u <= START:
			_done()
		return
	var road: Array = puzzle.road(place())
	var last: float = TURN + road[1][-1] - RailwayPuzzle.CAR * 1.7
	if u >= last:
		_arrived(delta)
		return
	var near := clampf((last - u) * 2.2, 0.12, 1.0) if u > TURN else 1.0
	u = minf(u + speed * near * _pace * delta, last)
	var s := u - TURN
	if side < 0 and s + RailwayPuzzle.CAR + NOSE > road[3][0]:
		side = lies(0)
	elif side >= 0 and inner < 0 and s + RailwayPuzzle.CAR + NOSE > road[3][1]:
		inner = lies(1 + side)
	# Thrown as the last wagon leaves them, as for one.
	if passed == 0 and side >= 0 and s - RailwayPuzzle.CAR * 1.6 > road[2][0]:
		passed = 1
		rest[0] = 1 - side
	elif passed == 1 and inner >= 0 and s - RailwayPuzzle.CAR * 1.6 > road[2][1]:
		passed = 2
		rest[1 + side] = 1 - inner

func _arrived(delta: float) -> void:
	if RailwayPuzzle.belongs([train, place()]):
		puzzle.sent.append([train, place()])
		puzzle.set_to = RailwayPuzzle.plan_for(puzzle.sent, puzzle.set_to)
		_done()
		return
	_wait_home += delta
	if _wait_home > 1.0:
		home = true
		_pace = 0.0

func _done() -> void:
	train = -1
	u = START
	home = false
	_pace = 0.0
	side = -1
	inner = -1
	passed = 0
	puzzle.busy = false
	puzzle.changed.emit()
	puzzle.check()

## ALL HOME: whichever is out on the line. What has arrived has arrived.
func recall() -> void:
	if train >= 0 and not home:
		home = true
		_pace = 0.0

## The rules of one player from here on. Trains that have arrived stay, if one player could have sent them so.
func _to_one() -> void:
	train = -1
	u = START
	side = -1
	inner = -1
	passed = 0
	home = false
	go = false
	over = [false, false, false]
	puzzle.busy = false
	if puzzle.is_solved:
		return
	puzzle.set_to = RailwayPuzzle.plan_for(puzzle.sent, []) if puzzle.sent else rest.duplicate()
	if puzzle.set_to.is_empty():
		puzzle.sent = []
		puzzle.set_to = rest.duplicate()
	var p := puzzle.set_to.duplicate()
	for row in puzzle.sent:
		p = RailwayPuzzle.route(p)[1]
	for i in 3:
		puzzle.piece("Points_%d" % i).place(p[i], false)
	stand()
	puzzle.changed.emit()

## Every train where it stands when nothing runs.
func stand() -> void:
	for t in 3:
		if t != train:
			puzzle.stand(t)

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	var now := [one, train, home, go, points(), puzzle.sent.size(), over.duplicate()]
	if now != _was:
		if _was:
			_tell_of(_was, now)
		_was = now
	for i in 3:
		_handles[i].enabled = not one
	_go.enabled = not one and not home
	if not puzzle.is_solved:
		puzzle.piece("Send").enabled = one
		# Beside GO: a glance at them with the key held down must not work them
		for near: String in ["Home", "Turntable"]:
			puzzle.piece(near).enabled = one or not go
		for i in 3:
			puzzle.piece("Points_%d" % i).enabled = one
	var ease := 1.0 - exp(-9.0 * delta)
	for i in 3:
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, deg_to_rad(-34.0 if over[i] else 24.0), 1.0 - exp(-16.0 * delta))
		if not one:
			puzzle.piece("Points_%d" % i).place(lies(i), false)
		# Place 0 leads to the back.
		_arrows[i].rotation.z = lerpf(_arrows[i].rotation.z, deg_to_rad(35.0 if puzzle.at("Points_%d" % i) else -35.0), 1.0 - exp(-14.0 * delta))
	for b in _boards:
		b.rotation.y = lerpf(b.rotation.y, 0.0 if one else deg_to_rad(-120.0), ease)
	for c in _covers:
		c.scale.y = lerpf(c.scale.y, 0.0 if one else 1.0, ease)
		c.visible = c.scale.y > 0.05
	if not one:
		var key := puzzle.piece("Send")
		key.body.position.y = lerpf(key.body.position.y, -0.03 if go else 0.0, 1.0 - exp(-20.0 * delta))

func _tell_of(was: Array, now: Array) -> void:
	if now[0] != was[0]:
		if one:
			puzzle.piece("Send").body.position.y = 0.0
			puzzle._refresh(false)
			puzzle.hush()
		PuzzleSound.play(&"toy_click", puzzle.to_global(RailwayPuzzle.HUB), -4.0)
		return
	if now[4] != was[4]:
		for i in 3:
			if now[4][i] != was[4][i]:
				PuzzleSound.play(&"toy_click", puzzle.to_global(RailwayPuzzle.POINTS[i]), 0.0)
	for i in 3:
		if now[6][i] != was[6][i]:
			PuzzleSound.play(&"clunk", _arms[i].global_position, -10.0, 1.5)
	if now[1] >= 0 and was[1] < 0:
		_shown = u
		PuzzleSound.play(&"toy_whistle", puzzle.car(train, 0).global_position, -6.0)
	elif now[1] >= 0 and now[2] and not was[2]:
		PuzzleSound.play(&"toy_whistle", puzzle.car(train, 0).global_position, -9.0, 0.8)
	elif now[1] < 0 and was[1] >= 0:
		stand()
	elif now[3] and not was[3] and train < 0:
		PuzzleSound.play(&"stuck", _go.global_position, -12.0, 1.6)
	if now[5] > was[5] and not one:
		PuzzleSound.play(&"toy_bell", puzzle.to_global(RailwayPuzzle.ENDS[puzzle.sent[-1][1]]), -5.0)

func _process(delta: float) -> void:
	if one:
		return
	if train < 0:
		puzzle.hush()
		return
	_shown = u if absf(_shown - u) > 1.2 else lerpf(_shown, u, 1.0 - exp(-18.0 * delta))
	puzzle.show_run(train, _shown, place(), absf(_shown - u) > 0.004)

# ---- building ----------------------------------------------------------

func _ready() -> void:
	super()
	_go.name = "Go"
	_go.verb = "to keep the train going"
	_go.extra_reach = 0.6
	_go.position = puzzle.piece("Send").position + Vector3(0, 0.06, 0)
	add_child(_go)
	var top := RailwayPuzzle.TOP
	for i in 3:
		var at := Vector3(LEVERS[i], top, BACK)
		var m := Mold.new()
		m.grime = 0.05
		m.block("steel_dark", Vector3(0.2, 0.07, 0.16), at + Vector3(0, 0.02, 0), 0.008)
		for x: float in [-0.04, 0.04]:
			m.drum("brass", 0.075, 0.01, Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(x, 0.05, 0)), 24)
		# Its number, here and at the points it works: on a post that stands over the roofs.
		var post: Vector3 = RailwayPuzzle.POINTS[i] + Vector3(-0.2, 0, -0.14)
		m.tube("brass", [post, post + Vector3(0, 0.5, 0)], 0.007, 6)
		m.block("ceramic", Vector3(0.15, 0.15, 0.01), post + Vector3(0, 0.36, 0), 0.003)
		m.block("ceramic", Vector3(0.16, 0.12, 0.01), at + Vector3(0, -0.1, -0.08), 0.003)
		m.build(self, "Lever_mount_%d" % i)
		var number := str(i + 1)
		_write(number, 0.09, at + Vector3(0, -0.1, -0.0865), PI)
		_write(number, 0.12, post + Vector3(0, 0.36, 0.0065), 0.0)
		_write(number, 0.12, post + Vector3(0, 0.36, -0.0065), PI)
		# Over it, for the back only, how they lie: the arrow points the way the rails are seen to go from there.
		var disc := Mold.new()
		disc.drum("ceramic", 0.1, 0.012, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), post + Vector3(0, 0.55, 0)), 28)
		disc.build(self, "Disc_%d" % i)
		var arrow := Node3D.new()
		arrow.name = "Arrow_%d" % i
		arrow.position = post + Vector3(0, 0.55, -0.012)
		add_child(arrow)
		_arrows.append(arrow)
		var w := Mold.new()
		w.plate("paint_red", PackedVector2Array([Vector2(-0.08, -0.018), Vector2(0.01, -0.018), Vector2(0.01, -0.055), Vector2(0.088, 0.0), Vector2(0.01, 0.055), Vector2(0.01, 0.018), Vector2(-0.08, 0.018)]), 0.01, Transform3D.IDENTITY, 0.002)
		w.build(arrow, "Mesh")
		var arm := Node3D.new()
		arm.name = "Arm_%d" % i
		arm.position = at + Vector3(0, 0.05, 0)
		arm.rotation.x = deg_to_rad(24.0)
		add_child(arm)
		_arms.append(arm)
		var l := Mold.new()
		l.tube("steel", [Vector3.ZERO, Vector3(0, 0.36, 0)], 0.012, 10)
		l.drum("paint_yellow", 0.024, 0.12, Vector3(0, 0.33, 0), 14)
		l.build(arm, "Mesh")
		var h := Handle.new()
		h.name = "Lever_%d" % i
		h.verb = "to switch points %s" % number
		h.extra_reach = 0.3
		h.position = at + Vector3(0, 0.3, 0)
		add_child(h)
		_handles.append(h)
	# What is under the canvas, on a slate over its stall.
	for k in 3:
		var a := RailwayPuzzle._stall_angle(k)
		var slate := Node3D.new()
		slate.name = "Slate_%d" % k
		slate.position = RailwayPuzzle.HUB - Vector3(cos(a), 0, -sin(a)) * 1.2 + Vector3(0, 0.36, 0)
		slate.rotation = Vector3(deg_to_rad(-16.0), deg_to_rad(14.0), 0)
		add_child(slate)
		_slates.append(slate)
		var s := Mold.new()
		s.block("wood_dark", Vector3(0.4, 0.16, 0.014), Vector3.ZERO, 0.004)
		s.block("steel_dark", Vector3(0.37, 0.13, 0.006), Vector3(0, 0, 0.007), 0.002)
		for x: float in [-0.12, 0.12]:
			s.tube("wood_dark", [Vector3(x, -0.07, 0), Vector3(x, -0.1, 0.0)], 0.008, 6)
		s.build(slate, "Slate")
		_write((RailwayPuzzle.NAMES[RailwayPuzzle.STALLS[k]] as String).to_upper(), 0.075, Vector3(0, 0, 0.0115), 0.0, slate, Color("f2efe2"))
	var canvas := StandardMaterial3D.new()
	canvas.albedo_color = Color("b3a684")
	canvas.roughness = 0.95
	var own := {canvas = canvas}
	for t in 3:
		for i: int in [1, 2]:
			var c := Mold.new()
			c.plate("canvas", PackedVector2Array([Vector2(-0.05, 0), Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0.028, 0.082), Vector2(-0.028, 0.082), Vector2(-0.05, 0.05)]), 0.19, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.095, 0, 0)))
			var cover := Node3D.new()
			cover.name = "Canvas"
			cover.position = Vector3(0, 0.055, 0)
			puzzle.car(t, i).add_child(cover)
			c.build(cover, "Mesh", own)
			_covers.append(cover)

func _write(text: String, tall: float, at: Vector3, yaw: float, on: Node3D = self, colour := Color("2b2622")) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	on.add_child(n)
	Shell.letters(n, text, tall, Vector3.ZERO, colour)

## The boards at the ends hang on their posts and turn to whoever needs them.
func add_board(at: Vector3, picture: String) -> void:
	var b := Node3D.new()
	b.name = "Board_%d" % _boards.size()
	b.position = at
	b.rotation.y = deg_to_rad(-120.0)
	add_child(b)
	_boards.append(b)
	var m := Mold.new()
	m.card(picture, Vector2(0.52, 0.24), Mold.turned(Vector3.ZERO, -30, -14), false)
	m.block("wood_dark", Vector3(0.54, 0.26, 0.012), Mold.turned(Vector3.ZERO, -30, -14) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)), 0.003)
	m.build(b, "Board")
