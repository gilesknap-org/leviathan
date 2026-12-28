class_name CutscenePlayer extends CanvasLayer
# Runs a cutscene: letterbox, camera along a Cutscene node's shots, lines, hold to skip.
# A scene directed in code (res://cutscenes/<id>.gd, see Staging) comes before one placed in the level;
# with neither, the words play over the player's own view.

const BAR := 0.105
const SKIP_TIME := 0.9

var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _black := ColorRect.new()
var _hint := PromptLabel.new()
var _ring: ColorRect
var _camera := Camera3D.new()
var _running := false
var _skip := 0.0
var _hint_for := 0.0
var _scene: Cutscene
var _bars := 0.0
var _elapsed := 0.0
var _showing := 0
var _ready_scenes: Array[Resource] = []

signal _ended

func _exit_tree() -> void:
	if not _camera.is_inside_tree():
		_camera.free()

func _init() -> void:
	layer = 50
	for bar: ColorRect in [_black, _top, _bottom]:
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.color.a = 0.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.top_level = true

func _ready() -> void:
	_hint.set_text(Coop.skip_hint(), 20)
	_hint.modulate.a = 0.0
	add_child(_hint)
	_ring = ColorRect.new()
	_ring.color = Look.AMBER
	_ring.size = Vector2(0, 2)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ring)

func is_black() -> bool:
	return _black.color.a >= 1.0

func _process(delta: float) -> void:
	_bars = move_toward(_bars, (_scene.bars if _scene else 1.0) if _running else 0.0, delta * 1.6)
	var size := get_viewport().get_visible_rect().size
	var height := size.y * BAR * ease(_bars, -2.0)
	_top.size = Vector2(size.x, height)
	_bottom.size = Vector2(size.x, height)
	_bottom.position.y = size.y - height
	_hint.position = Vector2(size.x - _hint.size.x - 60, size.y - 58)
	_ring.position = Vector2(size.x - _hint.size.x - 60, size.y - 20)
	_hint_for = maxf(_hint_for - delta, 0.0)
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _running and _hint_for > 0.0 else 0.0, delta * 4.0)
	if not _running:
		_ring.size.x = 0.0
		_black.color.a = move_toward(_black.color.a, 0.0, delta * 1.6)
		return
	_black.color.a = _scene.darkness() if _scene else 0.0
	_elapsed += delta
	_hint.set_text(Coop.skip_hint(), 20)
	if Coop.partner_skips():
		_hint_for = 2.0
	if Input.is_action_pressed(&"interact") or Input.is_action_pressed(&"jump"):
		_hint_for = 2.0
		_skip += delta
		if _skip >= SKIP_TIME and Coop.may_skip():
			_finish()
	else:
		_skip = maxf(_skip - delta * 3.0, 0.0)
	_ring.size.x = _hint.size.x * clampf(_skip / SKIP_TIME, 0.0, 1.0)

func _input(event: InputEvent) -> void:
	if _running and event.is_pressed() and not event is InputEventMouseMotion:
		_hint_for = 2.0

func play(id: StringName, lines: Array, seen := false) -> void:
	_running = not seen
	_skip = 0.0
	_scene = _find(id)
	var players := get_tree().get_nodes_in_group(&"player")
	for p in players:
		p.set_control(false)
	if _scene:
		add_child(_camera)
		_scene.begin(_camera)
	if not seen:
		_showing += 1
		_speak(_showing, lines, _scene.length if _scene else 0.0)
		await _ended
	Story.hush()
	if _scene and is_instance_valid(_scene):
		_scene.end(_camera)
	_scene = null
	if _camera.is_inside_tree():
		remove_child(_camera)
	for p in players:
		if is_instance_valid(p):
			p.view.camera.make_current()
			p.set_control(true)

## Leave at once, without waiting for anything.
func abort() -> void:
	if _running:
		_finish()

## Read the scenes of a level ahead of time, so that none of them starts with a stall.
func prepare(level: Level) -> void:
	_ready_scenes.clear()
	var ids: Array[StringName] = [level.intro_cutscene, level.outro_cutscene]
	for node: Cutscene in get_tree().get_nodes_in_group(&"cutscene"):
		ids.append(node.id)
	for id in ids:
		var path := "res://cutscenes/%s.gd" % id
		if id and ResourceLoader.exists(path):
			_ready_scenes.append(load(path))

func scripts() -> Array[GDScript]:
	var out: Array[GDScript] = []
	out.assign(_ready_scenes.filter(func(s: Resource) -> bool: return s is GDScript))
	return out

func _finish() -> void:
	_running = false
	_ended.emit()

func _speak(showing: int, lines: Array, at_least: float) -> void:
	_elapsed = 0.0
	for entry: Dictionary in lines:
		await get_tree().create_timer(_scene.pause_before(entry) if _scene else float(entry.get("wait", 0.4)), false).timeout
		if not _mine(showing):
			return
		if _scene:
			_scene.cue_line(StringName(entry.get("id", "")))
		await Story.say_line(entry)
		if not _mine(showing):
			return
	var left := maxf(at_least - _elapsed, 0.8)
	await get_tree().create_timer(left, false).timeout
	if _mine(showing):
		_finish()

## Whether that showing still runs. One cut short waits on for its next line, and the same scene may have begun again.
func _mine(showing: int) -> bool:
	return _running and _showing == showing

func _find(id: StringName) -> Cutscene:
	var placed: Cutscene
	for node: Cutscene in get_tree().get_nodes_in_group(&"cutscene"):
		if node.id == id:
			placed = node
	var directed := "res://cutscenes/%s.gd" % id
	if ResourceLoader.exists(directed) and is_instance_valid(Game.level):
		var staged: Staging = (load(directed) as GDScript).new()
		staged.id = id
		staged.name = String(id).to_pascal_case()
		staged.temporary = true
		if placed:
			# The level goes on listening to its own node.
			staged.flag_after = placed.flag_after
			staged.started.connect(placed.started.emit)
			staged.line_spoken.connect(placed.line_spoken.emit)
			staged.finished.connect(placed.finished.emit)
		Game.level.add_child(staged)
		return staged
	if placed:
		return placed
	var path := "res://cutscenes/%s.tscn" % id
	if ResourceLoader.exists(path) and is_instance_valid(Game.level):
		var made := (load(path) as PackedScene).instantiate() as Cutscene
		if made:
			made.id = id
			made.temporary = true
			Game.level.add_child(made)
			return made
	return null
