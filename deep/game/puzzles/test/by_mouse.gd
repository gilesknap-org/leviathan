extends Node
# The first listening post as a person with a mouse plays it: looks at a tongue, clicks or presses E, looks at the next one.
# Nothing here calls the puzzle; it only watches what comes of it.
#   run.sh headless --fixed-fps 60 --script res://puzzles/test/run.gd -- post_1 mouse [say=1] [gaps=0.5,1.3] [saved=0|1] [patience=900]
# Give --fixed-fps 30 for a slow picture.

## The full set: gaps=0.5,0.8,1.0,1.3,2.5 patience=3000
const GAPS := [1.0, 2.5]

var open: Callable
## func(id, state, flags): the room again, as a save has it.
var again: Callable
var make_hands: Callable
var gaps: Array = GAPS
var saves := [false, true]
var loud := false

var _puzzle: Post1Puzzle
var _hands: Node
var _clock := 0.0
## [when, note] of everything the instrument gave out, and [when, shape's note, column] of the player's marks.
var _struck: Array = []
var _runs: Array = []

func _process(delta: float) -> void:
	_clock += delta

func go() -> Array[String]:
	var bad: Array[String] = []
	for saved: bool in saves:
		for early: bool in [false, true]:
			for click: bool in [true, false]:
				for gap: float in gaps:
					bad.append_array(await _one(saved, early, click, gap))
		# Not sure of the first one, and once more.
		for gap: float in gaps:
			bad.append_array(await _one(saved, false, true, gap, true))
	return bad

func _one(saved: bool, early: bool, click: bool, gap: float, twice := false) -> Array[String]:
	_puzzle = await open.call("post_1")
	if saved:
		_puzzle.reached = 1
		_puzzle = await again.call("post_1", JSON.parse_string(JSON.stringify(Game.level.save_state())), Game.flags.duplicate())
		if _puzzle.reached != 1:
			return ["the save does not hold one note"]
	_hands = make_hands.call(_puzzle)
	_struck.clear()
	_runs.clear()
	_puzzle.instrument.played.connect(func(note: StringName) -> void: _struck.append([_clock, note]))
	_puzzle.voice.lost_thread.connect(func(run: Array[StringName]) -> void: _runs.append("".join(run)))
	_puzzle.voice.heard.connect(func(_w: StringName) -> void: _runs.append("whole"))
	var player: Player = _hands.player
	player.global_position = _puzzle.to_global(Vector3(0.0, 0.05, -2.15))
	player.reset_physics_interpolation()
	player.view.set_facing(0.0)
	await _wait(0.6)
	var last := [0.0]
	_puzzle.voice.note_sung.connect(func(_n: StringName, _i: int) -> void: last[0] = _clock)
	# Round, and hear the wall out.
	await _play(&"D", _clock, click)
	await _answered(last, early)
	# Round, triangle.
	await _phrase([&"D", &"D", &"A"] if twice else [&"D", &"A"], gap, click)
	await _answered(last, early)
	var two := _puzzle.reached >= 2
	# And all three.
	await _phrase([&"D", &"A", &"Bb"], gap, click)
	await _wait(6.0)
	var name_ := "%s, %s, %s, %.1f s apart" % ["from a save" if saved else "from new", "while it sings" if early else "after it", "round twice" if twice else "click" if click else "E", gap]
	var times: Array[String] = []
	for i in range(1, _struck.size()):
		times.append("%s +%.2f" % [_struck[i][1], _struck[i][0] - _struck[i - 1][0]])
	if loud:
		print("     %s: %s; struck %s; judged %s" % [name_, "never past one note" if not two else "solved" if _puzzle.is_solved else "second step only", " ".join(times), " ".join(_runs)])
	_hands.queue_free()
	return [] if two and _puzzle.is_solved else ["%s: %s" % [name_, "never past one note" if not two else "not solved"]]

## Wait until the wall has answered: to its last note, which still sounds, or some seconds longer.
func _answered(last: Array, early: bool) -> void:
	var from := _clock
	last[0] = _clock
	while _clock - from < 8.0 and not _puzzle.voice.singing:
		await get_tree().process_frame
	while _puzzle.voice.singing and _clock - last[0] < (0.4 if early else 99.0):
		await get_tree().process_frame
	if not early:
		await _wait(2.5)

func _phrase(notes: Array, gap: float, click: bool) -> void:
	var at := _clock
	for note: StringName in notes:
		await _play(note, at, click)
		at = _struck[-1][0] + gap if _struck else _clock

## Look at the tongue, and strike it at this time, or as soon as it answers.
func _play(note: StringName, at: float, click: bool) -> void:
	var key: PuzzlePiece = _puzzle.instrument.keys[note]
	var from := _clock
	while _clock - from < 5.0:
		var d: Vector2 = _hands.off(key.global_transform * key.box.get_center())
		_hands.mouse((d * 0.5).limit_length(0.12 * 60.0 * get_process_delta_time()))
		if _clock >= at - 0.5 / 60.0 and d.length() < 0.05 and _hands.player.interact.target == key:
			break
		await get_tree().process_frame
	_press(click, true)
	await _wait(0.08)
	_press(click, false)
	await get_tree().process_frame

func _press(click: bool, on: bool) -> void:
	if not click:
		_hands.key(KEY_E, on)
		return
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	Input.parse_input_event(e)

func _wait(seconds: float) -> void:
	var from := _clock
	while _clock - from < seconds:
		await get_tree().process_frame
