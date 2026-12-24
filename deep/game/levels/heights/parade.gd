class_name HeightsParade extends Node3D
# The parade: the shed opens, the float rolls out with Haldie on it, he gets down, and it goes wrong.

signal won

@export var haldie: HeightsHaldie
@export var fight: EncounterZone
## Where the float goes, in level space. It starts at the first point.
@export var path: Array = [[-31.5, 0, -10.6], [-31.5, 0, -2.6], [-29.5, 0, -0.6], [-20, 0, 0.0], [-15.5, 0, 0.0]]
@export var down := Vector3(-11, 0.05, 0.0)

var rolling := false
var over := false
var jingle: AudioStreamPlayer
var _float := HeightsParts.body(&"wood")
var _door := HeightsParts.body(&"wood")
var _curve := Curve3D.new()
var _at := 0.0
var _pitch := 1.0

func _ready() -> void:
	add_to_group(&"heights_parade")
	for p: Array in path:
		_curve.add_point(Vector3(p[0], p[1], p[2]))
	_float.name = "Float"
	_float.add_child(HeightsParts.part(self, "float"))
	HeightsParts.block(_float, Vector3(3.8, 0.95, 6.6), Vector3(0, 0.52, 0))
	add_child(_float)
	_door.name = "Shutter"
	_door.add_child(HeightsParts.part(self, "shutter"))
	HeightsParts.block(_door, Vector3(5.6, 5.4, 0.16), Vector3(0, 2.7, 0))
	add_child(_door)
	_door.global_position = Vector3(-31.5, 0, -7.05)
	jingle = AudioStreamPlayer.new()
	jingle.stream = HeightsParts.sound("jingle")
	if jingle.stream is AudioStreamOggVorbis:
		jingle.stream.loop = true
	jingle.bus = &"Music"
	jingle.volume_db = -4.0
	add_child(jingle)
	_put(0.0)
	if haldie:
		haldie.riding = true
		haldie.phase_changed.connect(_on_phase)
		haldie.died.connect(func(_e: Enemy) -> void: _finish())
		_seat.call_deferred()
	if Game.flag(&"heights_parade_done"):
		over = true
		_leave_float.call_deferred()

func _leave_float() -> void:
	_put(_curve.get_baked_length())
	_door.position.y = 5.2

func _seat() -> void:
	if is_instance_valid(haldie) and not over:
		haldie.global_position = _float.to_global(Vector3(0, 1.18, 0))
		haldie.global_rotation.y = _float.global_rotation.y

func _put(at: float) -> void:
	_at = at
	var p := _curve.sample_baked(at, true)
	var ahead := _curve.sample_baked(minf(at + 1.2, _curve.get_baked_length()), true) - _curve.sample_baked(maxf(at - 1.2, 0.0), true)
	_float.global_position = p
	if ahead.length() > 0.1:
		_float.global_rotation.y = atan2(-ahead.x, -ahead.z)

func start() -> void:
	if rolling or over:
		return
	rolling = true
	Story.direct(&"dh_parade")
	jingle.play()
	HeightsParts.play(self, "tannoy", Vector3(6, 6, -8), 2.0, 1.0, 120.0)
	var t := create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(_door, "position:y", _door.position.y + 5.2, 2.6)
	Sfx.play(&"door_open", _door.global_position, 6.0)
	await t.finished
	var long := _curve.get_baked_length()
	while _at < long - 0.02:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var d := get_physics_process_delta_time()
		_put(minf(_at + d * 2.7 * clampf(minf(_at + 0.4, long - _at + 0.25), 0.25, 1.0), long))
		_seat()
	await get_tree().create_timer(0.7, false).timeout
	await haldie.jump_down(down)
	fight.start()
	haldie.alert(HeightsParts.player(self).global_position)

func _on_phase(phase: int) -> void:
	_pitch = [1.0, 0.86, 0.7][phase - 1]

func _process(delta: float) -> void:
	if jingle.playing:
		# The band runs down as he does
		jingle.pitch_scale = move_toward(jingle.pitch_scale, _pitch, delta * 0.15)

func _finish() -> void:
	over = true
	_pitch = 0.12
	Game.set_flag(&"heights_parade_done")
	won.emit()
	await get_tree().create_timer(5.0, false).timeout
	jingle.stop()
