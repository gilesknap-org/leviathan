class_name WeaponWheel extends Control
# Four quarters, chosen by stick or mouse while the world slows.

var player: Player
var _open := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func setup(owner_player: Player) -> void:
	player = owner_player

func _process(delta: float) -> void:
	if not player:
		return
	var step := delta / maxf(Engine.time_scale, 0.05) * 8.0
	_open = move_toward(_open, 1.0 if player.arsenal.wheel_open else 0.0, step)
	if _open > 0.0 or visible:
		visible = _open > 0.0
		queue_redraw()

func _draw() -> void:
	if _open <= 0.0:
		return
	var a := ease(_open, 0.5)
	var c := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.02, 0.42 * a))
	var r := 210.0 * (0.85 + 0.15 * a)
	var arsenal := player.arsenal
	for i in Arsenal.SLOTS.size():
		var id := Arsenal.SLOTS[i]
		var mid := -PI * 0.5 + i * TAU / Arsenal.SLOTS.size()
		var have := Game.loadout.has_weapon(id)
		var chosen := i == arsenal.wheel_index and have
		var half := TAU / Arsenal.SLOTS.size() * 0.5 - 0.035
		draw_arc(c, r, mid - half, mid + half, 40, Color(Look.AMBER, 0.24 * a) if chosen else Color(0.05, 0.06, 0.07, 0.8 * a), 130.0, true)
		draw_arc(c, r + 66.0, mid - half, mid + half, 40, Color(Look.AMBER, a) if chosen else Color(1, 1, 1, 0.14 * a), 3.0, true)
		var at := c + Vector2.from_angle(mid) * r
		var data := arsenal.info(id)
		var tint := Color(Look.BONE if have else Look.FAINT, a)
		_centre(Look.font(&"SemiBold"), data.title if have else "—", at + Vector2(0, 4), 24, tint)
		if have and data.kind == WeaponData.Kind.GUN:
			_centre(Look.font(&"Regular"), "%d / %d" % [arsenal.loaded(id), arsenal.reserve(id)], at + Vector2(0, 32), 19, Color(Look.AMBER, a))

func _centre(face: Font, text: String, at: Vector2, points: int, color: Color) -> void:
	draw_string(face, at - Vector2(120, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 240, points, color)
