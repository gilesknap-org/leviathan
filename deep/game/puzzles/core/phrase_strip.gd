class_name PhraseStrip extends CanvasLayer
# Vance's paper strips, as Marlow keeps them: the phrases learned so far, shape and height, shown for a few seconds
# when one is learned or when the player asks for bearings in a quiet room.

const PAPER := Color("d6cbac")
const INK := Color("2a2430")
const TALL := 118.0
## Seconds a new strip stays, and one that has to say what it is and how to see it again.
const SHOWN := 6.0
const TOLD := 12.0

var words: Array[StringName] = []
var fresh := &""
## Says that a phrase is learned, that it is theirs to keep, and which button shows it again.
var tells := false

static func show_known(from: Node) -> void:
	var list := Phrases.known()
	if list:
		_open(from, list, &"")

## Several at once, as the laboratory gives them.
static func show_all_known(from: Node, new_one: StringName) -> void:
	_open(from, Phrases.known(), new_one)

static func show_learned(from: Node, word: StringName, tell := false) -> void:
	Phrases.learn(word)
	_open(from, [word] as Array[StringName], word, tell)

static func _open(from: Node, list: Array[StringName], new_one: StringName, tell := false) -> void:
	var old := from.get_tree().get_first_node_in_group(&"phrase_strip")
	if old:
		old.queue_free()
	var strip := PhraseStrip.new()
	strip.words = list
	strip.fresh = new_one
	strip.tells = tell
	from.get_tree().root.add_child(strip)

func _init() -> void:
	layer = 20
	add_to_group(&"phrase_strip")

func _ready() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for word in words:
		row.add_child(_paper(word))
	var all: Control = _told(row) if tells else row
	all.set_anchors_preset(Control.PRESET_CENTER_TOP)
	all.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(all)
	all.modulate.a = 0.0
	var top := _under_the_objective()
	all.offset_top = top - 30.0
	var tween := create_tween()
	tween.tween_property(all, "modulate:a", 1.0, 0.4)
	tween.parallel().tween_property(all, "offset_top", top, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(TOLD if tells else SHOWN if fresh else 5.0)
	tween.tween_property(all, "modulate:a", 0.0, 0.8)
	tween.tween_callback(queue_free)

## The button that shows the strips shows the objective too, in the corner at 56 (ui/hud.gd), and at the largest size it is long.
static func _under_the_objective() -> float:
	return 68.0 + (Look.play_size(15) + Look.play_size(26)) * 1.45

## What it is and what it is for, the strip, and how to see it again, on dark glass.
func _told(row: Control) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", Look.box(Look.PANEL, Vector4(30, 18, 30, 20), Look.AMBER, Vector4(0, 3, 0, 0)))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	# With its word on it the strip is taller, and at the largest size the crosshair is just below
	column.add_theme_constant_override(&"separation", 6 if _named() else 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var title := Look.label(QuietPuzzle.words().shared.phrase_learned, Look.play_size(28), Look.AMBER, &"SemiBold")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var use := Look.label(QuietPuzzle.words().shared.phrase_kept, Look.play_size(21))
	use.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(use)
	column.add_child(row)
	var again := PromptLabel.new()
	again.alignment = BoxContainer.ALIGNMENT_CENTER
	again.set_text(HowTo.text("phrases"), Look.play_size(21))
	column.add_child(again)
	return panel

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
