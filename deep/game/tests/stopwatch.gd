class_name Stopwatch extends Node
# Times everything the game itself does in _process and _physics_process, without drawing.

class Edge extends Node:
	var on_frame: Callable
	var on_tick: Callable
	func _process(_delta: float) -> void:
		on_frame.call()
	func _physics_process(_delta: float) -> void:
		on_tick.call()

var _start := 0
var _tick_start := 0
var _frames := 0.0
var _ticks := 0.0
var _frame_count := 0
var _tick_count := 0

func _ready() -> void:
	for first: bool in [true, false]:
		var edge := Edge.new()
		edge.process_priority = -10000 if first else 10000
		edge.process_physics_priority = edge.process_priority
		edge.on_frame = _begin_frame if first else _end_frame
		edge.on_tick = _begin_tick if first else _end_tick
		add_child(edge)

func _begin_frame() -> void:
	_start = Time.get_ticks_usec()

func _end_frame() -> void:
	_frames += (Time.get_ticks_usec() - _start) / 1000.0
	_frame_count += 1

func _begin_tick() -> void:
	_tick_start = Time.get_ticks_usec()

func _end_tick() -> void:
	_ticks += (Time.get_ticks_usec() - _tick_start) / 1000.0
	_tick_count += 1

## Mean milliseconds since last asked: [per frame, per physics tick].
func lap() -> Array[float]:
	var out: Array[float] = [_frames / maxi(_frame_count, 1), _ticks / maxi(_tick_count, 1)]
	_frames = 0.0
	_ticks = 0.0
	_frame_count = 0
	_tick_count = 0
	return out
