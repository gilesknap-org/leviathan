class_name BossBar extends Control
# A boss' name and health, low and wide at the top of the screen.

var _boss: Enemy
var _shown := 1.0
var _fade := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func follow(boss: Node) -> void:
	# With none, the last one stays while its bar fades.
	if boss:
		_boss = boss as Enemy
		_shown = 1.0

func _process(delta: float) -> void:
	var live := is_instance_valid(_boss) and _boss.alive
	_fade = move_toward(_fade, 1.0 if live else 0.0, delta * 1.5)
	if live:
		_shown = move_toward(_shown, _boss.health / _boss.max_health, delta * 0.5)
	else:
		_shown = move_toward(_shown, 0.0, delta)
	if _fade > 0.0:
		queue_redraw()

func _draw() -> void:
	if _fade <= 0.0:
		return
	var wide := minf(size.x * 0.42, 820.0)
	var at := Vector2((size.x - wide) * 0.5, 74)
	var title: String = _boss.get("title") if is_instance_valid(_boss) and _boss.get("title") else ""
	draw_string(Look.font(&"SemiBold", 5), at + Vector2(0, -14), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, wide, 20, Color(Look.BONE, _fade))
	draw_rect(Rect2(at, Vector2(wide, 5)), Color(0, 0, 0, 0.55 * _fade))
	draw_rect(Rect2(at, Vector2(wide * _shown, 5)), Color(Look.RED, _fade))
	var marks: Array = _boss.get("phase_marks") if is_instance_valid(_boss) and _boss.get("phase_marks") else []
	for m: float in marks:
		draw_rect(Rect2(at + Vector2(wide * m - 1, -3), Vector2(2, 11)), Color(Look.BONE, 0.8 * _fade))
