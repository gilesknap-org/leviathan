class_name AutoResolution extends Node
# "Game resolution: Automatic". Lowers the resolution of the world when the graphics card cannot keep up with the screen, and raises it
# again when it can. Light and fog settle anew after each change, over a few pictures, so changes are few.

const STEPS: Array[float] = [1.0, 0.88, 0.77, 0.67, 0.59, 0.55]
## Time for a picture against full size, measured at 4K on Ultra. Shadows and all that does not go by the pixel stay as they are.
const SHARE: Array[float] = [1.0, 0.85, 0.70, 0.59, 0.51, 0.47]

## Faster screens than this are not worth a softer picture.
const MOST := 90.0
## Shares of the time there is for one picture. Down when fuller than FULL, to a step that should come to AIM; up when that should come to ROOMY.
const FULL := 0.94
const AIM := 0.91
const ROOMY := 0.85
const PATIENCE := 12.0
const LONGEST := 240.0

var step := 0
## Off: the player has chosen a fixed value.
var active := false:
	set(on):
		active = on
		set_process(on)
		if is_inside_tree():
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)

var _times: Array[float] = []
var _window := 0.0
var _full := 0
var _good := 0.0
var _patience := PATIENCE
var _since_up := INF
var _wait := 3.0
var _scene: Node
## The step a cutscene would like. It is taken when the scene goes black, or not at all.
var _due := -1

signal stepped

func _ready() -> void:
	# Where it was the last time: no need to find that out again in the first seconds of every game
	step = clampi(int(Settings.num(&"auto_step")), 0, STEPS.size() - 1)
	active = active

func scale() -> float:
	return STEPS[step]

## Milliseconds there are for one picture.
static func budget() -> float:
	var rate := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	rate = 60.0 if rate <= 0.0 else minf(rate, MOST)
	if Engine.max_fps > 0:
		rate = minf(rate, Engine.max_fps)
	return 1000.0 / rate

func _process(delta: float) -> void:
	var tree := get_tree()
	if tree.current_scene != _scene:
		_scene = tree.current_scene
		_wait = 2.0
	if not Story.in_cutscene:
		_due = -1
	elif _due >= 0 and Story.in_black():
		_go(_due)
	if not Game.level or tree.paused or delta > 0.25:
		_forget()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_times.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	_window += delta
	if _window >= 1.0 and _times.size() >= 15:
		_times.sort()
		judge(_times[int(_times.size() * 0.85)], budget(), _window)
		_times.clear()
		_window = 0.0

func _forget() -> void:
	_times.clear()
	_window = 0.0
	_full = 0

## Once a second: `busy` is what a full picture took the card, `room` what it may take.
func judge(busy: float, room: float, time := 1.0) -> void:
	_since_up += time
	if busy > room * FULL:
		_good = 0.0
		_full += 2 if busy > room * 1.2 else 1
		if _full < 2 or step == STEPS.size() - 1:
			return
		if _since_up < 20.0:
			# The last step up was one too many: longer before the next try.
			_patience = minf(_patience * 2.5, LONGEST)
		var to := step + 1
		while to < STEPS.size() - 1 and _guess(busy, to) > room * AIM:
			to += 1
		_go(to)
		return
	_full = 0
	_good += time
	if step == 0:
		return
	# A card with little to do slows itself down and its times say less than it can. So a step up is tried now and then on trust.
	var sure := _guess(busy, step - 1) < room * ROOMY
	if _good > (_patience if sure else _patience * 5.0):
		_since_up = 0.0
		_go(step - 1)

func _guess(busy: float, to: int) -> float:
	return busy * SHARE[to] / SHARE[step]

func _go(to: int) -> void:
	_due = to if Story.in_cutscene and not Story.in_black() else -1
	if _due >= 0:
		_full = 0
		_good = 0.0
		return
	step = to
	Settings.values.auto_step = step
	Settings.save()
	_full = 0
	_good = 0.0
	_wait = 1.0
	stepped.emit()
