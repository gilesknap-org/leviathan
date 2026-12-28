class_name Cutscene extends Node3D
# A staged cutscene. Child Marker3D nodes are the camera path in tree order (use CameraShot for
# timing); child CutsceneCue nodes move actors. Words come from core/script.json by `id`.

signal started
signal line_spoken(line_id: StringName)
signal finished

@export var id := &""
## Minimum length. The scene also lasts until its last line has been said.
@export var length := 0.0
## Shown only while the cutscene runs (actors, props).
@export var stage: Node3D
## Set when it ends, skipped or not.
@export var flag_after := &""

var temporary := false
## The black bars above and below the picture: 0 for a scene seen through the player's own eyes.
var bars := 1.0
var _camera: Camera3D
var _shots: Array[Dictionary] = []
var _time := 0.0
var _playing := false
var _cues: Array[CutsceneCue] = []

func _ready() -> void:
	add_to_group(&"cutscene")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if stage:
		stage.hide()
	set_process(false)

func begin(camera: Camera3D) -> void:
	_camera = camera
	_time = 0.0
	_playing = true
	_cues.clear()
	for child in find_children("*", "Node", true, false):
		if child is CutsceneCue:
			(child as CutsceneCue).done = false
			_cues.append(child)
	_plan()
	if stage:
		stage.show()
	if _shots:
		_place()
		camera.make_current()
	set_process(true)
	started.emit()
	# Once whoever stages it has built the rest
	(func() -> void: RestPaint.hold(self)).call_deferred()

## Silence before a line, in seconds.
func pause_before(entry: Dictionary) -> float:
	return float(entry.get("wait", 0.4))

## How black the picture is, 0 to 1.
func darkness() -> float:
	return 0.0

func _plan() -> void:
	_shots.clear()
	var markers := get_children().filter(func(n: Node) -> bool: return n is Marker3D)
	var clock := 0.0
	for i in markers.size():
		var m: Marker3D = markers[i]
		var shot := m as CameraShot
		var travel: float = shot.travel if shot else (4.0 if i else 0.0)
		var cut: bool = shot.cut if shot else i == 0
		if cut or i == 0:
			travel = 0.0
		clock += travel
		_shots.append({node = m, from = clock - travel, at = clock, cut = cut or i == 0,
			until = clock + (shot.hold if shot else 0.0), fov = shot.fov if shot else 60.0,
			target = shot.look_target if shot else null, ease = shot.easing if shot else -1.8})
		clock = _shots[-1].until
	length = maxf(length, clock)

func _process(delta: float) -> void:
	_time += delta
	for cue in _cues:
		if not cue.done and not cue.on_line and _time >= cue.at:
			cue.fire()
	if _shots:
		_place()

func cue_line(line_id: StringName) -> void:
	line_spoken.emit(line_id)
	for cue in _cues:
		if not cue.done and cue.on_line == line_id:
			cue.fire(cue.at)

func _place() -> void:
	var index := 0
	for i in _shots.size():
		if _time >= _shots[i].from:
			index = i
	var shot: Dictionary = _shots[index]
	var here := _aim(shot)
	var fov: float = shot.fov
	if not shot.cut and index > 0 and _time < shot.at:
		var before: Dictionary = _shots[index - 1]
		var t := ease(inverse_lerp(shot.from, shot.at, _time), shot.ease)
		here = _aim(before).interpolate_with(here, t)
		fov = lerpf(before.fov, shot.fov, t)
	# A breath of handheld movement keeps still shots alive.
	if not Settings.on(&"reduce_motion"):
		var wander := Vector3(sin(_time * 0.7) * 0.3, sin(_time * 0.53 + 1.0) * 0.4, sin(_time * 0.41) * 0.2)
		here.basis = here.basis * Basis.from_euler(wander * 0.012)
	_camera.global_transform = here
	_camera.fov = fov

## For tests: whether it runs, and which shot is up.
func playing() -> bool:
	return _playing

func shot_name() -> String:
	var name_ := ""
	for shot in _shots:
		if _time >= shot.from:
			name_ = shot.node.name
	return name_

func _aim(shot: Dictionary) -> Transform3D:
	var at: Transform3D = (shot.node as Node3D).global_transform.orthonormalized()
	var target: Node3D = shot.target
	if target and not at.origin.is_equal_approx(target.global_position):
		return at.looking_at(target.global_position)
	return at

func end(_used: Camera3D) -> void:
	set_process(false)
	_playing = false
	# Skipping must leave the world as if the scene had played out.
	for cue in _cues:
		if not cue.done and cue.fire_on_skip:
			cue.fire()
	if stage:
		stage.hide()
	if flag_after:
		Game.set_flag(flag_after)
	finished.emit()
	if temporary:
		queue_free()
