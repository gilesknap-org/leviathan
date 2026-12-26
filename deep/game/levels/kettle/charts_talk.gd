extends Node
# The coasts agree (puzzles/charts), and three red marks of one lighthouse lie along a curve. Kit comes to the end of the board,
# bends over it, looks from mark to mark, and has an explanation (`chatter.charts.solved` in script.json). Once, right after it is
# solved; whoever walks off is not kept, and Kit goes back to work.

const WALK: Array[Vector3] = [Vector3(12.35, 0.6, 4.88), Vector3(12.2, 0.6, 4.42)]
const NEAR := 5.5
## The thread of light is whole after 3.3 s, and stands a moment.
const LIGHTS := 4.6
const BOW := 0.42

var puzzle: ChartsPuzzle

var _kit: Survivor
var _tully: Survivor
var _bow := 0.0
var _left := 0.0
var _turn := 0.0

func _ready() -> void:
	puzzle.solved.connect(_begin)
	set_process(false)

func _begin() -> void:
	await get_tree().create_timer(LIGHTS, false).timeout
	_kit = People.find(get_tree(), &"kit")
	_tully = People.find(get_tree(), &"tully")
	while _kit and not _free():
		await get_tree().create_timer(0.4, false).timeout
		if not is_inside_tree():
			return
	if not _kit:
		return
	set_process(true)
	_turn = _kit.turn
	_kit.gaze = _mark(1)
	await _kit.stroll(PackedVector3Array(WALK), false, 1.1)
	if not is_inside_tree():
		return
	_kit.turn = 0.0
	var way := _mark(2) - _kit.global_position
	_kit.create_tween().set_trans(Tween.TRANS_SINE).tween_property(_kit, "_home", _kit._home + angle_difference(_kit._home, atan2(-way.x, -way.z)), 0.5)
	_bow = BOW
	Story.line_started.connect(_on_line)
	_left = 12.0
	if not Coop.guest:
		var chat := Chat.start(_kit, puzzle.level_player(), People.conversations(&"charts", &"solved")[0])
		if chat:
			await chat.ended
		_left = 0.0
	while _left > 0.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	Story.line_started.disconnect(_on_line)
	_bow = 0.0
	_kit.turn = _turn
	_kit.gaze = null
	if _tully:
		_tully.gaze = null
	while _kit.startled:
		await get_tree().create_timer(0.4, false).timeout
		if not is_inside_tree():
			return
	await _kit.stroll(PackedVector3Array([WALK[0], _kit.home]), true, 1.1)
	set_process(false)

func _free() -> bool:
	var player := puzzle.level_player()
	return not Chat.busy() and not Story.in_cutscene and not TableGame.playing() and not _kit.startled and not _kit.strolling \
			and _kit.position.distance_to(_kit.home) < 0.3 and player != null and player.global_position.distance_to(_kit.global_position) < NEAR

func _mark(sheet: int) -> Vector3:
	return puzzle._board.to_global(ChartsPuzzle._mark(sheet))

## From mark to mark, up when there is an answer, and back to the paper when it is a worse one.
func _on_line(id: StringName) -> void:
	var length := Story.voice_length(id, Story.find_line(id).get("text", ""))
	_left = length + 3.0
	match id:
		&"pz_charts_done_1":
			var eyes := create_tween()
			for sheet: int in [1, 2, 3]:
				eyes.tween_callback(func() -> void: _kit.gaze = _mark(sheet))
				eyes.tween_interval(length / 3.0)
		&"pz_charts_done_2":
			var eyes := create_tween()
			for sheet: int in [3, 2, 1]:
				eyes.tween_callback(func() -> void: _kit.gaze = _mark(sheet))
				eyes.tween_interval((length + 1.0) / 3.0)
		&"pz_charts_done_3":
			_bow = 0.0
			_kit.gaze = null
		&"pz_charts_done_4":
			if _tully:
				_kit.gaze = _tully.global_position + Vector3.UP
				_tully.gaze = _kit.global_position + Vector3.UP * 1.6
		&"pz_charts_done_5":
			_bow = BOW * 0.7
			_kit.gaze = _mark(1)

func _process(delta: float) -> void:
	_kit.body.bow(_bow, delta)
