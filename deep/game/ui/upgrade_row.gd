class_name UpgradeRow extends Control
# An upgrade: name, what it does, and its price in amber.

signal chosen

var data: UpgradeData
var weapon := &""
var _shift := 0.0

func _init(upgrade: UpgradeData, weapon_: StringName) -> void:
	data = upgrade
	weapon = weapon_
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(780, 92)
	Screen.wire(self)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if event.is_action_pressed(&"ui_accept") or (mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT):
		accept_event()
		chosen.emit()

func shudder() -> void:
	var tween := create_tween()
	for x: float in [7.0, -6.0, 4.0, 0.0]:
		tween.tween_method(func(v: float) -> void:
			_shift = v
			queue_redraw(), _shift, x, 0.04)

func _draw() -> void:
	var owned := Game.loadout.has_upgrade(weapon, data.id)
	var able := Game.loadout.amber >= data.cost
	var lit := has_focus()
	var h := size.y - 6
	draw_rect(Rect2(0, 0, size.x, h), Color(Look.AMBER, 0.14) if lit else Color(1, 1, 1, 0.03))
	if lit:
		draw_rect(Rect2(0, 0, 3, h), Look.AMBER)
	var x := 26.0 + _shift
	draw_string(Look.font(&"SemiBold"), Vector2(x, 38), data.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Look.AMBER if owned else Look.BONE)
	draw_string(Look.font(&"Regular"), Vector2(x, 67), data.text, HORIZONTAL_ALIGNMENT_LEFT, 590, 20, Look.DIM)
	if owned:
		draw_string(Look.font(&"SemiBold", 2), Vector2(size.x - 190, h * 0.5 + 7), "FITTED", HORIZONTAL_ALIGNMENT_RIGHT, 160, 18, Look.AMBER)
		return
	for i in data.cost:
		var c := Vector2(size.x - 34 - i * 22 + _shift, h * 0.5)
		var gem := PackedVector2Array([c + Vector2(0, -11), c + Vector2(7, -2), c + Vector2(4, 10), c + Vector2(-5, 9), c + Vector2(-7, -3)])
		draw_colored_polygon(gem, Color("ff7a45") if able else Color("5a3a30"))
