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
## Kit is here for it, on this machine.
var _on := false
var _turn := 0.0
var _does := ""

func _ready() -> void:
	puzzle.solved.connect(_begin)
	set_process(false)

func _begin() -> void:
	# Of two, the host says when; both see it
	if Coop.guest:
		return
	await get_tree().create_timer(LIGHTS, false).timeout
	_kit = People.find(get_tree(), &"kit")
	while _kit and not _free():
		await get_tree().create_timer(0.4, false).timeout
		if not is_inside_tree():
			return
	if _kit:
		Coop.tell(self, &"come")

func coop_told(what: StringName, _value: Variant) -> void:
	if what == &"come" and not _on:
		_come()
	elif what == &"go" and _on:
		_go()

func _come() -> void:
	_kit = People.find(get_tree(), &"kit")
	_tully = People.find(get_tree(), &"tully")
	if not _kit:
		return
	_on = true
	set_process(true)
	_turn = _kit.turn
	_kit.gaze = _mark(1)
	Story.line_started.connect(_on_line)
	await _kit.stroll(PackedVector3Array(WALK), false, 1.1)
	if not is_inside_tree() or not _on:
		return
	_kit.turn = 0.0
	var way := _mark(2) - _kit.global_position
	_kit.create_tween().set_trans(Tween.TRANS_SINE).tween_property(_kit, "_home", _kit._home + angle_difference(_kit._home, atan2(-way.x, -way.z)), 0.5)
	_bow = BOW
	_does = _kit.pastime
	_kit.pastime = "listen"		# the guest's Kit knows of no chat, and would draw on while the others speak
	if Coop.guest:
		return
	var chat := Chat.start(_kit, puzzle.level_player(), People.conversations(&"charts", &"solved")[0])
	if chat:
		await chat.ended
	if is_inside_tree():
		Coop.tell(self, &"go")

func _go() -> void:
	_on = false
	Story.line_started.disconnect(_on_line)
	_bow = 0.0
	_kit.turn = _turn
	if _does:
		_kit.pastime = _does
		_does = ""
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
	match id:
		&"pz_charts_done_1":
			var eyes := create_tween()
			for sheet: int in [1, 2, 3]:
				eyes.tween_callback(_look_at.bind(sheet))
				eyes.tween_interval(length / 3.0)
		&"pz_charts_done_2":
			var eyes := create_tween()
			for sheet: int in [3, 2, 1]:
				eyes.tween_callback(_look_at.bind(sheet))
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

func _look_at(sheet: int) -> void:
	if _on:
		_kit.gaze = _mark(sheet)

func _process(delta: float) -> void:
	_kit.body.bow(_bow, delta)
