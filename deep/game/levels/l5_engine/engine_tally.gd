class_name EngineTally extends CanvasLayer
# What it came to, over the empty sea: a few plain numbers before the credits.

signal finished

## Secrets found and of how many, creatures killed, seconds played: see count(). Of two, both show the host's.
var figures: Array = []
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
	if figures.is_empty():
		figures = count()
	_line("Secrets found", "%d of %d" % [figures[0], figures[1]])
	_line("Creatures killed", str(figures[2]))
	# Only the ones who came aboard are counted anywhere
	if Game.flag(&"wardens_saved"):
		_line("Wardens saved", str(int(Game.flag(&"wardens_saved"))))
	_line("Heartbeats (approx.)", str(int(figures[3] / 9.0)))
	for i in _box.get_child_count():
		var row := _box.get_child(i) as Control
		row.modulate.a = 0.0
		create_tween().tween_property(row, "modulate:a", 1.0, 1.4).set_delay(0.8 + i * 1.1)
	await get_tree().create_timer(5.5 + _box.get_child_count() * 1.1, false).timeout
	close()

static func count() -> Array:
	var here := (Game.level as Level).secrets()
	for id: String in Game.completed:
		if id != String(Game.level_id):
			here += Vector2i(int(Game.completed[id].get("secrets", 0)), int(Game.completed[id].get("of", 0)))
	return [here.x, here.y, int(Game.stats.kills), int(Game.seconds)]

func _line(what: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 620
	# They stand in the sunset itself
	var left := Look.halo(Look.label(what, 28))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(Look.halo(Look.label(value, 30, Look.BONE, &"SemiBold")))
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
