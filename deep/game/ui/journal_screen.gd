class_name JournalScreen extends Screen
# Every page and recording found so far.

const BACK := "{ui_cancel} Back"

var _title := Look.label("", 34, Look.BONE, &"Light")
var _words := Look.label("", 25, Color(Look.BONE, 0.9))
var _voice := AudioStreamPlayer.new()
var _playing := ""
var _shown := {}

func _build() -> void:
	footer = BACK
	backdrop(0.74, 3.5)
	_voice.bus = &"Voice"
	add_child(_voice)
	_voice.finished.connect(_offer)
	var entries := Game.read_so_far()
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
	left.add_child(space(30))
	var right := column(18)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	all.add_child(right)
	right.add_child(space(70))
	right.add_child(_title)
	right.add_child(Look.rule(Look.AMBER, 2))
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.add_theme_constant_override(&"line_spacing", 9)
	right.add_child(_words)
	var register := HeightRegister.open_to_read()
	if entries.is_empty() and not register:
		left.add_child(Look.label("Nothing yet. People leave notes.", 24, Look.DIM))
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var list := column(0)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	if register:
		var b := button("Mr Lamb's height register", func() -> void: push(HeightRegister.new()), true, 23)
		b.focus_entered.connect(_show.bind({id = "", title = "Mr Lamb's height register", text = "For the lifejackets."}))
		list.add_child(b)
	for i in range(entries.size() - 1, -1, -1):
		var entry: Dictionary = entries[i]
		var b := button(entry.title, _listen.bind(entry), true, 23)
		b.focus_entered.connect(_show.bind(entry))
		list.add_child(b)

func _show(entry: Dictionary) -> void:
	_title.text = entry.title
	_words.text = entry.text
	_shown = entry
	if _playing != entry.id:
		_voice.stop()
	_offer()

func _path(entry: Dictionary) -> String:
	return "res://audio/voice/%s.ogg" % entry.id

## Only recordings can be listened to.
func _offer() -> void:
	var heard := not _shown.is_empty() and ResourceLoader.exists(_path(_shown))
	set_footer(("{ui_accept} %s   " % ("Stop" if _voice.playing else "Listen") if heard else "") + BACK)

func _listen(entry: Dictionary) -> void:
	if _voice.playing:
		_voice.stop()
	elif ResourceLoader.exists(_path(entry)):
		_playing = entry.id
		_voice.stream = load(_path(entry))
		_voice.play()
	_offer()
