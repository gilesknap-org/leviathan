class_name CoopHud extends Control
# What only two need to see: where the partner is and how they are, the places pointed at, the
# shared count, the gesture wheel, and being down.

const COLOURS := [Color("d9b36a"), Color("6fc4a4")]
const EDGE := 70.0

var _font := Look.font(&"SemiBold")
var _shown := 0.0
var _lesson := PromptLabel.new()
var _taught := false
@onready var _hud: Hud = (Game.level as Level).hud

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_lesson.set_text(HowTo.text("point"), 23)
	_lesson.modulate.a = 0.0
	_lesson.alignment = BoxContainer.ALIGNMENT_CENTER
	_lesson.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lesson.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lesson.offset_top = -300
	_lesson.offset_bottom = -300
	add_child(_lesson)
	_hud.teachers.insert(_hud.teachers.find(_hud.hints), self)

func _process(delta: float) -> void:
	visible = Coop.active and not Story.in_cutscene
	if Story.in_cutscene:
		return
	var partner := Coop.people.partner
	if is_instance_valid(partner) and (partner.health < 60.0 or partner.down or Game.in_combat()):
		_shown = 2.0
	_shown = maxf(_shown - delta, 0.0)
	var teaching := _teaching()
	if teaching:
		Coop.signs.teach = maxf(Coop.signs.teach - delta, 0.0)
	_lesson.modulate.a = move_toward(_lesson.modulate.a, 1.0 if teaching else 0.0, delta * 3.0)
	queue_redraw()

## Once begun it keeps its turn, through a fight or a menu too.
func _teaching() -> bool:
	var me := Coop.people._me()
	if not waits() or not me or not me.controlled or me.in_menu or Coop.signs.choosing or Game.in_combat() or Game.is_busy():
		return false
	_taught = _taught or _hud.may_teach(self)
	return _taught

func waits() -> bool:
	if Coop.signs.teach > 0.0 and Coop.together():
		return true
	_taught = false
	return false

func sign_up() -> Control:
	return _lesson if _taught and waits() else null

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if not Coop.active or not camera:
		return
	for m in Coop.signs.marks:
		_mark(camera, m)
	var partner := Coop.people.partner
	if is_instance_valid(partner):
		_partner(camera, partner)
	elif Coop.link.other:
		_text(Vector2(size.x * 0.5, 60), "%s is on the way" % Coop.partner_name(), 20, Look.DIM)
	if Coop.signs.choosing:
		_wheel()
	var left := Coop.signs.counting()
	if left >= 0.0:
		_text(Vector2(size.x * 0.5, size.y * 0.34), "NOW" if left == 0.0 else str(ceili(left)), 96 if left == 0.0 else 72, Look.AMBER)
	var me := Coop.people._me()
	if me and me.down:
		_text(Vector2(size.x * 0.5, size.y * 0.62), "You are down. %s can help you up." % Coop.partner_name(), 30, Look.BONE)
		_bar(Vector2(size.x * 0.5, size.y * 0.62 + 24), 1.0 - me.down_for / CoopPeople.DOWN_TIME, Look.RED)

func _partner(camera: Camera3D, partner: CoopPartner) -> void:
	var colour: Color = COLOURS[Coop.number(partner)]
	var head := partner.global_position + Vector3.UP * (partner.motor.height + 0.35 if not partner.down else 0.9)
	var gap := camera.global_position.distance_to(head)
	var spot := _on_screen(camera, head)
	var at := Vector2(spot.x, spot.y)
	var calls := partner.down
	if spot.z > 0.0 and not calls and gap < 4.0 and _shown <= 0.0:
		return
	var a := 1.0 if calls else (0.85 if _shown > 0.0 else 0.45)
	if calls and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4:
		colour = Look.RED
	if spot.z > 0.0:
		_text(at, Coop.partner_name() + ("  %d m" % roundi(gap) if gap > 12.0 or calls else ""), 18, Color(colour, a))
		if _shown > 0.0 or calls:
			_bar(at + Vector2(0, 10), 1.0 - partner.down_for / CoopPeople.DOWN_TIME if calls else partner.health / Player.MAX_HEALTH, Color(colour, a))
	else:
		draw_circle(at, 6.0, Color(colour, a))
		if calls:
			_text(at + Vector2(0, -14), "%s is down" % Coop.partner_name(), 20, colour)
	if not Coop.people.present():
		_text(Vector2(size.x * 0.5, 60), "Waiting for a reply from %s…" % Coop.partner_name(), 20, Look.DIM)

func _mark(camera: Camera3D, m: Dictionary) -> void:
	var spot := _on_screen(camera, m.at)
	var at := Vector2(spot.x, spot.y)
	var a := clampf(m.until - Coop.clock(), 0.0, 1.0)
	var colour := Color(COLOURS[m.number], a)
	var r := 11.0
	draw_polyline([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0), at + Vector2(0, -r)], colour, 2.5, true)
	draw_circle(at, 2.5, colour)
	if spot.z > 0.0:
		_text(at + Vector2(0, 32), "%d m" % roundi(camera.global_position.distance_to(m.at)), 16, colour)

func _wheel() -> void:
	var middle := size * 0.5
	var spots := [Vector2(0, -120), Vector2(170, 0), Vector2(0, 120), Vector2(-170, 0)]
	for i in 4:
		var on: bool = Coop.signs.choice == i
		_text(middle + spots[i], CoopSigns.TITLES[String(CoopSigns.GESTURES[i])], 30 if on else 24, Look.AMBER if on else Look.BONE)

## Screen position, kept inside the edges; z is 1 when the place itself is in view.
func _on_screen(camera: Camera3D, at: Vector3) -> Vector3:
	var middle := size * 0.5
	var local := camera.global_transform.affine_inverse() * at
	var behind := local.z > -0.1
	if not behind:
		var p := camera.unproject_position(at) * size / get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, size).grow(-EDGE).has_point(p):
			return Vector3(p.x, p.y, 1.0)
	var way := Vector2(local.x, -local.y)
	if behind and absf(way.x) < 0.5:
		way = Vector2(0, 1)
	way = way.normalized() if way.length() > 0.01 else Vector2.DOWN
	var reach := (middle - Vector2.ONE * EDGE)
	var scale_ := minf(reach.x / maxf(absf(way.x), 0.001), reach.y / maxf(absf(way.y), 0.001))
	var edge := middle + way * scale_
	return Vector3(edge.x, edge.y, 0.0)

func _text(at: Vector2, text: String, points: int, colour: Color) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	draw_string(_font, at + Vector2(-wide * 0.5 + 1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(0, 0, 0, colour.a * 0.7))
	draw_string(_font, at + Vector2(-wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour)

func _bar(at: Vector2, share: float, colour: Color) -> void:
	draw_rect(Rect2(at - Vector2(40, 0), Vector2(80, 3)), Color(0, 0, 0, 0.5 * colour.a))
	draw_rect(Rect2(at - Vector2(40, 0), Vector2(80 * clampf(share, 0.0, 1.0), 3)), colour)
