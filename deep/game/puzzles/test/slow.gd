extends Node
# Slow hands: right notes count, however long somebody takes to find the next one, and also when the wall is already
# answering. Struck as a hand strikes them.
#   run.sh headless --fixed-fps 60 --script res://puzzles/test/run.gd -- post_1,post_2,ring,duet slow

const GAPS := [1.5, 2.5, 4.0]
const QUICK := 0.3

## func(id) -> QuietPuzzle: the room, new.
var open: Callable
var puzzle: QuietPuzzle
var bad: Array[String] = []

func go(id: String) -> Array[String]:
	match id:
		"post_1": await _post_1()
		"post_2": await _post_2()
		"ring":
			for gap: float in GAPS:
				puzzle = await open.call(id)
				await _notes(Phrases.notes(RingPuzzle.WORD), gap)
				await _solved("ring, %.1f s apart" % gap)
		"duet":
			puzzle = await open.call(id)
			puzzle.helping = true
			for i in 30:
				await puzzle._until_still()
				var move := puzzle.next_move()
				if move:
					_strike(move[0])
				await _wait(4.0)
			await _solved("duet, 4 s apart")
	return bad

func _post_1() -> void:
	var word := Phrases.notes(Post1Puzzle.WORD)
	for gap: float in GAPS:
		puzzle = await open.call("post_1")
		await _notes(word, gap)
		await _solved("post_1, %.1f s apart" % gap)
	# One note alone is answered after about a second.
	puzzle = await open.call("post_1")
	var sung: Array[StringName] = []
	puzzle.voice.note_sung.connect(func(note: StringName, _i: int) -> void: sung.append(note))
	await _notes([word[0]], 0.0)
	await _wait(1.0)
	if sung:
		bad.append("post_1: the wall does not let one finish")
	await _wait(0.7)
	if sung.is_empty():
		bad.append("post_1: one note alone is not answered")
	await _wait(1.0)
	if sung != word.slice(0, 2):
		bad.append("post_1: one note is answered with %s" % [sung])
	# From the start again, after some of it.
	await _notes(word, QUICK)
	await _solved("post_1, all of it again after one note")
	puzzle = await open.call("post_1")
	await _notes(word.slice(0, 2), 2.5)
	await _notes(word, 2.5)
	await _solved("post_1, all of it again after two, slowly")
	# A wrong one between them is a wrong one.
	puzzle = await open.call("post_1")
	await _notes([word[0], &"G", word[1], word[2]] as Array[StringName], 2.5)
	await _wait(5.0)
	if puzzle.is_solved:
		bad.append("post_1: a wrong note between the right ones does not matter")
	# From a save with one note found the wall shows two, and goes on from the second.
	puzzle = await open.call("post_1")
	puzzle._more_back({reached = 1})
	await _notes(word.slice(1), 2.5)
	await _solved("post_1, on from a save with one note")

func _post_2() -> void:
	var word := Phrases.notes(Post2Puzzle.WORD)
	for gap: float in GAPS + [QUICK]:
		puzzle = await open.call("post_2")
		puzzle._more_back({arrived = true})
		await _notes(word, gap)
		await _solved("post_2, %.1f s apart" % gap)
	puzzle = await open.call("post_2")
	puzzle._more_back({arrived = true})
	await _notes(word.slice(0, 2), 2.5)
	await _notes(word, 2.5)
	await _solved("post_2, all of it again after two, slowly")
	puzzle = await open.call("post_2")
	puzzle._more_back({arrived = true})
	await _notes([word[0], &"C", word[1], word[2]] as Array[StringName], 2.5)
	await _wait(5.0)
	if puzzle.is_solved:
		bad.append("post_2: a wrong note between the right ones does not matter")

func _notes(notes: Array[StringName], gap: float) -> void:
	for note in notes:
		var title := String(note).replace("#", "s")
		_strike(puzzle.piece(("Stone_" if puzzle is RingPuzzle else "Tongue_") + title))
		await _wait(gap)

func _strike(key: PuzzlePiece) -> void:
	key.take(puzzle.level_player(), &"interact")

func _solved(what: String) -> void:
	await _wait(6.0)
	if not puzzle.is_solved:
		bad.append("%s: nothing comes of it" % what)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
