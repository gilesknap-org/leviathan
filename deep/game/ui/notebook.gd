class_name Notebook extends Screen
# The map, all places together, and the journal: one screen with three pages.

enum { MAP, PLACES, JOURNAL }
const NAMES: Array[String] = ["Map", "All places", "Journal"]

var page := MAP
var _tabs := HBoxContainer.new()
var _leaf: Screen
var _back := false

## Whether there is a map where the player is. The course has none, and then this is only the journal.
static func has_map() -> bool:
	var level := Game.level as Level
	return level != null and level.walked != null

func _build() -> void:
	footer = ""
	backdrop(0.74, 3.5)
	_tabs.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_tabs.grow_horizontal = GROW_DIRECTION_BEGIN
	_tabs.offset_right = -120
	_tabs.offset_top = 38
	_tabs.add_theme_constant_override(&"separation", 6)
	add_child(_tabs)
	_tabs.visible = has_map()
	_tabs.add_child(_middle(Glyph.new(&"tab_left", 32)))
	for i in NAMES.size():
		_tabs.add_child(Look.tab(NAMES[i], turn.bind(i)))
	_tabs.add_child(_middle(Glyph.new(&"tab_right", 32)))
	turn(page)

static func _middle(glyph: Glyph) -> Glyph:
	glyph.size_flags_vertical = SIZE_SHRINK_CENTER
	return glyph

func turn(to: int) -> void:
	# Turning back from the map one comes to the last part of the journal, turning on to it the first.
	if to == JOURNAL and page in [MAP, PLACES] and _leaf:
		JournalScreen.tab = JournalScreen.STORY if _back else JournalScreen.HINTS
	page = to if has_map() else JOURNAL
	for i in NAMES.size():
		(_tabs.get_child(i + 1) as Button).set_pressed_no_signal(i == page)
	var old := _leaf
	_leaf = [MapScreen, WholeScreen, JournalScreen][page].new()
	_leaf.bare = true
	add_child(_leaf)
	move_child(_tabs, -1)
	var leaf := _leaf
	leaf.tree_exited.connect(func() -> void:
		# Left, not turned over.
		if leaf == _leaf and is_inside_tree():
			close())
	if old:
		old.queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if _leaf._child:
		return
	var to := -1
	if has_map() and event.is_action_pressed(&"tab_right"):
		to = (page + 1) % NAMES.size()
	elif has_map() and event.is_action_pressed(&"tab_left"):
		to = (page + NAMES.size() - 1) % NAMES.size()
	elif event.is_action_pressed(&"map") or event.is_action_pressed(&"journal"):
		to = MAP if event.is_action_pressed(&"map") and has_map() else JOURNAL
	else:
		return
	get_viewport().set_input_as_handled()
	_back = event.is_action_pressed(&"tab_left")
	if to == page:
		Sfx.play(&"ui_back")
		close()
	else:
		Sfx.play(&"ui_move")
		turn(to)
