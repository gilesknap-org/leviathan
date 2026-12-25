class_name AutoResolution extends Node
# "Game resolution: Automatic". Lowers the resolution of the world when the graphics card cannot keep up with the screen, and raises it
# again when it can. Every change is a small jolt to light and fog that settle over frames, so it takes few and coarse steps.

## The smoothing that goes with full size (2x MSAA, for "Best" only) is the first thing to go: it costs a tenth and is hardly missed.
const STEPS: Array[Dictionary] = [
	{scale = 1.0, msaa = true, share = 1.13}, {scale = 1.0, msaa = false, share = 1.0}, {scale = 0.77, msaa = false, share = 0.81},
	{scale = 0.67, msaa = false, share = 0.69}, {scale = 0.59, msaa = false, share = 0.61}, {scale = 0.55, msaa = false, share = 0.57},
]
# share: time for a picture against full size, measured at 4K. The upscaler and what is always drawn at full size eat half the gain,
# which is why nothing lies between 1 and 0.77.

## Faster screens than this are not worth a softer picture.
const MOST := 90.0
## Shares of the time there is for one picture. Down when fuller than FULL, to a step that should come to AIM; up when that should come to ROOMY.
const FULL := 0.94
const AIM := 0.91
const ROOMY := 0.85
const PATIENCE := 12.0
const LONGEST := 240.0

var step := 1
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

signal stepped

func _ready() -> void:
	active = active

## The first step the player's settings allow.
func first() -> int:
	return 0 if int(Settings.num(&"antialiasing")) >= 3 else 1

func scale() -> float:
	return STEPS[maxi(step, first())].scale

func msaa() -> bool:
	return STEPS[maxi(step, first())].msaa

## Milliseconds there are for one picture.
static func budget() -> float:
	var rate := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	rate = MOST if rate <= 0.0 else minf(rate, MOST)
	if Engine.max_fps > 0:
		rate = minf(rate, Engine.max_fps)
	return 1000.0 / rate

func _process(delta: float) -> void:
	var tree := get_tree()
	if tree.current_scene != _scene:
		_scene = tree.current_scene
		_wait = 4.0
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
	var now := maxi(step, first())
	if busy > room * FULL:
		_good = 0.0
		_full += 2 if busy > room * 1.2 else 1
		if _full < 2 or now == STEPS.size() - 1:
			return
		if _since_up < 20.0:
			# The last step up was one too many: longer before the next try.
			_patience = minf(_patience * 2.5, LONGEST)
		var to := now + 1
		while to < STEPS.size() - 1 and _guess(busy, now, to) > room * AIM:
			to += 1
		_go(to)
		return
	_full = 0
	_good += time
	if now == first():
		return
	# A card with little to do slows itself down and its times say less than it can. So a step up is tried now and then on trust.
	var sure := _guess(busy, now, now - 1) < room * ROOMY
	if _good > (_patience if sure else _patience * 5.0):
		_since_up = 0.0
		_go(now - 1)

func _guess(busy: float, from: int, to: int) -> float:
	return busy * float(STEPS[to].share) / float(STEPS[from].share)

func _go(to: int) -> void:
	step = to
	_full = 0
	_good = 0.0
	_wait = 1.0
	stepped.emit()
