extends Node
# Two games in a listening post, and the notes of its phrase struck slowly by one of them, or in turns. Both walls must keep
# the thread, and both must see it solved.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/puzzles/tests/slow_notes.gd delay=40 loss=2 rooms=post_1-guest-2.5
#   rooms=<post_1|post_2>-<guest|host|turns>-<seconds between notes>

const STAGE := "res://puzzles/test/stage.tscn"
const Told := preload("res://tests/test_post_told.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _until(what: Callable, longest: float) -> bool:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < longest * 1000.0:
		if what.call():
			return true
		await get_tree().process_frame
	return false

func _say(good: bool, text: String) -> bool:
	print("%s %s" % ["ok  " if good else "FAIL", text])
	return good

func play(args: PackedStringArray) -> void:
	var hosting := args[0] == "host"
	var words := args[2].split("-")
	var gap := float(words[2])
	PuzzleStage.wanted = words[0]
	Settings.volatile = true
	Game.level_paths = {&"l1_station": STAGE, &"induction": STAGE}
	if hosting:
		if not _say(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _say(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		Game.new_game(Tuning.STANDARD)
	else:
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			if await _until(func() -> bool: return Coop.active, 3.0):
				break
		if not _say(Coop.active, "the guest is let in"):
			return
	if not _say(await _until(func() -> bool: return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and Game.level is PuzzleStage, 60.0), "both are in the level"):
		return
	var puzzle := (Game.level as PuzzleStage).puzzle()
	var voice: PhraseVoice = puzzle.voice
	var me := puzzle.level_player() if hosting else (Game.level as Level).player
	me.place(Transform3D(Basis.IDENTITY, puzzle.to_global(Vector3(-0.5 if hosting else 0.5, 0.05, -2.0))))
	await get_tree().create_timer(2.0).timeout
	_say(puzzle.occupied(), "in the room")
	if puzzle is Post2Puzzle and hosting:
		puzzle._more_back({arrived = true})
		puzzle.changed.emit()
	if puzzle is Post2Puzzle and not _say(await _until(func() -> bool: return puzzle.arrived, 10.0), "the horn is heard at the hollow"):
		return
	var word := Phrases.notes(puzzle.WORD)
	var runs: Array = []
	voice.lost_thread.connect(func(run: Array[StringName]) -> void: runs.append(run))
	voice.heard.connect(func(_w: StringName) -> void: runs.append(word))
	# By the clock they share, so that turns are turns.
	await get_tree().create_timer(2.0).timeout
	for i in word.size():
		var whose: String = words[1] if words[1] != "turns" else ["guest", "host"][i % 2]
		if whose == args[0]:
			(puzzle.piece("Tongue_" + word[i]) as KeyPiece).take(me, &"interact")
		await get_tree().create_timer(gap).timeout
	_say(await _until(func() -> bool: return puzzle.is_solved, 10.0), "%s, %s, %s s apart: solved" % [words[0], words[1], words[2]])
	await _until(func() -> bool: return word in runs, 5.0)
	_say(word in runs and runs.all(func(run: Array) -> bool: return run == word.slice(0, run.size())), "this wall kept the thread: %s" % [runs])
	await _told(puzzle, words[0] == "post_1")
	# Neither goes before the other has seen it.
	await get_tree().create_timer(4.0).timeout

## Each of the two is told on their own screen, can call the phrase up again, and at the first post sees it in their own room.
func _told(post: QuietPuzzle, paper: bool) -> void:
	_say(await _until(func() -> bool: return "Phrase learned" in Told.shown(get_tree())[0], 12.0), "told that the phrase is learned: %s" % [Told.shown(get_tree())])
	_say(&"sense" in Told.shown(get_tree())[1], "and how to see it again")
	if paper:
		_say(await _until(func() -> bool: return Told.kept(post), 3.0), "the strip hangs in this room")
	await get_tree().create_timer(8.0).timeout
	_say("Phrase learned" in Told.shown(get_tree())[0], "the words are still there 8 s later")
	_say(await _until(func() -> bool: return Told.shown(get_tree())[0] == "", 10.0), "and go")
	_say(Phrases.knows(post.WORD), "this machine knows the phrase")
	Input.action_press(&"sense")
	await get_tree().create_timer(0.2).timeout
	Input.action_release(&"sense")
	_say(await _until(func() -> bool: return "strip" in Told.shown(get_tree())[0], 2.0), "the button shows it again")
	if paper:
		_say(Told.kept(post), "the strip in the room stays")
