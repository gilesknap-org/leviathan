extends Node
# Playing for two leaves both players' own saves alone, however the opening of the first chapter ends for them:
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/own_save.gd delay=40 loss=2 rooms=skip
#   rooms=skip     both skip the opening
#   rooms=host     the host goes to the title in the middle of it, and then the guest
#   rooms=guest    the other way round

const OWN := "user://save.json"
const MINE := {l1_station = {secrets = 3, of = 5}}

var host := false

func play(args: PackedStringArray) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	host = args[0] == "host"
	var port := int(args[1])
	Settings.volatile = true
	SaveFile.path = OWN
	SaveFile.write(SaveFile.upgrade({level = "l2_workings", chapter = "l2_workings", step = 4, reached = ["l1_station", "l2_workings"], completed = MINE.duplicate(true), openings = {l2_workings = true}}))
	if host:
		if not _good(Coop.open_game(port).is_empty() and await _until(func() -> bool: return Coop.link.other != 0), "somebody joins"):
			return
		Game.new_game(Tuning.STANDARD)
	elif not _good(await _join(port), "the guest is let in"):
		return
	_good(await _until(func() -> bool: return Story.in_cutscene and Coop.together()), "the opening runs for both")
	await get_tree().create_timer(2.0).timeout
	if args[2] == "skip":
		Input.action_press(&"interact")
		_good(await _until(func() -> bool: return not Story.in_cutscene), "and is skipped")
		Input.action_release(&"interact")
	else:
		if host != (args[2] == "host"):
			await _until(func() -> bool: return Coop.link.other == 0)
			await get_tree().create_timer(3.0).timeout
		Game.to_title()
		await _until(func() -> bool: return not Game.is_busy())
	await get_tree().create_timer(2.0).timeout
	var own: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OWN))
	_good(own.completed.has("l1_station") and not own.openings.has("l1_station"), "the own save is as it was: completed %s, openings %s" % [own.completed, own.openings])
	if host and args[2] == "skip":
		var ours: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CoopTale.SAVE))
		_good(ours.openings.has("l1_station"), "and the save of two knows the opening: %s" % ours.openings)

func _join(port: int) -> bool:
	for i in 5:
		if Coop.join("127.0.0.1:%d" % port).is_empty():
			await _until(func() -> bool: return Coop.link.state in [CoopLink.JOINED, CoopLink.OFF])
			if Coop.link.state == CoopLink.JOINED:
				return true
		await get_tree().create_timer(0.5).timeout
	return false

func _until(what: Callable, longest := 40.0) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > longest * 1000.0:
			return false
		await get_tree().process_frame
	return true

func _good(ok: bool, what: String) -> bool:
	print(("ok   " if ok else "FAIL ") + what)
	return ok
