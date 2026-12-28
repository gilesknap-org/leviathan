extends "res://coop/puzzles/tests/net_acts.gd"
# Two processes take the induction together, on foot from the first door to the photograph. The host plays both parts.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/induction/tests/course.gd rooms=all most=1200
#   rooms=arrivals+2+line   only those stretches, set down at the start of any that does not follow the last
#   rooms=left              one of them goes away, comes back, and then the host goes

const COURSE := "res://levels/induction/induction.tscn"
const CourseRig := preload("res://levels/induction/tests/rig.gd")

var course: Induction
var plays := RoomPlays.new()
var hosting := false
## Seconds a machine may take to get into the course.
var patience := 30.0
## Announcements this machine has said aloud, with how long the recording was.
var heard := {}

func _say(good: bool, text: String) -> bool:
	print(("ok   " if good else "FAIL ") + text)
	return good

func _here() -> bool:
	return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and Game.level is Induction

func _join(port: int) -> bool:
	for attempt in 20:
		Coop.join("127.0.0.1:%d" % port)
		if await _until(func() -> bool: return Coop.active, 3.0):
			return true
	return false

func play(args: PackedStringArray) -> void:
	hosting = args[0] == "host"
	Coop.trying = [&"induction"]       # the story leaves the course out unless asked
	if hosting:
		if not _say(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _say(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		Game.new_game(Tuning.STANDARD)
	elif not _say(await _join(int(args[1])), "the guest is let in"):
		return
	if not _say(await _until(_here, patience), "both are in the course, which the two-player game starts with"):
		return
	course = Game.level
	if args[2] == "left":
		await _left(int(args[1]))
		return
	var rig: Node = CourseRig.new()
	rig.name = "Rig"
	course.add_child(rig)
	Story.line_started.connect(_on_line)
	if Story._speaking:
		_on_line(&"ind_arrivals")
	if not hosting:
		if await _until(func() -> bool: return course.finished or Coop.link.other == 0, 1500.0) and course.finished:
			_say(await _until(func() -> bool: return course.hud._open is Summary, 5.0), "the guest sees how it went")
			if args[2] == "all":
				_check_heard()
			await _seen()
		await _until(func() -> bool: return Coop.link.other == 0, 20.0)
		return
	var far := FarPilot.new()
	far.player = Coop.people.partner
	far.rig = rig
	rig.far = far
	course.add_child(far)
	plays.level = course
	plays.a = rig.pilot
	plays.b = far
	plays.lag = int(args[3])
	await _frames(60)
	var ids: Array = course.stretches.map(func(s: Dictionary) -> String: return s.id)
	var asked: Array = ids if args[2] == "all" else Array(args[2].split("+"))
	var last := -1
	for id: String in asked:
		var i := ids.find(id)
		var from := Time.get_ticks_msec()
		if i > 0 and i == last + 1:
			await _walk(i)
		elif i > 0:
			await _set_down(i)
		plays.room = course.stretches[i].node
		var good := plays.log_.is_empty() and await _solve(id)
		if not good and plays.log_.is_empty():
			plays.fail("not solved")
		_say(good and plays.log_.is_empty(), "%s in %.0f s" % [id, (Time.get_ticks_msec() - from) / 1000.0])
		for text in plays.log_:
			print("      ", text)
		plays.a.rest()
		plays.b.rest()
		if plays.log_:
			return
		last = i
	if asked == ids:
		_check_heard()
		var never := course.find_children("*", "Interactable", true, false).map(func(n: Node) -> String: return CoopWorld.path_of(n)).filter(
			func(path: String) -> bool: return not Pilot.used.has(path))
		print("      used %d things; not needed for this way through: %s" % [Pilot.used.size(), ", ".join(never)])
	await _seen()

## Once both have seen the end of it, on each machine.
func _seen() -> void:
	pass

func _on_line(id: StringName) -> void:
	if id.begins_with("ind_"):
		heard[String(id).trim_prefix("ind_")] = Story._voice.stream.get_length() if Story._voice.playing and Story._stream(id) else 0.0

func _check_heard() -> void:
	var silent := course.stretches.map(func(s: Dictionary) -> String: return s.id).filter(func(id: String) -> bool: return heard.get(id, 0.0) < 2.0)
	_say(silent.is_empty(), "every announcement was heard, %.1f to %.1f s long" % [heard.values().min(), heard.values().max()] if heard and not silent else "not heard: %s, of %s" % [silent, heard])

func _solve(id: String) -> bool:
	if id.is_valid_int():
		return await plays.solve(int(id)) and await plays.leave()
	return await call("_play_" + id)

## Through the open door, along the passage and in at the next one, side by side.
func _walk(i: int) -> void:
	var before: Node3D = course.stretches[i - 1].node
	if is_instance_valid(course.line):
		plays.check(course.line.get_children().all(func(n: Node) -> bool: return not n is LineView or n.global_position == Vector3.ZERO), "the rope is drawn away from its ends")
	if plays.line and plays.line.strung():
		await plays.let_line_go(plays.a if plays.line.holds(0) else plays.b)
	for part: Array in [[before, [before.exit + Vector3(0, 0, 4.6), before.exit + Vector3(0, 0, 1.2)] if before.door else [before.exit]],
			[course.get_node("Way%d" % i), course.get_node("Way%d" % i).path()], [course.stretches[i].node, [Vector3(0, 0, -1.4)]]]:
		plays.room = part[0]
		for spot: Vector3 in part[1]:
			for who in 2:
				var p := plays.a if who == 0 else plays.b
				p.look = Vector3.INF
				p.goal = plays.room.to_global(spot + Vector3(-0.8 + 1.6 * who, 0, 0))
			if not plays.check(await plays.until(func() -> bool: return plays.a.there() and plays.b.there(), 12.0),
					"on the way to %s they are stuck at %s and %s" % [course.stretches[i].id, plays.at(plays.a), plays.at(plays.b)]):
				return
	plays.check(Game.checkpoint_id.begins_with(String(course.stretches[i].node.name)), "no checkpoint: " + Game.checkpoint_id)

func _set_down(i: int) -> void:
	var ids := course.stretches.map(func(s: Dictionary) -> String: return s.id)
	if i > ids.find("line"):
		course.stretch("line").counter.ask(&"throw", 0)
	if i > ids.find("forks"):
		course.stretch("forks").counter.ask(&"throw", 0)
	for who in 2:
		Pair.by_slot(who).place(Transform3D(Basis.IDENTITY, course.stretches[i].node.to_global(Vector3(-0.8 + 1.6 * who, 0.05, -1.4))))
	await _frames(60)

# ---- what is not a room of coop_test -----------------------------------

func _play_arrivals() -> bool:
	return await plays.leave()

func _play_line() -> bool:
	var room: Node3D = plays.room
	var a := plays.a
	var b := plays.b
	await plays.go(a, [Vector3(-2.6, 0, -2.6)])
	await plays.use(a, room.counter.use)
	if not plays.check(await plays.until(func() -> bool: return course.line != null and LineTool.of(a.player) != null, 2.0), "no Line was handed out"):
		return false
	await plays.ticks(10 + plays.lag)
	await plays.go(a, [Vector3(0, 0, room.LIP + 1.6)])
	await plays.go(b, [Vector3(1.2, 0, room.LIP + 0.8)])
	if not await plays._hang_from_gantry(a, b, 0.4, room.LIP, 5.9):
		return false
	b.use(room.below.use)
	if not plays.check(await plays.until(func() -> bool: return room.below.on, 6.0), "the switch below is out of reach from %s" % plays.at(b)):
		return false
	b.rest()
	if not plays.check(await plays.haul_in(a, b, Vector3.BACK, 0.0), "%s was not hauled up: %s" % [b.player.name, plays.at(b)]):
		return false
	plays.check(await plays.until(func() -> bool: return room.bridge.is_open(), 5.0), "the bridge never came")
	for who in 2:
		if not await _hop(a if who == 0 else b, room.LIP, room.LIP - 3.0):
			return false
	await plays.go(a, [Vector3(-0.8, 0, room.exit.z + 2.0)])
	return await plays.go(b, [Vector3(0.8, 0, room.exit.z + 2.0)])

## Over a gap across the way.
func _hop(p: Pilot, edge: float, to: float) -> bool:
	await plays.go(p, [Vector3(0, 0, edge + 3.0)])
	p.goal = plays.room.to_global(Vector3(0, 0, to))
	p.hold(&"sprint")
	await plays.until(func() -> bool: return plays.at(p).z < edge + 0.7, 3.0)
	p.tap(&"jump")
	var ok := await plays.until(func() -> bool: return p.there() and plays.at(p).y > -0.6, 4.0)
	p.rest()
	return plays.check(ok, "%s fell in the gap: %s" % [p.player.name, plays.at(p)])

func _play_forks() -> bool:
	var room: Node3D = plays.room
	await plays.go(plays.a, [Vector3(-2.2, 0, -3.0)])
	await plays.use(plays.a, room.counter.use)
	if not plays.check(await plays.until(func() -> bool: return ForkTool.of(plays.a.player) != null, 2.0), "no forks were handed out"):
		return false
	await plays.ticks(10 + plays.lag)
	var high := plays.a if ForkBox.current.high == 0 else plays.b
	var low := plays.b if high == plays.a else plays.a
	await plays.go(high, [Vector3(-2.2, 0, -7.0)])
	await plays.go(low, [Vector3(2.2, 0, -7.0)])
	await plays.strike(high, room.high)
	await plays.strike(low, room.low)
	if not plays.check(await plays.until(func() -> bool: return room.gate.is_open(), 4.0), "the gate stayed shut"):
		return false
	high.rest()
	low.rest()
	return true

func _play_end() -> bool:
	var room: Node3D = plays.room
	for who in 2:
		(plays.a if who == 0 else plays.b).goal = room.to_global(room.MARKS[who])
	if not plays.check(await plays.until(func() -> bool: return room.photo.taken, 15.0), "no photograph, at %s and %s" % [plays.at(plays.a), plays.at(plays.b)]):
		return false
	return plays.check(await plays.until(func() -> bool: return course.finished and course.hud._open is Summary, 8.0), "it did not end")

# ---- one of them goes --------------------------------------------------

func _left(port: int) -> void:
	await _frames(30)
	if hosting:
		_say(await _until(func() -> bool: return course.hud._open is CoopAloneScreen, 15.0), "the one left is told, and offered a way out")
		_say(await _until(_here, patience), "the other comes back")
		_say(await _until(func() -> bool: return not course.hud._open and not get_tree().paused, 3.0), "and play goes on by itself")
		await _frames(120)
		return
	Coop.leave()
	await _frames(180)
	_say(await _join(port), "the guest can come back")
	_say(await _until(_here, 40.0), "to the same course")
	_say(await _until(func() -> bool: return Game.level is Induction and Game.level.hud._open is CoopLostScreen, 30.0), "the guest is told when the host has gone")
	_say(not Coop.tale.can_carry_on(), "and is not offered to go on alone")
