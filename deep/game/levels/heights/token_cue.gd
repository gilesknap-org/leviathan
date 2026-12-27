extends CanvasLayer
# What tells one that a won token still has to be picked up. A child of the token, on each machine for its own player only:
# words for a while, a quiet mark until the token is taken, and for whoever won it a slow turn of the view towards it. The first
# touch of anything ends the turn. Nobody is turned who is busy, moving or fighting, or who could not see it from there.

const WORDS := "Pick up the brass token"
const SAID_FOR := 8.0
## Before the turn: after the token has come out, and without a touch of the controls. It is given up after
## so long with the token in reach of the eye, and after so long anyhow.
const AFTER := 1.0
const STILL := 0.4
const GIVE_UP := 6.0
const LATEST := 25.0
## Nobody is turned with an enemy this near that could see them, awake or not: some sleep under the boards.
const DANGER := 18.0
## Nearer than this the button's own prompt will do.
const NEAR := 2.0
const EDGE := 90.0
## Not just anything: a worn stick that drifts within the player's own dead zone would count as well.
const HOLDS: Array[StringName] = [&"fire", &"aim", &"jump", &"interact", &"crouch", &"reload"]
const COIN := Color("ffd27a")

var token: Node3D
var _face := Control.new()
var _words := Look.halo(Look.label(WORDS, Look.play_size(24), Look.BONE, &"SemiBold"))
var _said := 0.0
var _out := 0.0
var _mine := false
var _turning := false
var _health := 0.0
var _waited := 0.0
var _peace := 0.0
var _still := 0.0
var _look := 0.0
var _seen := false
var _way := Vector3.INF

func _init() -> void:
	layer = 9
	visible = false

func _ready() -> void:
	token = get_parent()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_mark)
	add_child(_face)
	_words.set_anchors_preset(Control.PRESET_CENTER)
	_words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Just above the subtitles, where the row under a lesson stands as well: see _taught()
	_words.offset_top = 250
	_words.offset_bottom = 250
	_words.modulate.a = 0.0
	add_child(_words)

func _me() -> Player:
	var level := Game.level as Level
	return level.player if is_instance_valid(level) and is_instance_valid(level.player) else null

## The player of this machine has won it.
func won() -> void:
	_mine = true
	_waited = 0.0
	_peace = 0.0

## Before anything moves in this frame.
func _input(event: InputEvent) -> void:
	var touched := event is InputEventMouseMotion or event is InputEventJoypadMotion and absf(event.axis_value) > Settings.num(&"dead_zone") \
		or event.is_pressed()
	if touched:
		_still = 0.0
		if _turning:
			_stop()

func _exit_tree() -> void:
	if _turning:
		_stop()

func _stop() -> void:
	_turning = false
	var me := _me()
	if me:
		me.view._glide_at = 1.0

func _process(delta: float) -> void:
	var me := _me()
	var free: bool = me != null and token.known() and _free(me)
	visible = free
	if not free:
		if _turning:
			_stop()
		return
	_out += delta
	_still += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_seen = _sees(me)
		if not _seen:
			_look = 0.7
			_way = me._way_to(token.global_position)
	var near := me.global_position.distance_to(token.global_position) < NEAR or me.interact.target == token
	var taught := _taught()
	if not taught:
		_said += delta
	_words.modulate.a = move_toward(_words.modulate.a, 1.0 if _said < SAID_FOR and not near and not taught else 0.0, delta * 2.5)
	_face.modulate.a = move_toward(_face.modulate.a, 0.0 if near else 0.9 if _said < SAID_FOR else 0.5, delta * 2.0)
	_face.queue_redraw()
	if _turning:
		_turning = me.view._glide_at < 1.0
		if me.health < _health:
			_stop()
	elif _mine:
		_turn(me, delta)

## Something is being explained: the words wait until it has been said.
func _taught() -> bool:
	return (Game.level as Level).hud.teachers.any(func(who: Control) -> bool: return who.sign_up() != null)

