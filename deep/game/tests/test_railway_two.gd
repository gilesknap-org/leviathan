extends Node
# The model village for two (puzzles/railway/signal_frame.gd), stepped by hand: GO is held, the levers are held, every train can
# be brought right from any state, a wrong one comes home alone, and whoever is left alone has the railway of one player.

const STEP := 1.0 / 60.0
var bad: Array[String] = []
var room: RailwayPuzzle
var frame: SignalFrame

func run() -> Array[String]:
	RailwayPuzzle.for_two = true
	_open()
	await get_tree().process_frame
	_no_levers()
	_every_state()
	_stops_and_home()
	_kept()
	await _alone()
	room.queue_free()
	RailwayPuzzle.for_two = false
	Game.set_flag(&"puzzle_railway", false)
	return bad

func _open() -> void:
	room = load("res://puzzles/railway/railway.tscn").instantiate()
	add_child(room)
	frame = room.frame
	frame.set_physics_process(false)

func _want(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func _step(seconds := STEP) -> void:
	for i in maxi(int(seconds / STEP), 1):
		frame.run(STEP)
		frame.follow(STEP)

func _hold(what: String, on: bool) -> void:
	frame._hear(&"grip", 0 if what == "Go" else 1, [what, on, Vector2.ZERO])

func _fresh(rest: Array) -> void:
	room.is_solved = false
	room.sent = []
	frame.one = false
	frame.train = -1
	frame.side = -1
	frame.inner = -1
	frame.passed = 0
	frame.home = false
	frame.rest = rest.duplicate()
	room.busy = false
	for h: String in ["Go", "Lever_0", "Lever_1", "Lever_2"]:
		_hold(h, false)
	_step()

## Send one with the levers held as `want` asks (null: nobody at the levers). Says where it came to.
func _send(train: int, want: Variant) -> int:
	room.piece("Turntable").place(RailwayPuzzle.STALLS.find(train))
	_step()
	_hold("Go", true)
	var came := -1
	for i in 60 * 40:
		if want != null:
			# As one hand does it: only the lever for the points that come next.
			for k in 3:
				_hold("Lever_%d" % k, false)
			if frame.side < 0:
				_hold("Lever_0", int(frame.rest[0]) != int(want) / 2)
			elif frame.inner < 0:
				_hold("Lever_%d" % (1 + frame.side), int(frame.rest[1 + frame.side]) != int(want) % 2)
		_step()
		if frame.inner >= 0:
			came = frame.place()
		if frame.train < 0:
			break
	_hold("Go", false)
	_step()
	_want(frame.train < 0 and not room.busy, "train %d is still out after 40 s" % train)
	return came

## Without anybody at the levers no order of three runs comes out right. A longer one can: points that a wrong train has
## thrown stay thrown.
func _no_levers() -> void:
	_fresh(RailwayPuzzle.BEGIN)
	_want(_send(RailwayPuzzle.BOOKS, null) == 3 and room.sent.is_empty(), "with no hand on a lever the first train goes to the quarry and comes home: %s" % [room.sent])
	_want(room._trains[0][0].position.distance_to(RailwayPuzzle.HUB) > 0.6, "and stands in its stall")
	for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		_fresh(RailwayPuzzle.BEGIN)
		for t: int in order:
			_send(t, null)
		_want(not room.is_solved, "solved by one alone with the order %s" % [order])

func _every_state() -> void:
	for a in 8:
		for order: Array in [[0, 1, 2], [2, 1, 0], [1, 2, 0]]:
			_fresh([a & 1, a >> 1 & 1, a >> 2 & 1])
			for t: int in order:
				var came := _send(t, RailwayPuzzle.HOME_OF[t])
				_want(came == RailwayPuzzle.HOME_OF[t], "from %d in the order %s, train %d came to %d" % [a, order, t, came])
			_want(room.is_solved, "from %d in the order %s it is not solved: %s" % [a, order, room.sent])

func _stops_and_home() -> void:
	_fresh(RailwayPuzzle.BEGIN)
	_send(RailwayPuzzle.FLOUR, 2)
	_want(room.sent == [[2, 2]], "the flour has arrived: %s" % [room.sent])
	room.piece("Turntable").place(RailwayPuzzle.STALLS.find(RailwayPuzzle.BOOKS))
	_hold("Go", true)
	while frame.u < SignalFrame.TURN + 1.3:
		_step()
	_want(frame.side >= 0 and frame.inner < 0, "past the first points and not at the second")
	var beside := func() -> bool: return room.piece("Home").enabled and room.piece("Turntable").enabled
	_want(not beside.call(), "with GO held down a glance beside it works nothing else")
	_hold("Go", false)
	_step(0.5)
	_want(beside.call(), "let go, ALL HOME and the turntable can be used")
	var at := frame.u
	_step(2.0)
	_want(is_equal_approx(at, frame.u) and frame.train == RailwayPuzzle.BOOKS, "let go, it stands on the line")
	var before := frame.points()
	_hold("Lever_%d" % (1 + frame.side), true)
	_step()
	_want(frame.points() != before, "the next points still move")
	_hold("Lever_%d" % (1 + frame.side), false)
	_want(not room.piece("Turntable").try_value(1), "the turntable waits while a train is out")
	room._call_home()
	_step(12.0)
	_want(frame.train < 0 and room.sent == [[2, 2]], "ALL HOME brings back the one that is out and no other: %s" % [room.sent])
	_hold("Go", true)
	room.piece("Turntable").place(RailwayPuzzle.STALLS.find(RailwayPuzzle.FLOUR))
	_hold("Go", false)
	_step()
	_hold("Go", true)
	_step()
	_want(frame.train < 0, "one that has arrived is not sent again")
	_hold("Go", false)
	_step()

func _kept() -> void:
	_fresh([0, 1, 0])
	_send(RailwayPuzzle.FISH, 1)
	var saved: Array = [bytes_to_var(var_to_bytes(room.save_state())), bytes_to_var(var_to_bytes(frame.save_state()))]
	var points := frame.points()
	_fresh(RailwayPuzzle.BEGIN)
	room.load_state(saved[0])
	frame.load_state(saved[1])
	_step()
	_want(room.sent == [[1, 1]] and frame.points() == points, "kept: %s, points %s for %s" % [room.sent, frame.points(), points])
	# One player's save, in which two trains stand wrong.
	room.load_state({solved = false, hints = 1, places = {}, more = {sent = [[2, 3], [1, 1], [0, 2]], set_to = [1, 1, 1]}})
	_step()
	_want(room.sent == [[1, 1]] and not room.busy, "of one player's trains those stay that are right: %s" % [room.sent])

## One goes in the middle of a run: the railway of one player, which can always be finished.
func _alone() -> void:
	for first: int in [-1, RailwayPuzzle.FISH, RailwayPuzzle.FLOUR]:
		_fresh(RailwayPuzzle.BEGIN)
		if first >= 0:
			_send(first, RailwayPuzzle.HOME_OF[first])
		room.piece("Turntable").place(RailwayPuzzle.STALLS.find(RailwayPuzzle.BOOKS))
		_hold("Go", true)
		_step(4.0)
		_want(frame.train == RailwayPuzzle.BOOKS, "the books are on their way")
		room.helping = true
		_step()
		_hold("Go", false)
		_want(frame.one and not room.busy and frame.train < 0, "with Tully at it, it is one player's")
		for i in 40:
			if room._is_right():
				break
			var move := room.next_move()
			if move.is_empty():
				bad.append("no move from %s, set %s" % [room.sent, room.set_to])
				break
			# What the moves do, without waiting for the trains.
			if move[0].name == "Send":
				if room.sent.is_empty():
					room.set_to = room.points_now()
				room.sent = room.sent + [[RailwayPuzzle.STALLS[room.at("Turntable")], RailwayPuzzle.route(room.points_now())[0]]]
			elif move[0].name == "Home":
				var back := room.set_to
				room.sent = []
				for k in 3:
					room.piece("Points_%d" % k).place(back[k])
			else:
				(move[0] as PuzzlePiece).place(int(move[1]))
		_want(room._is_right(), "one player can finish after %d had arrived: %s" % [first, room.sent])
		room.helping = false
		await get_tree().process_frame
