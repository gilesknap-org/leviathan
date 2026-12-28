extends Node
# A game for two begins with the opening, for both at once. One way into it at a time:
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/opening.gd delay=40 loss=2 rooms=new
#   rooms=new      New game, over a save that has seen the opening; the two skip it together, and a death does not bring it back
#   rooms=begun    Continue, on a save where the opening was seen and nothing after it
#   rooms=other    Continue, on a save that has not seen it, after a game for one that has
#   rooms=left     the host leaves in the middle of it, and the two begin again with Continue
#   rooms=played   Continue, on a save from after the opening: it does not come back
#   rooms=guest_slow, host_slow    as new, but one of them takes eight seconds longer to load
#   rooms=late     the guest goes in the middle of it and comes back while it runs
#   rooms=whole    as new, and seen to its end: a minute and a half

const LEVEL := &"l1_station"
const PLAYED := 300.0

var host := false
var how := ""
var port := 0
## When the opening began here, and ended, on the clock both share; -1 before.
var _began := -1.0
var _ended := -1.0
## The guest builds the scene only when it is told to. What gets lost right after loading is sent again only seconds later.
var _late := 15.0 if float(OS.get_environment("LOSS")) > 0.0 else 3.0

func play(args: PackedStringArray) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	host = args[0] == "host"
	port = int(args[1])
	how = args[2]
	Settings.volatile = true
	Story.cutscene_started.connect(_on_begun)
	Story.cutscene_finished.connect(func(_id: StringName) -> void: _ended = Coop.clock())
	if how == ("host_slow" if host else "guest_slow"):
		# Loading leaves the line open
		Game.entering.connect(func(_id: StringName) -> void:
			for i in 160:
				multiplayer.poll()
				OS.delay_msec(50), CONNECT_ONE_SHOT)
	if host:
		_put_save()
	if how == "other":
		Game.openings = {String(LEVEL): true}
	if not await _meet():
		return
	if not host:
		await _read_offer()
	if host:
		await _start("Continue" if how in ["begun", "other", "played"] else "New game")
	if how == "played":
		_good(await _until(func() -> bool: return Coop.together() and Coop.tale.settled() and not Game.is_busy()), "both are in the level")
		await _go_on_without()
		return
	if not await _both_see_it():
		return
	match how:
		"left":
			await _leave_and_return()
		"late":
			await _come_back()
		"whole":
			_good(await _until(func() -> bool: return not Story.in_cutscene, 120.0) and _ended - _began > 80.0, "it runs to its end: %.1f s" % (_ended - _began))
			await _both_play()
		_:
			await _skip()
			await _both_play()
			if how == "new":
				await _die()

func _on_begun(_id: StringName) -> void:
	# The player sets this as it begins: false when the scene is put straight in its last state.
	(func() -> void:
		if Story._player._running:
			_began = Coop.clock()
			_ended = -1.0).call_deferred()

## The host's save for two, as it lay there on the day neither of them saw the opening.
func _put_save() -> void:
	var start := {loadout = {}, flags = {}, stats = {}, seconds = 0.0, step = 0, turn = 0}
	var save := SaveFile.upgrade({level = String(LEVEL), chapter = String(LEVEL), difficulty = 0, reached = [String(LEVEL)], level_starts = {String(LEVEL): start},
		seconds = PLAYED if how == "played" else 1.55, openings = {} if how == "other" else {String(LEVEL): true}})
	var own := SaveFile.path
	SaveFile.path = CoopTale.SAVE
	SaveFile.write(save)
	SaveFile.path = own

func _meet() -> bool:
	if host:
		return _good(Coop.open_game(port).is_empty() and await _until(func() -> bool: return Coop.link.other != 0), "somebody joins")
	for i in 20:
		if Coop.join("127.0.0.1:%d" % port).is_empty():
			await _until(func() -> bool: return Coop.link.state in [CoopLink.JOINED, CoopLink.OFF])
			if Coop.link.state == CoopLink.JOINED:
				return _good(true, "the guest is let in")
		await _wait(0.5)
	return _good(false, "the guest is let in")

## What the guest reads while the host chooses.
func _read_offer() -> void:
	var page := CoopJoinScreen.new()
	get_tree().root.add_child(page)
	var line := "Waiting for the host to continue from Station Nine or start a new game."
	_good(await _until(func() -> bool: return page._status.text == line, 10.0), "the guest reads what the host has: %s" % page._status.text)
	page.queue_free()

