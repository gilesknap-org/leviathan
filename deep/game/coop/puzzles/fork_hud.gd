class_name ForkHud extends CanvasLayer
# A bracket on the frill that would hear the fork, shaped like the note: narrow and tall for high, broad and low for low.

var tool: ForkTool
var _face := Control.new()

func _init() -> void:
	layer = 9

func setup(of: ForkTool) -> void:
	tool = of
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_all)
	add_child(_face)

func _process(_delta: float) -> void:
	visible = is_instance_valid(tool.player) and tool.player.controlled and tool.player.alive
	if visible:
		_face.queue_redraw()

func _draw_all() -> void:
	var s := _face.size.y / 1080.0
	var ear := tool.target
	if is_instance_valid(ear):
		var camera := tool.player.view.camera
		if not camera.is_position_behind(ear.global_position):
			var at := camera.unproject_position(ear.global_position)
			var good := ear.hears(tool.note)
			_mark(at, 34.0 * s, tool.note, Look.AMBER if good else Color(Look.DIM, 0.6), 3.0 * s)
			var left: float = maxf(ear.left.high, ear.left.low)
			if left > 0.0:
				_face.draw_arc(at, 52 * s, -PI * 0.5, -PI * 0.5 + TAU * clampf(left / ear.holds, 0.0, 1.0), 40, Look.BONE, 3 * s, true)
	# Which fork is in the belt: on the right, as the line's gauge is on the left.
	var mine := Vector2(_face.size.x * 0.5 + 160 * s, _face.size.y * 0.5)
	_face.draw_circle(mine, 32 * s, Color(Look.INK, 0.45), true, -1.0, true)
	_mark(mine, 17 * s, tool.note, Color(Look.BONE, 0.85), 2.5 * s)

func _mark(at: Vector2, r: float, note: String, ink: Color, w: float) -> void:
	var half := Vector2(r * 0.45, r) if note == "high" else Vector2(r * 1.15, r * 0.5)
	for side: float in [-1.0, 1.0]:
		_face.draw_line(at + Vector2(side * half.x, -half.y), at + Vector2(side * half.x, half.y * 0.6), ink, w, true)
	_face.draw_line(at + Vector2(-half.x, half.y * 0.6), at + Vector2(half.x, half.y * 0.6), ink, w, true)
	_face.draw_line(at + Vector2(0, half.y * 0.6), at + Vector2(0, half.y * 1.1), ink, w, true)
