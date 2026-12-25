class_name PuzzleGrip extends Node
# The hand of one player on one piece. While it holds, the view rests and looking moves the piece instead:
# mouse, right stick or left stick. Letting go of the button lets go of the piece.

const STICK := 1.7
const GIVE := 0.035

var player: Player
var piece: PuzzlePiece

var _action := &"interact"
var _mouse := Vector2.ZERO
var _anchor := Vector2.ZERO
var _lean := Vector2.ZERO
var _stick_free := false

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
	_mouse = Vector2.ZERO
	_lean = Vector2.ZERO
	_stick_free = _sticks().length() < 0.3
	_anchor = Vector2(player.view.yaw, player.view.pitch)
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
	if is_instance_valid(was) and not was.end_pull():
		was.nudge()

func _input(event: InputEvent) -> void:
	if piece and event is InputEventMouseMotion and not get_tree().paused:
		_mouse += (event as InputEventMouseMotion).screen_relative

func _process(delta: float) -> void:
	if not is_instance_valid(piece) or not player.alive:
		piece = null
		set_process(false)
		player.controlled = player.alive
		return
	var look := _mouse * PlayerView.MOUSE * Settings.num(&"mouse_sensitivity")
	_mouse = Vector2.ZERO
	var stick := _sticks()
	if stick.length() < 0.3:
		_stick_free = true
	if _stick_free:
		look += stick * STICK * delta
	if look != Vector2.ZERO:
		var eye := player.view.aim_origin()
		piece.pull(piece.reading(look, player.view.camera.global_basis, eye.distance_to(piece.global_position)))
	# The head leans a very little after the hand.
	_lean = (_lean + look * 0.25).limit_length(1.0) * exp(-3.0 * delta)
	player.view.yaw = _anchor.x - _lean.x * GIVE
	player.view.pitch = _anchor.y - _lean.y * GIVE
	if not Input.is_action_pressed(_action):
		release()

func _sticks() -> Vector2:
	if not Controls.pad_active:
		return Vector2.ZERO
	var right := Vector2(Input.get_action_raw_strength(&"look_right") - Input.get_action_raw_strength(&"look_left"),
		Input.get_action_raw_strength(&"look_down") - Input.get_action_raw_strength(&"look_up"))
	var left := Vector2(Input.get_action_raw_strength(&"move_right") - Input.get_action_raw_strength(&"move_left"),
		Input.get_action_raw_strength(&"move_back") - Input.get_action_raw_strength(&"move_forward"))
	var one := right if right.length() > left.length() else left
	return PlayerView.shape_stick(one, Settings.num(&"dead_zone"), Settings.num(&"outer_zone"), Settings.num(&"pad_curve"))
