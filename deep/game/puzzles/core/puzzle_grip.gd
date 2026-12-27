class_name PuzzleGrip extends Node
# The hand of one player on one piece. While it holds, the view rests and looking moves the piece instead:
# mouse, right stick or left stick. Letting go of the button lets go of the piece.
# A short press is a tap, and whoever taps may already be looking on to the next piece: that look is not lost.

const STICK := 1.7
const GIVE := 0.035
## A press shorter than this is a tap, unless the hand has gone some way: see _far().
const TAP := 0.22
## The view catches up in this time with what it missed.
const CATCH_UP := 0.06

var player: Player
var piece: PuzzlePiece

var _action := &"interact"
var _mouse := Vector2.ZERO
var _lean := Vector2.ZERO
var _stick_free := false
var _age := 0.0
# It may still be a tap: how far the hand has gone, in places, and how far the view would have turned meanwhile
var _tap := false
var _places := 0.0
var _owed := Vector2.ZERO
# The view was being turned when the button went down, and goes on turning
var _passing := false

static func of(who: Player) -> PuzzleGrip:
	var grip := who.get_node_or_null("PuzzleGrip") as PuzzleGrip
	if not grip:
		grip = PuzzleGrip.new()
		grip.name = "PuzzleGrip"
		grip.player = who
		who.add_child(grip)
	return grip

func _ready() -> void:
	set_process(false)
	Story.cutscene_started.connect(func(_id: StringName) -> void: release())

func _exit_tree() -> void:
	if piece:
		piece.held = false
		piece = null
		player.controlled = player.alive

func start(what: PuzzlePiece, action: StringName) -> void:
	if piece or not player.controlled:
		return
	piece = what
	_action = action
	_mouse = player.view.take_counts()
	_lean = Vector2.ZERO
	_stick_free = _sticks().length() < 0.3
	_age = 0.0
	_tap = true
	_places = 0.0
	_owed = Vector2.ZERO
	_passing = player.view.by_stick(0.0001) != Vector2.ZERO
	# Quietly: the interface stays as it is and only the hands are busy.
	player.controlled = false
	piece.start_pull()
	set_process(true)

func release() -> void:
	if not piece:
		return
	var was := piece
	piece = null
	set_process(false)
	player.controlled = player.alive
	var back := _lean * GIVE
	if is_instance_valid(was) and not was.end_pull():
		# Held for a while and let go because something hunts in here: that is no tap
		if _tap or was.puzzle._danger <= 0.0:
			was.nudge()
		if _tap:
			back += _owed
	if back.length() > 0.001:
		var view := player.view
		view.glide(view.yaw + back.x, view.pitch + back.y, CATCH_UP)

func _input(event: InputEvent) -> void:
	if piece and event is InputEventMouseMotion and not get_tree().paused:
		_mouse += (event as InputEventMouseMotion).screen_relative

func _process(delta: float) -> void:
	if not is_instance_valid(piece) or not player.alive:
		# Else whoever goes down with a hand on it keeps it from everybody
		if is_instance_valid(piece):
			piece.end_pull()
		piece = null
		set_process(false)
		player.controlled = player.alive
		return
	_age += delta
	var view := player.view
	var look := _mouse * PlayerView.MOUSE * Settings.num(&"mouse_sensitivity")
	var turn := view.by_stick(delta)
	if turn == Vector2.ZERO:
		_passing = false
	if _tap:
		_owed += view.by_mouse(_mouse)
		if _passing:
			view.yaw += turn.x
			view.pitch += turn.y
		else:
			_owed += turn
	_mouse = Vector2.ZERO
	var stick := _sticks()
	if stick.length() < 0.3:
		_stick_free = true
	if _stick_free and not (_tap and _passing):
		look += stick * STICK * delta
	var places := piece.reading(look, view.camera.global_basis, view.aim_origin().distance_to(piece.global_position)) if look else 0.0
	var down := Input.is_action_pressed(_action)
	if _tap:
		_places += places
		if absf(_places) >= _far() or down and _age > TAP:
			_tap = false
			piece.yield_to(0.0)
			piece.pull(_places)
		else:
			piece.yield_to(_places)
	elif places:
		piece.pull(places)
	# The head leans a very little after the hand.
	var leant := _lean
	_lean = (_lean + look * 0.25).limit_length(1.0) * exp(-3.0 * delta)
	view.yaw -= (_lean.x - leant.x) * GIVE
	view.pitch -= (_lean.y - leant.y) * GIVE
	if not down:
		release()

## So many places are no tap, however short: by then it is at its next place. A pipe has gone past it, for a look on to
## the next piece turns it as well: across to the next pipe and down one is more than a quarter turn.
func _far() -> float:
	return 2.0 if piece.wraps and piece.count <= 4 else 0.5

func _sticks() -> Vector2:
	if not Controls.pad_active:
		return Vector2.ZERO
	var right := Vector2(Input.get_action_raw_strength(&"look_right") - Input.get_action_raw_strength(&"look_left"),
		Input.get_action_raw_strength(&"look_down") - Input.get_action_raw_strength(&"look_up"))
	var left := Vector2(Input.get_action_raw_strength(&"move_right") - Input.get_action_raw_strength(&"move_left"),
		Input.get_action_raw_strength(&"move_back") - Input.get_action_raw_strength(&"move_forward"))
	var one := right if right.length() > left.length() else left
	return PlayerView.shape_stick(one, Settings.num(&"dead_zone"), Settings.num(&"outer_zone"), Settings.num(&"pad_curve"))
