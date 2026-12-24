class_name EngineTally extends CanvasLayer
# What it came to, over the empty sea: a few plain numbers before the credits.

signal finished

var _box := VBoxContainer.new()
var _skip := false

func _ready() -> void:
	layer = 40
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override(&"separation", 14)
	add_child(_box)
	var found := 0
	var all := 0
	for id: String in Game.completed:
		if id == String(Game.level_id):
			continue
		found += int(Game.completed[id].get("secrets", 0))
		all += int(Game.completed[id].get("of", 0))
	var here := (Game.level as Level).secrets()
	_line("Secrets found", "%d of %d" % [found + here.x, all + here.y])
	_line("Creatures killed", str(int(Game.stats.kills)))
	if Game.flag(&"wardens_killed") or Game.flag(&"wardens_saved"):
		_line("Wardens killed", str(int(Game.flag(&"wardens_killed"))))
		_line("Wardens saved", str(int(Game.flag(&"wardens_saved"))))
	_line("Heartbeats", str(int(Game.seconds / 9.0)))
	for i in _box.get_child_count():
		var row := _box.get_child(i) as Control
		row.modulate.a = 0.0
		create_tween().tween_property(row, "modulate:a", 1.0, 1.4).set_delay(0.8 + i * 1.1)
	await get_tree().create_timer(5.5 + _box.get_child_count() * 1.1, false).timeout
	close()

func _line(what: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 620
	var left := Look.label(what, 28, Look.DIM)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(Look.label(value, 30, Look.BONE, &"SemiBold"))
	_box.add_child(row)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		close()

func close() -> void:
	if _skip:
		return
	_skip = true
	var t := create_tween()
	t.tween_property(_box, "modulate:a", 0.0, 0.8)
	await t.finished
	finished.emit()
	queue_free()
