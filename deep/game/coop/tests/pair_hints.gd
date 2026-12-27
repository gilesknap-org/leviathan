extends "res://levels/l1_station/test/pair_walk.gd"
# The jetty with a controller on one side and a keyboard on the other: what the Line is taught with stays up when it is tried at
# once, the rest waits its turn, and both find all of it in their own journal with their own buttons, also after going back in.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_hints.gd rooms=0-0+calm delay=40 loss=2

const LINES: Array[String] = ["clip", "ring", "brace", "reel", "hang", "leap", "unclip", "hanging"]

func _all_steps(_to: int) -> void:
	var jetty: PairJetty = _level.get_node(^"Play/PairJetty")
	_bot.set_physics_process(true)
	_good("line" not in HowTo.parts(), "nothing tells of the Line before they have it")
	if host:
		await _walk(Vector3(2.7, 0, 80), "the Line", 0.7)
		_hands(false)
		_good(await _press(jetty.taken.use.use_point(), func() -> bool: return jetty.taken.on, jetty.taken.hold_time), "the Line is there to be taken")
	_good(await _until(func() -> bool: return LineTool.of(_player) != null and is_instance_valid(CoopLine.current), 60.0), "it is in this one's hands")
	await _walk(Vector3(1.2, 0, 74.4) if host else Vector3(2.7, 0, 74.4), "the edge", 0.6)
	_hands(false)
	await _meet("at the edge")
	var coach: CoopCoach = _level.hud._root.get_node(^"Coach")
	var tool := LineTool.of(_player)
	_good(await _ticks_until(func() -> bool: return coach._now == "clip" and coach._left > 0.0, 50.0), "both are told how to clip on")
	_good(coach._left > 10.0 or await _swap("early", false) == null, "and not long ago: %.1f s left" % coach._left)
	await _meet("told")
	if host:
		_good(await _clip(tool, CoopLine.current), "it is tried at once")
	_good(await _ticks_until(tool.on_line, 10.0), "they are on the Line")
	if host:
		await _tap_key(KEY_CTRL)
	var left := coach._left
	for i in 60:
		await _tick()
	_good(coach._now == "clip" and coach.modulate.a > 0.9 and coach._left < left, "the words stay up: %s, %.1f s left" % [coach._now, coach._left])
	_good(_level.hud._kept.modulate.a > 0.9, "with the place where they are kept")
	_good(await _ticks_until(func() -> bool: return coach._now != "clip" and coach._left > 0.0, 25.0), "then comes the next")
	_good(coach._now == ("reel" if host else "brace"), "which is what this one has not found out alone: %s" % coach._now)
	await _meet("both told")
	await _tap_key(KEY_CTRL)
	_good(await _ticks_until(func() -> bool: return tool.braced != host, 3.0), "they change places")
	if host:
		await Story._say(&"d1_line", Story.find_line(&"d1_line"))
		await Story._say(&"d1_line", Story.find_line(&"d1_line"))
	_good(await _until(func() -> bool: return Clues.last() == "d1_line", 12.0), "Tully says something about it")
	await _meet("clue")
	await _until(func() -> bool: return not Story._speaking, 8.0)
	await _look_up("on the jetty")
	await _meet("looked up")
	var was: int = Coop.tale.epoch
	if host:
		Game.save()
		Game.continue_game()
	_good(await _until(func() -> bool: return Coop.tale.epoch > was and _both(), 90.0), "the game is saved and gone on with")
	_good(await _until(func() -> bool: return is_instance_valid(CoopLine.current) and Game.level.player.controlled, 40.0), "with the Line in hand")
	await _look_up("after going on")
	_note("end")
	await _until(func() -> bool: return _noted("end"), 40.0)

## What stands in the journal of this one.
func _look_up(when: String) -> void:
	var hud: Hud = Game.level.hud
	var speaking := Story._speaking
	if hud._open:
		hud._open.queue_free()
		await _until(func() -> bool: return hud._open == null, 3.0)
	JournalScreen.tab = JournalScreen.HINTS
	hud.open_screen("res://ui/notebook.gd", {page = Notebook.JOURNAL})
	await get_tree().process_frame
	Controls.pad_active = host
	Settings.device_changed.emit()
	var leaf: JournalScreen = (hud._open as Notebook)._leaf
	leaf._explain("line")
	await get_tree().process_frame
	var said := ""
	var caps := {}
	for row: PromptLabel in leaf._rows.get_children():
		said += row._source + "\n"
		for g: Node in row.get_children():
			if g is Glyph:
				caps[g.action] = Glyph.name_of(g.code())
	_good(LINES.all(func(id: String) -> bool: return HowTo.TEXT[id] in said), "%s: everything about the Line is there" % when)
	_good(caps.get(&"grapple") == ("RB" if host else "C") and caps.get(&"crouch") == ("B" if host else "Ctrl"), "%s: with this one's own buttons: %s" % [when, caps])
	_good(not Story.find_line(&"d1_line").text in leaf._words.text, "%s: and no clue among it" % when)
	var given := Clues.by_place().filter(func(e: Dictionary) -> bool: return e.title == "The jetty")
	_good(given.size() == 1 and (given[0].text as String).count(Story.find_line(&"d1_line").text) == 1, "%s: what Tully said is there once: %s" % [when, given])
	_good(Clues.so_far().all(func(id: String) -> bool: return id in ["d1_line", "d1_span"]), "%s: and nothing he has not said: %s" % [when, Clues.so_far()])
	_good(Story._speaking == speaking, "%s: reading says nothing aloud" % when)
	hud._open.queue_free()
	await _until(func() -> bool: return hud._open == null, 3.0)
	Controls.pad_active = false
