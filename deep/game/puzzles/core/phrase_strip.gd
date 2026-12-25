class_name PhraseStrip extends CanvasLayer
# Vance's paper strips, as Marlow keeps them: the phrases learned so far, shape and height, shown for a few seconds
# when one is learned or when the player asks for bearings in a quiet room.

const PAPER := Color("d6cbac")
const INK := Color("2a2430")
const TALL := 118.0

var words: Array[StringName] = []
var fresh := &""

static func show_known(from: Node) -> void:
	var list := Phrases.known()
	if list:
		_open(from, list, &"")

## Several at once, as the laboratory gives them.
static func show_all_known(from: Node, new_one: StringName) -> void:
	_open(from, Phrases.known(), new_one)

static func show_learned(from: Node, word: StringName) -> void:
	Phrases.learn(word)
	_open(from, [word] as Array[StringName], word)

static func _open(from: Node, list: Array[StringName], new_one: StringName) -> void:
	var old := from.get_tree().get_first_node_in_group(&"phrase_strip")
	if old:
		old.queue_free()
	var strip := PhraseStrip.new()
	strip.words = list
	strip.fresh = new_one
	from.get_tree().root.add_child(strip)

func _init() -> void:
	layer = 20
	add_to_group(&"phrase_strip")

func _ready() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = 70
	row.add_theme_constant_override(&"separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for word in words:
		row.add_child(_paper(word))
	row.modulate.a = 0.0
	row.offset_top = 40
	var tween := create_tween()
	tween.tween_property(row, "modulate:a", 1.0, 0.4)
	tween.parallel().tween_property(row, "offset_top", 70.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(6.0 if fresh else 5.0)
	tween.tween_property(row, "modulate:a", 0.0, 0.8)
	tween.tween_callback(queue_free)

func _paper(word: StringName) -> Control:
	var notes := Phrases.notes(word)
	var paper := Control.new()
	paper.custom_minimum_size = Vector2(46 + notes.size() * 48, TALL + (30 if _named() else 0))
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.rotation_degrees = -1.2 if notes.size() % 2 else 0.9
	paper.draw.connect(func() -> void: _draw_paper(paper, word, notes))
	return paper

## After the laboratory the strips have their words on them.
static func _named() -> bool:
	return bool(Game.flag(&"puzzle_cards"))

## The fifth has no word, only the question mark on Vance's card, until it is said on the radio at the very end.
static func _title(word: StringName) -> String:
	return Phrases.text(word) if word != &"thank_you" or Game.flag(&"end_07") else "?"

func _draw_paper(c: Control, word: StringName, notes: Array[StringName]) -> void:
	var box := c.custom_minimum_size
	c.draw_rect(Rect2(Vector2(4, 6), box), Color(0, 0, 0, 0.35))
	c.draw_rect(Rect2(Vector2.ZERO, box), PAPER)
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(box.x, 2)), Color(1, 1, 1, 0.25))
	var points := PackedVector2Array()
	for i in notes.size():
		points.append(Vector2(40 + i * 48, lerpf(TALL - 24, 24, Phrases.height(notes[i]))))
	c.draw_polyline(points, Color(INK, 0.35), 2.0, true)
	for i in notes.size():
		var shape := PackedVector2Array()
		for p in NoteShape.of(notes[i]):
			shape.append(points[i] + Vector2(p.x, -p.y) * 32.0)
		c.draw_colored_polygon(shape, INK)
	if _named():
		c.draw_string(Look.font(&"SemiBold", 3), Vector2(0, box.y - 10), _title(word), HORIZONTAL_ALIGNMENT_CENTER, box.x, 18, INK)
