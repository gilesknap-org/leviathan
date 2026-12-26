class_name TableGame extends Interactable
# Something to sit down to: takes the view and the controls, gives them back on the use button.
# Subclasses build the thing and override _seat, _opened, _tick and _closed.

signal began
signal left_game

const GLIDE := 0.55

static var current: TableGame

var guest: Player
var camera := Camera3D.new()
var panel := CanvasLayer.new()
var hint := PromptLabel.new()
var note := Label.new()

var _from := Transform3D.IDENTITY
var _from_fov := 75.0
var _in := 0.0
var _leaving := false
var _released := false

static func playing() -> bool:
	return is_instance_valid(current)

func _ready() -> void:
	super()
	# Of two, each sits down on their own machine
	add_to_group(&"coop_local")
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.03
	add_child(camera)
	panel.layer = 20
	panel.visible = false
	add_child(panel)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -96
	hint.offset_bottom = -56
	panel.add_child(hint)
	note = Look.label("", 34, Look.BONE, &"SemiBold")
	note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	note.offset_top = 70
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.75))
	panel.add_child(note)
	set_process(false)
	Story.cutscene_started.connect(func(_id: StringName) -> void: leave(true))

func can_use(player: Player) -> bool:
	return super(player) and not playing() and not Chat.busy()

func _use(player: Player) -> void:
	if playing():
		return
	current = self
	guest = player
	_from = player.view.camera.global_transform
	_from_fov = player.view.camera.fov
	_in = 0.0
	_leaving = false
	_released = false
	player.set_control(false)
	camera.global_transform = _from
	camera.fov = _from_fov
	camera.make_current()
	panel.visible = true
	set_process(true)
	_opened()
	began.emit()

func leave(at_once := false) -> void:
	if current != self:
		return
	_leaving = true
	panel.visible = false
	if at_once:
		_done()

func _done() -> void:
	set_process(false)
	current = null
	_leaving = false
	_closed()
	if is_instance_valid(guest):
		guest.view.camera.make_current()
		if guest.alive and not Story.in_cutscene:
			guest.set_control(true)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	guest = null
	left_game.emit()

func _exit_tree() -> void:
	if current == self:
		current = null

func _process(delta: float) -> void:
	_in = move_toward(_in, 0.0 if _leaving else 1.0, delta / GLIDE)
	var t := ease(_in, -2.0)
	var seat := _seat()
	camera.global_transform = _from.orthonormalized().interpolate_with(seat.orthonormalized(), t)
	camera.fov = lerpf(_from_fov, _lens(), t)
	if _leaving:
		if _in <= 0.0:
			_done()
		return
	if not Input.is_action_pressed(&"interact"):
		_released = true
	elif _released and Input.is_action_just_pressed(&"interact"):
		leave()
		return
	if _in >= 1.0:
		_tick(delta)

## Pressed this frame, by any of the usual ways of saying yes.
static func yes() -> bool:
	return Input.is_action_just_pressed(&"fire") or Input.is_action_just_pressed(&"jump")

## -1 or 1 on the frame a direction is pressed.
static func sideways() -> int:
	return int(Input.is_action_just_pressed(&"ui_right") or Input.is_action_just_pressed(&"move_right")) \
		- int(Input.is_action_just_pressed(&"ui_left") or Input.is_action_just_pressed(&"move_left"))

func say(text: String, color := Look.BONE) -> void:
	note.text = text
	note.add_theme_color_override(&"font_color", color)
	note.reset_size()

## Where the camera sits, in the world.
func _seat() -> Transform3D:
	return global_transform

func _lens() -> float:
	return 50.0

func _opened() -> void:
	pass

func _closed() -> void:
	pass

func _tick(_delta: float) -> void:
	pass
