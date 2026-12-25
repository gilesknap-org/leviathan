extends Node
# What each side of the two-process test does. The host plays both parts, the guest's through NetRig.

const LEVEL := "res://levels/coop_test/coop_test.tscn"
const NetPlayer := preload("res://coop/puzzles/tests/net_player.gd")
const Rig := preload("res://coop/puzzles/tests/net_rig.gd")
const FarPilot := preload("res://coop/puzzles/tests/far_pilot.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _until(what: Callable, longest: float) -> bool:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < longest * 1000.0:
		if what.call():
			return true
		await get_tree().process_frame
	return false

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _spawn(level: CoopTest) -> void:
	var p := NetPlayer.new()
	p.name = "Player"
	p.position = Vector3(0, 0.05, -1.4)
	level.add_child(p)
	level.player = p

func play(args: PackedStringArray) -> void:
	var hosting := args[0] == "host"
	CoopTest.spawner = _spawn
	Game.level_paths = {&"l1_station": LEVEL, &"induction": LEVEL}
	if hosting:
		if Coop.open_game(int(args[1])) != "":
			print("FAIL host could not open")
			return
		if not await _until(func() -> bool: return Coop.link.other != 0, 60.0):
			print("FAIL nobody joined")
			return
		Game.new_game(Tuning.STANDARD)
	else:
		var joined := false
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			joined = await _until(func() -> bool: return Coop.active, 3.0)
			if joined:
				break
		if not joined:
			print("FAIL guest was not let in")
			return
	if not await _until(func() -> bool: return Coop.together() and Coop.tale.settled() and not Game.is_busy() and Game.level is CoopTest and is_instance_valid(CoopLine.current), 60.0):
		print("FAIL not together in the level")
		return
	var level := Game.level as CoopTest
	var rig: Node = Rig.new()
	rig.name = "Rig"
	level.add_child(rig)
	print("ok   %s is in, slot %d" % [args[0], Pair.slot_of(level.player)])
	if not hosting:
		await _until(func() -> bool: return not Coop.active or Coop.link.other == 0, 600.0)
		_smooth()
		return
	var far := FarPilot.new()
	far.player = Coop.people.partner
	far.rig = rig
	rig.far = far
	level.add_child(far)
	for text in args[2].split("+"):
		var n := int(text)
		var play_ := RoomPlays.new()
		play_.level = level
		play_.room = level.rooms[n - 1]
		play_.a = rig.pilot
		play_.b = far
		play_.lag = int(args[3])
		for i in 2:
			var p := Pair.by_slot(i)
			p.place(Transform3D(Basis.IDENTITY, play_.room.to_global(Vector3(-0.8 + 1.6 * i, 0.05, -1.4))))
		await _frames(60)
		# The first message after joining can wait seconds for one lost before it, and nobody should set off without it.
		var sent := Time.get_ticks_msec()
		if not await _until(func() -> bool: return Coop.people.partner.global_position.distance_to(play_.room.to_global(Vector3(0.8, 0, -1.4))) < 2.0, 15.0):
			print("FAIL the guest never reached room %d" % n)
			return
		if Time.get_ticks_msec() - sent > 200:
			print("      the guest came %d ms late" % (Time.get_ticks_msec() - sent))
		var from := Time.get_ticks_msec()
		if await play_.solve(n):
			await play_.leave()
		elif play_.log_.is_empty():
			play_.fail("not solved")
		print("%s room %d in %.0f s" % ["FAIL" if play_.log_ else "ok  ", n, (Time.get_ticks_msec() - from) / 1000.0])
		for line in play_.log_:
			print("      ", line)
		rig.pilot.rest()
		far.rest()
		level.line.ask(&"stow", 0)
		await _frames(20)
	_smooth()

## Nothing may be left to load in the middle of play.
func _smooth() -> void:
	print("%s longest frame %d ms" % ["FAIL" if Rig.froze > 400 else "ok  ", Rig.froze])
