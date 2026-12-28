extends Node
# The Switchyard for two (puzzles/switchyard/engine_yard.gd), stepped by hand: every place it can be left in has a way on, for two
# and for one; it is solved with one in the cab and one at the frame; nobody drives from the ground and nobody is run over.

const STEP := 1.0 / 60.0
var bad: Array[String] = []
var room: SwitchyardPuzzle
var yard: EngineYard
var driver: Player
var mate: Player
var _places := {}

func run() -> Array[String]:
	_all_places()
	SwitchyardPuzzle.for_two = true
	room = load("res://puzzles/switchyard/switchyard.tscn").instantiate()
	add_child(room)
	yard = room.yard
	yard.set_physics_process(false)
	for i in 2:
		var p: Player = ScriptedPlayer.new()
		p.set_meta(&"coop_slot", i)
		add_child(p)
		p.set_physics_process(false)
		p.global_position = Vector3(i * 2.0, 0.6, -3.0)
	await get_tree().process_frame
	driver = Pair.by_slot(0)
	mate = Pair.by_slot(1)
	_by_two()
	_from_the_ground()
	_both_at_a_lever()
	_on_the_rails()
	_loaded()
	await _scale()
	await _alone()
	driver.queue_free()
	mate.queue_free()
	room.queue_free()
	await _left_behind()
	Game.set_flag(&"puzzle_switchyard", false)
	return bad

