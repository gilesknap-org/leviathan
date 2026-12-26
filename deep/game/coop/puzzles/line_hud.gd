class_name LineHud extends CanvasLayer
# The bracket on what would be caught, and beside the reticle what the line is doing.

## Metres left on the drum: nothing worth the name, and how long before that the gauge begins to colour.
const END := 0.3
const WARN := 4.0

var tool: LineTool
var _face := Control.new()
var _close := 0.0
var _at := Vector2.ZERO
var _last: Node3D
var _shown := 0.0
## 0 to 1 as the drum runs out, and whether that has been told.
var _bare := 0.0
var _told := false

func _init() -> void:
	layer = 9
	name = "LineHud"

func setup(of: LineTool) -> void:
	tool = of
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_all)
	add_child(_face)

func _process(delta: float) -> void:
	var on := is_instance_valid(tool.player) and tool.player.alive and tool.player.controlled
	visible = on
	if not on:
		return
	var aim := tool.target if is_instance_valid(tool.target) else null
	_close = move_toward(_close, 1.0 if aim else 0.0, delta * 9.0)
	if aim != _last:
		if aim and not tool.on_line():
			Settings.rumble(0.0, 0.12, 0.03)
		_last = aim
		_close = 0.0
	_shown = move_toward(_shown, 1.0 if tool.on_line() else 0.0, delta * 5.0)
	_mind_the_end(delta)
	_face.queue_redraw()

## Whoever walks on with nothing left on the drum is held, and ought to know by what.
func _mind_the_end(delta: float) -> void:
	var left := CoopLine.DRUM - _out() if tool.on_line() else CoopLine.DRUM
	_bare = move_toward(_bare, clampf(1.0 - (left - END) / WARN, 0.0, 1.0), delta * 4.0)
	if left < END and not _told:
		_told = true
		Sfx.play(&"ui_deny", null, -4.0)
		Settings.rumble(0.35, 0.2, 0.16)
	elif left > END * 4.0:
		_told = false

func _out() -> float:
	return tool.line().length if tool.line().locked else tool.line().used

func _draw_all() -> void:
	var camera := tool.player.view.camera
	var size := _face.size
	var thing := tool.target if is_instance_valid(tool.target) else (tool.refused if is_instance_valid(tool.refused) else null)
	if thing and not (tool.on_line() and tool.hanging):
		var at := CoopLine.chest(thing) if thing is CharacterBody3D else thing.global_position
		if not camera.is_position_behind(at):
			_bracket(camera.unproject_position(at), camera.global_position.distance_to(at), thing == tool.target, thing)
	if _shown > 0.01:
		_gauge(size * 0.5)

func _bracket(at: Vector2, far: float, good: bool, thing: Node3D) -> void:
	var s := _face.size.y / 1080.0
	var half := lerpf(34.0, 21.0, ease(_close, 0.4)) * s if good else 34.0 * s
	var ink := Look.AMBER if good else Color(Look.DIM, 0.6)
	var wheel: bool = thing is LineRing and thing.running()
	if wheel:
		# A wheel is bracketed by a circle, a plate or a partner by corners.
		for i in 3 if good else 4:
			var a := TAU * i / (3.0 if good else 4.0) - PI * 0.5
			_face.draw_arc(at, half, a + 0.25, a + (1.85 if good else 0.8), 12, ink, 2.5 * s, true)
	else:
		var arm := half * (0.55 if good else 0.3)
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				var corner := at + Vector2(x, y) * half
				_face.draw_line(corner, corner - Vector2(x * arm, 0), ink, 2.5 * s, true)
				_face.draw_line(corner, corner - Vector2(0, y * arm), ink, 2.5 * s, true)
	var font := Look.font(&"SemiBold")
	_face.draw_string(font, at + Vector2(half + 8 * s, 6 * s), "%d m" % roundi(far), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s), ink)

## Line out as a drum filling up, the load as a thick arc, and a boot for each pair of planted feet.
func _gauge(centre: Vector2) -> void:
	var line := tool.line()
	if not is_instance_valid(line):
		return
	# Read from a sofa as well as from a desk.
	var s := _face.size.y / 1080.0 * 1.4
	var at := centre + Vector2(-115, 0) * s
	var r := 25.0 * s
	var out := clampf(_out() / CoopLine.DRUM, 0.0, 1.0)
	var pale := Color(Look.BONE.lerp(Look.AMBER, minf(_bare * 1.5, 1.0)).lerp(Look.RED, clampf(_bare * 3.0 - 2.0, 0.0, 1.0)), 0.9 * _shown)
	# Dark behind it, or pale ink is lost on a wall the lamp is shining on.
	_face.draw_circle(at, r + 4 * s, Color(Look.INK, 0.55 * _shown), true, -1.0, true)
	_face.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * out, 40, pale, lerpf(2.5, 5.0, _bare) * s, true)
	if _bare > 0.95:
		# Not by colour alone: the ring is shut, with a stop across it.
		for x: float in [-3.5, 3.5]:
			_face.draw_line(at + Vector2(x * s, -r - 7 * s), at + Vector2(x * s, -r + 7 * s), pale, 3 * s, true)
	var pull := clampf(tool.tension / 2.0, 0.0, 1.0)
	if pull > 0.04:
		var ink := Look.AMBER.lerp(Look.RED, clampf(pull * 1.4 - 0.5, 0.0, 1.0))
		_face.draw_arc(at, r - 6 * s, PI * 0.5 - PI * pull, PI * 0.5 + PI * pull, 30, Color(ink, _shown), 5 * s, true)
	var font := Look.font(&"SemiBold")
	var metres := "%d" % roundi(_out())
	var wide := font.get_string_size(metres, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s)).x
	_face.draw_string(font, at + Vector2(-wide * 0.5, 6 * s), metres, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s), pale)
	if tool.still():
		_boot(at + Vector2(-r - 24 * s, r * 0.5), s, Look.AMBER, true)
	var other := line.beyond(tool.slot)
	if other.begins_with("@"):
		var grip: Dictionary = line.grips[1 - tool.slot]
		_boot(at + Vector2(-r - 24 * s, -r * 0.6), s, Look.BONE, grip.braced or grip.plug != "")

func _boot(at: Vector2, s: float, ink: Color, planted: bool) -> void:
	var shape := PackedVector2Array([Vector2(-5, -11), Vector2(2, -11), Vector2(2, -1), Vector2(11, 2), Vector2(11, 6), Vector2(-5, 6)])
	for i in shape.size():
		shape[i] = at + shape[i] * s
	_face.draw_circle(at + Vector2(3, -1) * s, 16 * s, Color(Look.INK, 0.45 * _shown), true, -1.0, true)
	if planted:
		_face.draw_colored_polygon(shape, Color(ink, _shown))
		_face.draw_line(at + Vector2(-8, 9) * s, at + Vector2(14, 9) * s, Color(ink, _shown), 2 * s)
	else:
		shape.append(shape[0])
		_face.draw_polyline(shape, Color(Look.BONE, 0.6 * _shown), 1.5 * s, true)
