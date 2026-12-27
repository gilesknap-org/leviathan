class_name JournalScreen extends Screen
# Two parts. Hints: how everything is done, and the clues Tully has given so far, by place. Story: every page and recording found
# so far, and Mr Lamb's register. Each player looks into their own, on their own machine.

const BACK := "{ui_cancel} Back"
enum { HINTS, STORY }
const NAMES: Array[String] = ["Hints", "Story"]

## It always opens at the hints, as the prompts promise.
var tab := HINTS

var _tabs := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _list := column(0)
var _small := Look.label("", 16, Look.AMBER, &"SemiBold", 3)
var _title := Look.label("", 34, Look.BONE, &"Light")
var _words := Look.label("", 25, Color(Look.BONE, 0.9))
var _rows := column(16)
var _part := ""
var _voice := AudioStreamPlayer.new()
var _playing := ""
## What is still to be heard of it: a place may have several clues.
var _next: Array[String] = []
var _shown := {}

func _build() -> void:
	footer = BACK
	backdrop(0.74, 3.5)
	_voice.bus = &"Voice"
	add_child(_voice)
	_voice.finished.connect(_go_on)
	var all := HBoxContainer.new()
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.offset_left = 120
	all.offset_top = 100
	all.offset_right = -160
	all.offset_bottom = -110
	all.add_theme_constant_override(&"separation", 90)
	add_child(all)
	var left := column()
	left.custom_minimum_size.x = 480
	all.add_child(left)
	left.add_child(heading("Journal"))
	left.add_child(space(10))
	_tabs.add_theme_constant_override(&"separation", 6)
	left.add_child(_tabs)
	var keys: Array[Glyph] = [Glyph.new(&"tab_left", 32), Glyph.new(&"tab_right", 32)]
	for g in keys:
		# The notebook shows them already.
		g.visible = not bare
	_tabs.add_child(Notebook._middle(keys[0]))
	for i in NAMES.size():
		_tabs.add_child(Look.tab(NAMES[i], turn.bind(i)))
	_tabs.add_child(Notebook._middle(keys[1]))
	left.add_child(space(16))
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var right := column(18)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	all.add_child(right)
	right.add_child(space(70))
	right.add_child(_small)
	right.add_child(_title)
	right.add_child(Look.rule(Look.AMBER, 2))
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.add_theme_constant_override(&"line_spacing", 9)
	right.add_child(_words)
	right.add_child(_rows)
	turn(tab)

func turn(to: int) -> void:
	tab = to
	for i in NAMES.size():
		(_tabs.get_child(i + 1) as Button).set_pressed_no_signal(i == tab)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_show({id = "", title = "", text = ""})
	if tab == HINTS:
		_hints()
	else:
		_story()
	_last_focus = null
	_focus_first.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	# At either end it is for the notebook to turn over, if this is one of its pages.
	var on := event.is_action_pressed(&"tab_right")
	if not _child and (on or event.is_action_pressed(&"tab_left")) and (not bare or tab == (HINTS if on else STORY)):
		get_viewport().set_input_as_handled()
		Sfx.play(&"ui_move")
		turn(1 - tab)
		return
	super(event)

func _on_device() -> void:
	super()
	# What is said about a button differs between the two as well.
	if _part:
		_explain(_part)

# ---- hints -------------------------------------------------------------

func _hints() -> void:
	_head("How to play")
	for id in HowTo.parts():
		var b := button(HowTo.PARTS[id][0], _explain.bind(id), true, 23)
		b.focus_entered.connect(_explain.bind(id))
		_list.add_child(b)
	_list.add_child(space(20))
	_head("Tully’s clues")
	var given := Clues.by_place()
	if not given:
		_list.add_child(Look.label("None yet.", 23, Look.DIM))
	for entry in given:
		_entry(entry)

func _head(text: String) -> void:
	_list.add_child(Look.label(text.to_upper(), 15, Look.AMBER, &"SemiBold", 3))
	_list.add_child(space(6))

func _explain(part: String) -> void:
	_show({id = "", title = HowTo.PARTS[part][0], text = ""})
	_part = part
	for text in HowTo.lines(part):
		var row := PromptLabel.new()
		row.set_text(text, 25)
		_rows.add_child(row)

# ---- story -------------------------------------------------------------

func _story() -> void:
	var entries := Game.read_so_far()
	var register := HeightRegister.open_to_read()
	if entries.is_empty() and not register:
		_list.add_child(Look.label("Nothing yet. People leave notes.", 24, Look.DIM))
		return
	if register:
		var b := button("Mr Lamb's height register", func() -> void: push(HeightRegister.new()), true, 23)
		b.focus_entered.connect(_show.bind({id = "", title = "Mr Lamb's height register", text = "For the lifejackets."}))
		_list.add_child(b)
	for i in range(entries.size() - 1, -1, -1):
		_entry(entries[i])

func _entry(entry: Dictionary) -> void:
	var b := button(entry.title, _listen.bind(entry), true, 23)
	b.focus_entered.connect(_show.bind(entry))
	_list.add_child(b)

func _show(entry: Dictionary) -> void:
	_part = ""
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_small.text = str(entry.get("small", "")).to_upper()
	_small.visible = _small.text != ""
	_title.text = entry.title
	_words.text = entry.text
	_words.visible = _words.text != ""
	_shown = entry
	if _playing != entry.id:
		_hush()
	_offer()

func _recordings(entry: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: String in entry.get("ids", [entry.id]):
		if ResourceLoader.exists("res://audio/voice/%s.ogg" % id):
			out.append("res://audio/voice/%s.ogg" % id)
	return out

## Only what was spoken can be listened to.
func _offer() -> void:
	var heard := not _shown.is_empty() and not _recordings(_shown).is_empty()
	set_footer(("{ui_accept} %s   " % ("Stop" if _voice.playing else "Listen") if heard else "") + BACK)

func _listen(entry: Dictionary) -> void:
	if _voice.playing:
		_hush()
		_offer()
	else:
		_playing = entry.id
		_next = _recordings(entry)
		_go_on()

func _go_on() -> void:
	if _next:
		_voice.stream = load(_next.pop_front())
		_voice.play()
	_offer()

func _hush() -> void:
	_next.clear()
	_voice.stop()
