class_name Lips extends Node
# Moves the mouth of one of Kettle's people with their recorded lines, over whatever clip is playing, and lets them glance
# at the player while they talk. The mouths were worked out beforehand: core/lips.json, made by tools/voice/lips.py.
# Does nothing between lines, and nothing at all to a model without the shapes.

const TABLE := "res://core/lips.json"
const MOUTH: Array[StringName] = [&"mouth_open", &"mouth_o", &"press"]
## Most an eye turns, and how near the player must be.
const TURN := 0.42
const NEAR := 5.0

static var _table := {}

var who := ""
## Off for a cutscene's own directions.
var glances := true

## Three lists for each face mesh: which of its shapes are MOUTH.
var _faces: Array[MeshInstance3D] = []
var _shapes: Array[PackedInt32Array] = []
var _was := PackedFloat32Array([0.0, 0.0, 0.0])
var _player: AnimationPlayer
var _bones: Skeleton3D
var _eyes := PackedInt32Array()
var _head := -1
var _eyelids: MeshInstance3D
var _blink := PackedInt32Array()
var _wide := -1
var _resting := 0.0
var _track := PackedByteArray()
var _clock := 0.0
var _gaze := 0.0
var _side := Quaternion.IDENTITY

## Give `model` a mouth for the lines `speaker` has in core/script.json. Null when it has none to move.
static func give(model: Node, speaker: StringName) -> Lips:
	if model.has_node(^"Lips"):
		return model.get_node(^"Lips")
	var faces: Array[MeshInstance3D] = []
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.find_blend_shape_by_name(MOUTH[0]) >= 0:
			faces.append(m)
	if faces.is_empty():
		return null
	var l := Lips.new()
	l.name = "Lips"
	l.who = String(speaker)
	l._faces = faces
	# Gently lower only the resting lids. A startle still opens them and
	# the recorded blink can finish all the way to shut.
	l._resting = {"kit": 0.055, "olwen": 0.015, "lamb": 0.15, "dobbs": 0.055, "anselm": 0.04}.get(l.who, 0.0)
	if l._resting > 0.0:
		for face in faces:
			if not face.name.ends_with("_head"):
				continue
			l._eyelids = face
			l._wide = face.find_blend_shape_by_name(&"eyes_wide")
			for key: StringName in [&"blink_l", &"blink_r"]:
				var index := face.find_blend_shape_by_name(key)
				if index >= 0:
					l._blink.append(index)
	for m in faces:
		l._shapes.append(PackedInt32Array(MOUTH.map(func(s: StringName) -> int: return m.find_blend_shape_by_name(s))))
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found:
		l._bones = found[0]
		l._head = l._bones.find_bone("head")
		for eye: String in ["eye_r", "eye_l"]:
			if l._head >= 0 and l._bones.find_bone(eye) >= 0:
				l._eyes.append(l._bones.find_bone(eye))
	found = model.find_children("*", "AnimationPlayer", true, false)
	if found:
		l._player = found[0]
		l._player.mixer_applied.connect(l._over)
	model.add_child(l)
	return l

func _ready() -> void:
	set_process(false)
	Story.line_started.connect(_on_line)
	Story.line_cut.connect(func() -> void: _track = PackedByteArray())

func _on_line(id: StringName) -> void:
	if _table.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_table = read if read is Dictionary else {fps = 30, lines = {}}
	var entry: Dictionary = _table.lines.get(String(id), {})
	if entry.get("who", "") == who:
		_track = String(entry.mouth).to_ascii_buffer()
		_clock = 0.0
		set_process(true)
	elif _track:
		_track = PackedByteArray()

func _process(delta: float) -> void:
	_clock += delta
	var voice := Story.voice_at()
	if voice >= 0.0 and absf(voice - _clock) > 0.05:
		_clock = voice
	var want := Vector3.ZERO
	var at := _clock * float(_table.fps)
	var i := int(at)
	if i * 2 + 3 < _track.size():
		want = _frame(i).lerp(_frame(i + 1), at - i)
	elif _track:
		_track = PackedByteArray()
	var step := 1.0 if _track else 1.0 - exp(-14.0 * delta)
	_was[0] = lerpf(_was[0], want.x, step)
	_was[1] = lerpf(_was[1], want.y, step)
	_was[2] = lerpf(_was[2], want.z, step)
	_glance(delta)
	if not _track and _was[0] + _was[1] + _was[2] + _gaze < 0.02:
		_rest()
	elif not _player or not _player.is_playing():
		_over()

## How open, how round and how firmly shut.
func _frame(i: int) -> Vector3:
	var side := _digit(_track[i * 2 + 1])
	return Vector3(_digit(_track[i * 2]) / 35.0, side / 17.0 if side < 18 else 0.0, (side - 18) / 17.0 if side >= 18 else 0.0)

func _digit(letter: int) -> int:
	return letter - 48 if letter < 58 else letter - 55

## Laid over the clip, once it has moved the face.
func _over() -> void:
	if _eyelids and not Story.in_cutscene:
		var wide := _eyelids.get_blend_shape_value(_wide) if _wide >= 0 else 0.0
		var floor_value := _resting * maxf(0.0, 1.0 - 2.0 * wide)
		for blink in _blink:
			if _eyelids.get_blend_shape_value(blink) < floor_value:
				_eyelids.set_blend_shape_value(blink, floor_value)
	if not is_processing():
		return
	for f in _faces.size():
		for s in 3:
			var shape := _shapes[f][s]
			# Clips purse and press lips themselves: leave those alone while the line does not need them
			if shape >= 0 and (s == 0 or _was[s] > 0.02):
				_faces[f].set_blend_shape_value(shape, _was[s])
	if _gaze > 0.01:
		for eye in _eyes:
			var own := _bones.get_bone_pose_rotation(eye)
			var up := _bones.get_bone_global_rest(_bones.get_bone_parent(eye)).basis.get_rotation_quaternion()
			var straight := _bones.get_bone_global_rest(eye).basis.get_rotation_quaternion()
			_bones.set_bone_pose_rotation(eye, own.slerp(up.inverse() * _side * straight, _gaze))

## Two or three seconds at the player, then back to the clip's own eyes for one.
func _glance(delta: float) -> void:
	var on := false
	var cam := get_viewport().get_camera_3d()
	if _track and glances and _eyes and cam and not Story.in_cutscene and fmod(_clock, 3.6) < 2.5:
		var head := _bones.global_transform * _bones.get_bone_global_pose(_head)
		var to := cam.global_position - _bones.global_transform * _bones.get_bone_global_pose(_eyes[0]).origin
		if to.length() < NEAR:
			# The way to the player as the head sees it, when it is held straight
			var way := (_bones.get_bone_global_rest(_head).basis.orthonormalized() * (head.basis.orthonormalized().inverse() * to)).normalized()
			if way.z < -0.35:
				on = true
				var side := Quaternion(Vector3.FORWARD, way)
				_side = Quaternion.IDENTITY.slerp(side, minf(1.0, TURN / maxf(side.get_angle(), 0.001)))
	_gaze = move_toward(_gaze, 1.0 if on else 0.0, delta * 12.0)

func _rest() -> void:
	for f in _faces.size():
		for s in 3:
			if _shapes[f][s] >= 0:
				_faces[f].set_blend_shape_value(_shapes[f][s], 0.0)
	for eye in _eyes:
		_bones.reset_bone_pose(eye)
	_was.fill(0.0)
	_gaze = 0.0
	set_process(false)
