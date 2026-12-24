class_name JournalScreen extends Screen
# Every page and recording found so far.

var _title := Look.label("", 34, Look.BONE, &"Light")
var _words := Look.label("", 25, Color(Look.BONE, 0.9))
var _voice := AudioStreamPlayer.new()
var _playing := ""

func _build() -> void:
	footer = "{ui_accept} Listen   {ui_cancel} Back"
	backdrop(0.74, 3.5)
	_voice.bus = &"Voice"
	add_child(_voice)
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
	if Game.journal.is_empty():
		left.add_child(Look.label("Nothing yet. People leave notes.", 24, Look.DIM))
		footer = "{ui_cancel} Back"
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var list := column(0)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in range(Game.journal.size() - 1, -1, -1):
		var entry: Dictionary = Game.journal[i]
		var b := button(entry.title, _listen.bind(entry), true, 23)
		b.focus_entered.connect(_show.bind(entry))
		list.add_child(b)

func _show(entry: Dictionary) -> void:
	_title.text = entry.title
	_words.text = entry.text
	if _playing != entry.id:
		_voice.stop()

func _listen(entry: Dictionary) -> void:
	var path := "res://audio/voice/%s.ogg" % entry.id
	if _voice.playing:
		_voice.stop()
	elif ResourceLoader.exists(path):
		_playing = entry.id
		_voice.stream = load(path)
		_voice.play()
