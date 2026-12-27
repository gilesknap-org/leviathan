extends "res://levels/l2_workings/test/pair_rooms.gd"
# Tully's lines for two: each has to be heard on both sides, with its voice, at its moment. Only the waiting before it is cut short.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l2_workings/test/pair_words.gd delay=40 loss=2 most=400 rooms=hints+cage+ride

const LINES: Array[StringName] = [&"pz_switchyard_hint_1_d", &"pz_switchyard_hint_2_d", &"pz_switchyard_hint_3_d", &"d2_store_two", &"d2_hoist_two", &"d2_boss_two"]
const SPOKEN: Array[StringName] = [&"d2_store_two", &"d2_hoist_two", &"d2_boss_two"]

var heard: Array[StringName] = []

func play(args: PackedStringArray) -> void:
	Story.line_started.connect(func(id: StringName) -> void:
		heard.append(id)
		print("      . %s: %s%s" % [id, Story.find_line(id).get("text", Story.line("direct", id).get("text", "NO WORDS")), " [voice %.1f s]" % Story._voice.stream.get_length() if Story._voice.playing else " [silent]"])
		if id in SPOKEN:
			_say(Story._voice.playing and Story._voice.stream.resource_path.ends_with("%s.ogg" % id), "%s has its voice here" % id))
	await super(args)

func _watch() -> void:
	await super()
	for id in LINES:
		_say(id in heard, "the guest was told %s" % id)

func _comes(id: StringName, longest: float) -> bool:
	return plays.check(await _until(func() -> bool: return id in heard, longest), "%s was not said" % id)

# ---- the Switchyard's lamp, asked three times --------------------------

func _hints() -> void:
	var p := plays
	var room := level.find_children("*", "SwitchyardPuzzle", true, false)[0] as SwitchyardPuzzle
	p.room = room
	await _set_down(Vector3(0, 0.7, -2.8), Vector3(-1.0, 0.1, -6.2))
	for i in 3:
		room.ask()
		await _comes(StringName("pz_switchyard_hint_%d_d" % (i + 1)), 5.0)
		await _until(func() -> bool: return not Story._speaking, 15.0)
	p.check(not room.is_solved and room.yard and not room.yard.one, "it is not the yard for two any more")

# ---- the hoist ---------------------------------------------------------

func _cage() -> void:
	var p := plays
	var here := level.get_node(^"Play/PairStore") as PairStore
	var lift := here.lift
	await _set_down(Vector3(-67.7, 0.1, 40.2), Vector3(-64.4, 0.1, 37.6))
	await _frames(30)
	p.check(here._puzzled > 0.0, "nobody counts the time")
	here._puzzled = maxf(here._puzzled, 86.0)
	await _comes(&"d2_store_two", 40.0)
	await _until(func() -> bool: return not Story._speaking, 15.0)
	if not await p.clip(p.a, lift.ring):
		return
	await p.brace(p.a)
	p.a.stick = Vector2(0, 1)
	if not p.check(await p.until(func() -> bool: return lift.p < 0.03, 16.0), "the cage could not be weighed down: %.2f" % lift.p):
		return
	await p.go(p.b, [Vector3(-65.6, 0, 36.2), Vector3(-67.7, 0, 36.0)])
	p.a.stick = Vector2.ZERO
	await p.brace(p.a, false)
	await p.let_line_go(p.a)
	await p.secs(1.0)
	p.check(here._waiting > 0.0, "nobody counts the time in the cage")
	here._waiting = maxf(here._waiting, 56.0)
	await _comes(&"d2_hoist_two", 40.0)

# ---- down to the lift floor --------------------------------------------

func _ride() -> void:
	await _set_down(Vector3(1.2, 0.4, 1.0), Vector3(-1.2, 0.4, 1.0))
	var lift := level.get_node(^"Play/Lift") as WorkingsLift
	lift.go(1)
	await _comes(&"d2_boss_two", 60.0)
	plays.check(lift.moving, "it came when they were down already")
	plays.check(await _until(func() -> bool: return not Story._speaking, 15.0), "it does not end")
	plays.check(lift.moving, "it was still being said when they were down")
	plays.check(await _until(func() -> bool: return not lift.moving, 30.0), "the lift did not arrive")