func _want(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func _tick(seconds := STEP) -> void:
	for i in maxi(int(seconds / STEP), 1):
		if yard.in_cab(driver) or _aboard:
			driver.global_position = yard.engine().to_global(Vector3(0.42, EngineYard.DECK, 0))
		yard._drop_lost()
		yard.run(STEP)
		yard.follow(STEP)

var _aboard := false

func _hold(what: String, on: bool, slot := 0) -> void:
	yard._hear(&"grip", slot, [what, on, Vector2.ZERO])

## Every place two can leave it in, cell by cell and with the points held either way, and a way on from each: for them, and with the
## five handles for one.
func _all_places() -> void:
	var start := SwitchyardPuzzle.START + [0, 0, 0]
	var seen := {str(start): start}
	var todo := [start]
	var back := {}
	while todo:
		var s: Array = todo.pop_back()
		for t: Array in _on(s):
			if not back.has(str(t)):
				back[str(t)] = []
			back[str(t)].append(str(s))
			if not seen.has(str(t)):
				seen[str(t)] = t
				if t[1] != "W0":
					todo.append(t)
	_places = seen
	var good := {}
	var wave := []
	for key: String in seen:
		if seen[key][1] == "W0":
			good[key] = true
			wave.append(key)
	_want(not wave.is_empty(), "the full wagon never gets to the weighbridge")
	while wave:
		var key: String = wave.pop_back()
		for b: String in back.get(key, []):
			if not good.has(b):
				good[b] = true
				wave.append(b)
	_want(good.size() == seen.size(), "%d of %d places are dead ends for two" % [seen.size() - good.size(), seen.size()])
	# One, from each of them, with the points lying either way
	var p := SwitchyardPuzzle.new()
	var none := 0
	var known := {}
	for key: String in seen:
		var s: Array = seen[key]
		if s[1] == "W0":
			continue
		for points: Array in [[0, 0], [0, 1], [1, 0], [1, 1]]:
			if "P" in s and points[0] != s[4] or "Q" in s and points[1] != s[5]:
				continue
			var full: Array = s.slice(0, 3) + points + [s[3]]
			if known.has(str(full)):
				continue
			p._work_out(full)
			for k: String in p._table:
				known[k] = true
			if not p._table.has(str(full)):
				none += 1
				if none < 4:
					bad.append("one alone has no way on from %s" % [full])
	p.free()
	print("     yard for two: %d places, all with a way on; %d for one" % [seen.size(), known.size()])

## Everything two can do in one place, as [what, the place after]. A place is the three cells, the hook, and how the points lie that
## something stands on: 0 while they are free.
func _moves(s: Array) -> Array:
	var out := [[["hook"], [s[0], s[1], s[2], 1 - s[3], s[4], s[5]]]]
	for dir: int in [-1, 1]:
		for p in 2:
			for q in 2:
				# One pair of hands at the frame, and the levers are three metres apart
				if p and q and not ("P" in s or "Q" in s):
					continue
				if "P" in s and p != s[4] or "Q" in s and q != s[5]:
					continue
				var go := EngineYard.step(s.slice(0, 3), dir, p, q, s[3] == 1)
				if go:
					out.append([["go", dir, p, q, go[0]], (go[0] as Array) + [s[3], p if "P" in go[0] else 0, q if "Q" in go[0] else 0]])
	return out

func _on(s: Array) -> Array:
	return _moves(s).map(func(row: Array) -> Array: return row[1])

## As two would: pull the full wagon out, leave it on the near road, go round by the far one and push.
func _by_two() -> void:
	_aboard = true
	_tick()
	_want(not yard.one, "two have the yard of one")
	_want(yard.in_cab(driver), "the cab does not know who is in it")
	var gauge := []
	var t := 0.0
	# A way for two, looked up move by move in the same rules
	for move: Array in _answer():
		if move[0] == "hook":
			yard._throw_hook(mate)
			_tick()
			continue
		var dir: int = move[1]
		_hold("PointsWest", move[2] == 1, 1)
		_hold("PointsEast", move[3] == 1, 1)
		_tick()
		_hold("West" if dir < 0 else "East", true)
		var want: Array = move[4]
		for i in 60 * 8:
			_tick()
			t += STEP
			if room.cells == want and yard.way == 0 or yard.way != 0 and yard.next == want:
				break
		_hold("West" if dir < 0 else "East", false)
		for i in 60 * 6:
			if yard.way == 0:
				break
			_tick()
			t += STEP
		_want(room.cells == want, "%s: the engine should have brought it to %s, and it is %s" % [move, want, room.cells])
		gauge.append(yard.load)
		if room.cells != want:
			return
	_want(room.is_solved, "the gate has not opened: %s" % [room.cells])
	_want(6.0 in gauge and 0.0 in gauge, "the gauge has read only %s" % [gauge])
	_tick()
	_want(yard.one, "the sheets stay on when it is done")
	print("     yard for two: solved in %d moves, %.0f s of driving" % [gauge.size(), t])

## The shortest answer, as [hook] or ["go", way, west, east, cells after].
func _answer() -> Array:
	var start := SwitchyardPuzzle.START + [0, 0, 0]
	var from := {str(start): []}
	var todo := [start]
	while todo:
		var s: Array = todo.pop_front()
		if s[1] == "W0":
			var out := []
			var key := str(s)
			while from[key]:
				out.push_front(from[key][1])
				key = from[key][0]
			return out
		for row: Array in _moves(s):
			if not from.has(str(row[1])):
				from[str(row[1])] = [str(s), row[0]]
				todo.append(row[1])
	return []

func _afresh() -> void:
	room.is_solved = false
	for i in 3:
		room.cells[i] = SwitchyardPuzzle.START[i]
	room.piece("Hook").place(0)
	yard.one = false
	yard._to_two()
	yard.way = 0
	yard.k = 0.0
	for h: String in ["West", "East", "PointsWest", "PointsEast"]:
		for slot in 2:
			_hold(h, false, slot)
	yard._place()
	_tick(0.1)

func _from_the_ground() -> void:
	_aboard = false
	_afresh()
	driver.global_position = yard.engine().to_global(Vector3(0.4, 0, 1.5))
	_hold("East", true)
	_tick(2.0)
	_want(room.cells[0] == "W0" and yard.way == 0, "somebody drives it from beside the rails")
	_aboard = true
	_tick(0.1)
	yard._throw_hook(driver)
	_want(not yard.hooked(), "the hook is thrown from the cab")
	_tick(0.2)
	_want(yard.way == 1, "it does not go with somebody in the cab")
	_hold("East", false)
	_tick(4.0)
	_want(yard.way == 0 and room.cells[0] == "P", "it does not stop when the lever is let go: %s" % [room.cells])
	# On the points they stay as they are
	_hold("PointsWest", true, 1)
	_tick(0.1)
	_want(yard.lies(0) == 0, "the points turn under the engine")
	_hold("PointsWest", false, 1)

## Somebody holding a lever from beside the rails does not keep the driver from it, whoever was first.
func _both_at_a_lever() -> void:
	_afresh()
	mate.global_position = yard.engine().to_global(Vector3(0.4, 0, 1.5))
	_hold("East", true, 1)
	_tick(0.5)
	_want(yard.way == 0, "it is driven by whoever stands beside it")
	_hold("East", true, 0)
	_tick(0.5)
	_want(yard.way == 1, "whoever holds a lever from the ground blocks the driver")
	_hold("East", false, 1)
	_hold("East", false, 0)
	_tick(4.0)
	mate.global_position = Vector3(0, 0.6, -3.0)
	for h: Handle in yard._drive:
		_want(h.prompt(mate) == "Climb into the cab", "from the ground it says '%s'" % h.prompt(mate))
		h.grab(mate)
		_want(h.holder == null, "a lever of the cab is held from the ground")

## A save with a wagon on the points: they lie as they lay, for as long as it stands there, and in the next save as well.
func _loaded() -> void:
	for i in 2:
		for side in 2:
			_afresh()
			room.cells[2] = EngineYard.POINT[i]
			room.piece(EngineYard.SIDES[i]).place(side)
			var saved: Variant = str_to_var(var_to_str(room.save_state()))
			_afresh()
			room.load_state(saved)
			_tick(1.0)
			_want(room.at(EngineYard.SIDES[i]) == side and yard.lies(i) == side, "points %d lay %d under a wagon, and after a load %d" % [i, side, yard.lies(i)])
			_hold(EngineYard.SIDES[i], side == 0, 1)
			_tick(0.3)
			_want(yard.lies(i) == side, "points %d turn under a wagon after a load" % i)
			_hold(EngineYard.SIDES[i], false, 1)
			_want(var_to_str(room.save_state()) == var_to_str(saved), "saved once more it is something else: %s, was %s" % [room.save_state(), saved])
	_afresh()

## The one who stays when the other has gone for good loads it in the layout for one: Tully knows a way on from there too.
func _left_behind() -> void:
	SwitchyardPuzzle.for_two = false
	var p: SwitchyardPuzzle = load("res://puzzles/switchyard/switchyard.tscn").instantiate()
	add_child(p)
	await get_tree().process_frame
	_want(p.yard == null, "one has a yard for two")
	p._work_out()
	var alone := p._table.duplicate()
	var tried := 0
	for key: String in _places:
		var s: Array = _places[key]
		var full: Array = s.slice(0, 3) + [s[4], s[5], s[3]]
		if alone.has(str(full)) or s[1] == "W0" or tried > 20:
			continue
		tried += 1
		p.load_state({solved = false, hints = 0, places = {PointsWest = s[4], PointsEast = s[5], Hook = s[3]}, more = {cells = s.slice(0, 3)}})
		p._table = alone.duplicate()
		_want(p.state() == full, "loaded %s as %s" % [full, p.state()])
		_want(not p.next_move().is_empty(), "alone after a load, Tully knows no way on from %s" % [full])
	_want(tried > 0, "there is no place that only two get to")
	await _scale_of_one(p)
	p.queue_free()

func _on_the_rails() -> void:
	_afresh()
	mate.global_position = yard.engine().to_global(Vector3(2.6, 0, 0))
	_hold("East", true)
	_tick(4.0)
	var gap := mate.global_position.x - yard.engine().global_position.x
	_want(yard.blown and gap > 1.3, "it goes on with somebody on the rails, %.2f m from its middle" % gap)
	mate.global_position = Vector3(0, 0.6, -3.0)
	_tick(2.0)
	_want(room.cells[0] == "P" or yard.k > 0.8, "it does not go on when the rails are free")
	_hold("East", false)
	_tick(4.0)

## One goes: the frame has its five handles again, and Tully can bring it to an end from there.
func _alone() -> void:
	SwitchyardPuzzle.for_two = false
	_aboard = false
	driver.global_position = Vector3(0, 0.6, -3.0)
	_tick(CoopTale.ALONE + 1.0)
	_want(yard.one, "left alone, there is no frame for one")
	yard.set_physics_process(true)
	_want(room.piece("West").enabled and room.piece("Hook").enabled, "its handles do not answer")
	room.solve()
	var t := 0.0
	while not room.is_solved and t < 90.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	_want(room.is_solved, "Tully cannot finish what two have begun: %s" % [room.state()])

func _lit(of: SwitchyardPuzzle) -> bool:
	return of._dial._face.emission_energy_multiplier > 0.3

## The big dial goes by what stands on the plate, all the way on and off, on the host and on the guest.
func _scale() -> void:
	_aboard = true
	for guest: bool in [false, true]:
		var who := "the guest's" if guest else "the host's"
		_afresh()
		await get_tree().process_frame
		_want(room._dial.reading == 3.0, "the engine stands on it and %s scale says %s" % [who, room._dial.reading])
		_hold("East", true)
		var seen := []
		for i in 20:
			_tick(0.15)
			# There the bodies come from the host and nothing else does before the next message
			Coop.guest = guest
			await get_tree().process_frame
			Coop.guest = false
			seen.append(room._dial.reading)
			if room.cells[0] != "W0":
				_hold("East", false)
		var falls := range(1, seen.size()).all(func(i: int) -> bool: return seen[i] <= seen[i - 1])
		_want(falls and seen[-1] == 0.0 and seen.any(func(w: float) -> bool: return w > 0.1 and w < 2.9), "the engine rolls off and %s scale says %s" % [who, seen])
	# Loaded with the empty wagon on the plate, and with the full one
	for row: Array in [[["M1", "M0", "W0"], 1.0], [["P", "W0", "M0"], 6.0]]:
		_afresh()
		room.load_state({solved = false, hints = 0, places = {PointsWest = 0, PointsEast = 0, Hook = 0}, more = {cells = row[0]}})
		await get_tree().process_frame
		_want(room._dial.reading == row[1] and _lit(room) == (row[1] == 6.0), "loaded with %s, the scale says %s and is %s" % [row[0], room._dial.reading, "lit" if _lit(room) else "dark"])
	_afresh()

func _scale_of_one(p: SwitchyardPuzzle) -> void:
	p.load_state({solved = false, hints = 0, places = {PointsWest = 0, PointsEast = 0, Hook = 0}, more = {cells = SwitchyardPuzzle.START}})
	await get_tree().process_frame
	_want(p._dial.reading == 3.0 and not _lit(p), "alone, the engine stands on the scale and it says %s" % p._dial.reading)
	p._go(1)
	var part := false
	for i in 1200:
		await get_tree().process_frame
		part = part or p._dial.reading > 0.1 and p._dial.reading < 2.9
		if not p.busy:
			break
	_want(part and p._dial.reading == 0.0, "alone, the engine rolls off the scale and it says %s" % p._dial.reading)
	p._go(-1)
	for i in 1200:
		await get_tree().process_frame
		if not p.busy:
			break
	_want(p.cells[0] != "W0" or p._dial.reading == 3.0, "alone, the engine is back on the scale and it says %s" % p._dial.reading)