## Through the lobby, as the host does it.
func _start(word: String) -> void:
	var lobby := CoopLobbyScreen.new()
	get_tree().root.add_child(lobby)
	await _wait(0.3)
	var b := _button(lobby, word)
	if not _good(b != null and not b.disabled, "the lobby offers %s" % word):
		return
	b.pressed.emit()
	await _wait(0.3)
	if word == "New game":
		var hard := lobby._child as DifficultyScreen
		(hard._last_focus as Button).pressed.emit()
		await _wait(0.3)
		if _good(hard._child is ConfirmScreen, "it asks before the save is replaced"):
			_button(hard._child, "Start new game").pressed.emit()
	await _until(func() -> bool: return Game.is_busy())
	lobby.queue_free()

func _button(on: Node, word: String) -> Button:
	for b: Button in on.find_children("*", "Button", true, false):
		if b.text.begins_with(word):
			return b
	return null

func _both_see_it() -> bool:
	if not _good(await _until(func() -> bool: return _began >= 0.0 and Story.in_cutscene, 60.0), "the opening plays"):
		return false
	await _same("began", _began, _late)
	return true

## The two tell each other a time through the flags; the guest compares.
func _same(what: String, mine: float, near: float) -> void:
	var id := StringName("test_%s_%d" % [what, _round])
	if host:
		await _until(func() -> bool: return Coop.together() and Coop.tale.settled())
		Game.set_flag(id, mine)
	elif _good(await _until(func() -> bool: return Game.flag(id)), "the host saw it too"):
		_good(absf(float(Game.flag(id)) - mine) < near, "it %s for both, %.2f s apart" % [what, absf(float(Game.flag(id)) - mine)])

var _round := 0

func _skip() -> void:
	await _wait(1.0)
	if host:
		Input.action_press(&"interact")
		await _wait(2.0)
	else:
		await _wait(3.5)
	_good(Story.in_cutscene, "one alone cannot skip it")
	Input.action_press(&"interact")
	_good(await _until(func() -> bool: return not Story.in_cutscene, 15.0), "both together can")
	Input.action_release(&"interact")

func _both_play() -> void:
	await _same("ended", _ended, 0.5)
	_good(await _until(_in_control, 5.0), "and then plays")
	if host:
		await _wait(1.0)
		_good(SaveFile.read().openings.has(String(LEVEL)), "the save knows that it was seen")

func _in_control() -> bool:
	var level := Game.level as Level
	return level != null and is_instance_valid(level.player) and level.player.controlled and not get_tree().paused

func _die() -> void:
	# Before the wait: a guest that lags would look only after the host has begun again, and then wait for a second time
	var was: int = Coop.tale.epoch
	await _wait(1.0)
	_began = -1.0
	if host:
		Game.retry()
	_good(await _until(func() -> bool: return Coop.tale.epoch > was and Coop.together() and Coop.tale.settled() and not Game.is_busy()), "both are back after a death")
	await _go_on_without()

func _go_on_without() -> void:
	# Whoever is done first is gone soon after, and the other then has a menu open
	_good(await _until(_in_control, 10.0), "in control")
	await _wait(1.5)
	_good(_began < 0.0 and not Story.in_cutscene, "without the opening")

func _leave_and_return() -> void:
	await _wait(_late + 1.0)
	if not host:
		await _until(func() -> bool: return Coop.link.other == 0)
		await _wait(1.0)
	Game.to_title()
	await _until(func() -> bool: return not Game.is_busy() and Game.level == null)
	await _wait(1.0)
	if host:
		_good(not _saved().openings.has(String(LEVEL)), "left in the middle, it was not seen")
	_began = -1.0
	_round += 1
	if not await _meet():
		return
	if host:
		await _start("Continue")
	if await _both_see_it():
		await _skip()
		await _both_play()

func _come_back() -> void:
	await _wait(4.0)
	if host:
		await _until(func() -> bool: return Coop.link.other == 0)
		_good(await _until(func() -> bool: return Coop.together() and Coop.tale.settled()) and Story.in_cutscene, "it runs on until the other is back")
	else:
		_began = -1.0
		Game.to_title()
		await _until(func() -> bool: return not Game.is_busy() and Game.level == null)
		if not await _meet() or not _good(await _until(func() -> bool: return _began >= 0.0), "whoever comes back sees it"):
			return
	await _skip()
	await _both_play()

func _saved() -> Dictionary:
	return SaveFile.upgrade(JSON.parse_string(FileAccess.get_file_as_string(CoopTale.SAVE)))

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func _until(what: Callable, longest := 60.0) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > longest * 1000.0:
			return false
		await get_tree().process_frame
	return true

func _good(ok: bool, what: String) -> bool:
	print(("ok   " if ok else "FAIL ") + what)
	return ok
