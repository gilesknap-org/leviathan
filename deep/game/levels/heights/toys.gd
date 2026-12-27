class_name HeightsToy extends Interactable
# Small things worth pressing: the piano, the telescope, the photograph board, the slide, the gramophone, Madame Halden.
# Of two, each has the telescope, the photograph and the slide to themselves, on their own machine and also at the same time.

@export_enum("piano", "telescope", "photo", "slide", "gramophone", "fortune") var what := "piano"
## Telescope: what it looks at. Slide: the chute, as points in level space.
@export var target := Vector3.ZERO
@export var path: Array = []

# "I Do Like to Be Beside the Seaside", John A. Glover-Kind, 1907. Semitones from the C below middle A.
const TUNE := [7, 9, 11, 12, 16, 14, 12, 14, 12, 9, 7, 7, 9, 11, 12, 14, 12, 11, 9, 7, 7, 9, 11, 12, 12, 16, 16, 14, 12, 9, 12, 14, 16, 14, 12, 12]

const FORTUNES := ["You will travel. Mostly down", "A tall stranger. Too tall", "You will come into money. It will be tokens", "Avoid swans", "A letter is on its way. From Wages", "You will have another go"]

var _note := 0
var _camera: Camera3D
var _player: Player
var _busy := false
var _armed := false
var _look := Vector2.ZERO
var _mouse := Vector2.ZERO
var _flash: OmniLight3D
var _shots := 0
var _gulls: AudioStreamPlayer3D
var _curve: Curve3D
var _run := -1.0

func _ready() -> void:
	super()
	add_to_group(&"heights_toy")
	if what in ["telescope", "photo", "slide"]:
		add_to_group(&"coop_local")
	match what:
		"piano":
			verb = "Play a note"
		"telescope":
			verb = "Look through the telescope"
			Story.cutscene_started.connect(func(_id: StringName) -> void: _look_away())
		"photo":
			verb = "Smile"
			_flash = OmniLight3D.new()
			_flash.light_energy = 0.0
			_flash.omni_range = 9.0
			_flash.position = Vector3(0, 1.0, 2.5)
			add_child(_flash)
		"slide":
			verb = "Ride the slide"
			extra_reach = 0.5
			_curve = Curve3D.new()
			for p: Array in path:
				_curve.add_point(Vector3(p[0], p[1] + 0.35, p[2]))
		"fortune":
			verb = "Ask Madame Halden"
		"gramophone":
			verb = "Take the record"
			once = true
			_gulls = HeightsParts.play(self, "gulls", Vector3.ZERO, 0.0, 0.8, 60.0, true)
			if Game.flag(&"keep_record"):
				spent = true
				_gulls.stop()
			elif Coop.guest:
				Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void:
					if id == &"keep_record":
						spent = true
						_gulls.stop())

func can_use(p: Player) -> bool:
	return super(p) and not _busy and (what != "telescope" and what != "slide" or not Game.in_combat())

func _use(player: Player) -> void:
	_player = player
	match what:
		"piano":
			HeightsParts.share(self, "piano", pow(2.0, (TUNE[_note % TUNE.size()] - 9) / 12.0), -4.0)
			_note += 1
			Game.make_noise(global_position, 12.0, player)
			if _note == TUNE.size():
				Game.set_flag(&"heights_tune")
				HeightsParts.share(self, "applause")
		"telescope":
			_look_through()
		"photo":
			_photograph()
		"slide":
			_busy = true
			_run = 0.0
			player.set_control(false)
			HeightsParts.chirp(self, "slide")
		"fortune":
			HeightsParts.share(self, "cabinet", 0.55)
			Game.toast.emit(FORTUNES[_shots % FORTUNES.size()], &"")
			_shots += 1
		"gramophone":
			Game.set_flag(&"keep_record")
			Game.item_taken.emit(&"key", "Record: Seagulls, side two")
			(Game.level.hud as Hud).notice("The Kettle will want that")
			_gulls.stop()
			HeightsParts.share(self, "needle")

func _look_through() -> void:
	_busy = true
	_armed = false
	_camera = Camera3D.new()
	_camera.fov = 9.0
	add_child(_camera)
	_camera.look_at_from_position(use_point() + (target - use_point()).normalized() * 0.5, target)
	_look = Vector2(_camera.rotation.y, _camera.rotation.x)
	_player.set_control(false)
	_player.view.hands.hide()
	_camera.make_current()
	Coop.ask(self, &"look")

func _photograph() -> void:
	_busy = true
	_shots += 1
	HeightsParts.chirp(self, "shutter")
	_light()
	HeightsParts.pass_on(self, &"flash")
	Game.toast.emit(["Lovely. One for the file", "Lovely. One for the other file", "You blinked. They always blink"][(_shots - 1) % 3], &"")
	await get_tree().create_timer(1.2, false).timeout
	_busy = false

func _light() -> void:
	_flash.light_energy = 14.0
	create_tween().tween_property(_flash, "light_energy", 0.0, 0.5)

## The other one is having theirs taken.
func _their_photograph() -> void:
	if _flash.light_energy < 1.0:
		HeightsParts.play(self, "shutter", Vector3.ZERO, -6.0)
		_light()

func coop_asked(player: Player, how: StringName, _value: Variant) -> void:
	if player.global_position.distance_to(global_position) > 6.0:
		return
	if how == &"look" and what == "telescope":
		get_tree().call_group(&"heights_wheel", &"telescope")
	elif how == &"flash" and what == "photo":
		_their_photograph()

func coop_told(how: StringName, _value: Variant) -> void:
	if Coop.guest and how == &"flash":
		_their_photograph()

func _input(event: InputEvent) -> void:
	if _camera and event is InputEventMouseMotion:
		_mouse += event.relative

func _process(delta: float) -> void:
	if not _camera:
		return
	if HeightsParts.in_menu(_player):
		_mouse = Vector2.ZERO
		return
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.15)
	_look -= stick * delta * 0.35 + _mouse * 0.00035
	_mouse = Vector2.ZERO
	_look.y = clampf(_look.y, -0.35, 0.6)
	_camera.global_rotation = Vector3(_look.y, _look.x, 0)
	if not _armed:
		_armed = not Input.is_action_pressed(&"interact")
	elif Input.is_action_just_pressed(&"interact") or Input.is_action_just_pressed(&"fire") or Game.in_combat():
		_look_away()

func _look_away() -> void:
	if not _camera:
		return
	_camera.queue_free()
	_camera = null
	HeightsParts.let_go(_player)
	_busy = false

func _physics_process(delta: float) -> void:
	if _run < 0.0 or not is_instance_valid(_player):
		return
	HeightsParts.in_menu(_player)
	_run += delta * lerpf(3.0, 8.5, minf(_run / 14.0, 1.0))
	var long := _curve.get_baked_length()
	var at := _curve.sample_baked(minf(_run, long), true)
	var ahead := _curve.sample_baked(minf(_run + 1.0, long), true)
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	if ahead.distance_to(at) > 0.2:
		var want := atan2(-(ahead.x - at.x), -(ahead.z - at.z))
		_player.view.set_facing(lerp_angle(_player.view.yaw, want, 1.0 - exp(-9.0 * delta)), -0.15)
	if _run >= long:
		_run = -1.0
		_busy = false
		if _player.alive and not Story.in_cutscene:
			_player.set_control(true)
		_player.velocity = (at - _curve.sample_baked(long - 1.0, true)).normalized() * 5.0
		Fx.burst(&"dust", at, Vector3.UP, 1.5)
