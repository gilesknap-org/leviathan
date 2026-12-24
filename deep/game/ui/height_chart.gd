class_name HeightChart extends Control
# Marlow and one other, standing on the same floor before Mr Lamb's pencil marks.

const SHAPES := "res://ui/heights/%s.png"
const ROOM := 1.12
## A person, as [half width, height] in shares of the whole height, from the crown down one side.
const PERSON: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.035, 0.99), Vector2(0.052, 0.955), Vector2(0.05, 0.91), Vector2(0.03, 0.87), Vector2(0.034, 0.845),
	Vector2(0.1, 0.82), Vector2(0.128, 0.79), Vector2(0.14, 0.66), Vector2(0.15, 0.5), Vector2(0.142, 0.44), Vector2(0.122, 0.46), Vector2(0.105, 0.64), Vector2(0.095, 0.55),
	Vector2(0.1, 0.46), Vector2(0.085, 0.24), Vector2(0.075, 0.03), Vector2(0.09, 0.0), Vector2(0.02, 0.0), Vector2(0.022, 0.24), Vector2(0.008, 0.45)]

var marlow := 1.98
## Everybody's height, for the marks on the door.
var marks: Array[float] = []

var _id := ""
var _tall := 1.0
var _span := 2.3
## Kept, because what is drawn needs its picture to stay loaded.
var _shapes := {}

func _init() -> void:
	clip_contents = true

func show_beside(id: String, tall: float) -> void:
	_id = id
	_tall = tall
	var span := maxf(marlow, tall if is_finite(tall) else marlow * 4.0) * ROOM
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(_zoom, _span, span, 0.35)

func _zoom(span: float) -> void:
	_span = span
	queue_redraw()

func _draw() -> void:
	var ground := size.y - 6.0
	var scale_ := ground / _span
	draw_rect(Rect2(0, ground, size.x, 2), Look.DIM)
	for m in range(1, ceili(_span)):
		var y := ground - m * scale_
		draw_rect(Rect2(0, y, size.x, 1), Color(Look.FAINT, 0.55))
		draw_string(Look.font(&"Regular"), Vector2(4, y - 5), "%d m" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Look.DIM)
	for h in marks:
		draw_rect(Rect2(62, ground - h * scale_, 34, 1), Look.DIM)
	var beside := size.x * 0.62
	if not is_finite(_tall):
		# There is no top to it.
		draw_rect(Rect2(beside - size.x * 0.2, 0, size.x * 0.58, ground), Color(Look.AMBER, 0.85))
	elif _id != "marlow":
		_stand(_id, beside, ground, _tall * scale_, Look.AMBER)
		draw_dashed_line(Vector2(62, ground - _tall * scale_), Vector2(size.x, ground - _tall * scale_), Color(Look.AMBER, 0.6), 1.5, 8.0)
	_stand("marlow", size.x * 0.24, ground, marlow * scale_, Look.AMBER if _id == "marlow" else Look.BONE)

func _stand(id: String, x: float, ground: float, tall: float, color: Color) -> void:
	if not _shapes.has(id):
		_shapes[id] = load(SHAPES % id) if ResourceLoader.exists(SHAPES % id) else null
	var shape: Texture2D = _shapes[id]
	if shape:
		var wide := tall * shape.get_width() / shape.get_height()
		draw_texture_rect(shape, Rect2(x - wide * 0.5, ground - tall, wide, tall), false, color)
		return
	var outline := PackedVector2Array()
	for p in PERSON:
		outline.append(Vector2(x + p.x * tall, ground - p.y * tall))
	for i in range(PERSON.size() - 1, 0, -1):
		outline.append(Vector2(x - PERSON[i].x * tall, ground - PERSON[i].y * tall))
	draw_colored_polygon(outline, color)