## On their feet with their hands free, and nothing going on.
func _free(me: Player) -> bool:
	return me.alive and me.controlled and not Story.in_cutscene and not Game.in_combat() and not Game.is_busy() \
		and get_viewport().get_camera_3d() == me.view.camera

func _turn(me: Player, delta: float) -> void:
	_waited += delta
	if _seen:
		_peace += delta
	if _peace > GIVE_UP or _waited > LATEST or Settings.on(&"reduce_motion"):
		_mine = false
		return
	if _out < AFTER or _still < STILL or _busy(me) or not _sees(me) or _danger(me):
		return
	_mine = false
	if me.view.camera.is_position_in_frustum(token.global_position):
		return
	var to := token.global_position - me.view.aim_origin()
	var yaw := atan2(-to.x, -to.z)
	var far := absf(wrapf(yaw - me.view.yaw, -PI, PI))
	me.view.glide(yaw, atan2(to.y, Vector2(to.x, to.z).length()), 0.7 + 0.8 * far / PI)
	_turning = true
	_health = me.health

## Anything that a turn of the view could spoil: a step, a shot, a hold on something.
func _busy(me: Player) -> bool:
	return HOLDS.any(func(id: StringName) -> bool: return Input.is_action_pressed(id)) \
		or Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", Settings.num(&"dead_zone")) != Vector2.ZERO \
		or me.motor.input_vector() != Vector2.ZERO or not me.motor.on_ground or me.motor.mode != PlayerMotor.Mode.WALK \
		or Vector2(me.velocity.x, me.velocity.z).length() > 0.3 or me.arsenal.aim_amount > 0.01 or me.arsenal.reloading() or me.arsenal.wheel_open \
		or me.interact.progress > 0.0 or me.view._glide_at < 1.0

func _danger(me: Player) -> bool:
	for e: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.global_position.distance_to(me.global_position) < DANGER and _clear(me, e.global_position + Vector3.UP * 0.6, 0.8):
			return true
	return false

func _sees(me: Player) -> bool:
	return _clear(me, token.global_position, 0.5)

func _clear(me: Player, at: Vector3, near: float) -> bool:
	var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(me.view.aim_origin(), at, Layers.WORLD))
	return not hit or hit.position.distance_to(at) < near

# ---- the mark ----------------------------------------------------------

func _draw_mark() -> void:
	var me := _me()
	if not me:
		return
	var size := _face.size
	var camera := me.view.camera
	var at := token.global_position
	if _seen and camera.is_position_in_frustum(at):
		var p := camera.unproject_position(at) * size / get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, size).grow(-EDGE).has_point(p):
			_coin(p - Vector2(0, 34))
			return
	# Out of sight: a notch on a ring, like the one that shows the way to the objective, but smaller
	var to := (at if _seen or _way == Vector3.INF else _way) - me.global_position
	var a := me.view.yaw - atan2(-to.x, -to.z) - PI * 0.5
	var out := Vector2.from_angle(a)
	var r := size.y * 0.33
	var tip := size * 0.5 + out * (r + 24.0)
	var side := out.orthogonal() * 8.0
	for shade: Array in [[Color(0, 0, 0, 0.5), 3.0], [COIN, 0.0]]:
		var grow: float = shade[1]
		_face.draw_colored_polygon([tip + out * (9.0 + grow), tip + side * (1.0 + grow * 0.12) - out * grow, tip - side * (1.0 + grow * 0.12) - out * grow], shade[0])
	_coin(size * 0.5 + out * r)

func _coin(at: Vector2) -> void:
	_face.draw_circle(at, 11.0, Color(0, 0, 0, 0.5))
	_face.draw_arc(at, 8.0, 0.0, TAU, 32, COIN, 2.5, true)
	_face.draw_circle(at, 3.0, COIN)
