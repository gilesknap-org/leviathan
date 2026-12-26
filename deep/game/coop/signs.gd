class_name CoopSigns extends Node
# Pointing and gestures. A tap of the sense button points at what you are looking at, as well as
# the way it always did; held, it opens four gestures, chosen by looking: up waves, right says
# wait, down counts three together, left offers a high five.

const LASTS := 6.0
const HOLD := 0.28
const GESTURES: Array[StringName] = [&"wave", &"wait", &"now", &"five"]
const TITLES := {wave = "Wave", wait = "Wait", now = "Three, two, one", five = "High five"}
const REACH := 80.0
## From the word to the moment itself.
const COUNT := 3.0
## How long the two uses of the button are explained when a partner has come.
const TEACH := 9.0

## Host-clock time of the shared count's end, or -1.
var count_to := -1.0
var choosing := false
## Seconds of explaining still to do.
var teach := 0.0
var choice := -1
## [{at, until, number}], newest last, for the display.
var marks: Array[Dictionary] = []

var _held := 0.0
var _aim := Vector2.ZERO
var _from := Vector2.ZERO
var _five := [-10.0, -10.0]
var _said := -1

func _ready() -> void:
	Coop.partner_joined.connect(func() -> void: teach = TEACH)

func _me() -> CoopPlayer:
	return Coop.people._me()

func _process(delta: float) -> void:
	marks = marks.filter(func(m: Dictionary) -> bool: return m.until > Coop.clock())
	_tick_count()
	var me := _me()
	if not me or not me.controlled or not Coop.together():
		_held = 0.0
		choosing = false
		return
	if not Game.in_combat() and not me.in_menu and not Game.is_busy():
		teach = maxf(teach - delta, 0.0)
	if Input.is_action_pressed(&"sense"):
		if _held == 0.0:
			_from = Vector2(me.view.yaw, me.view.pitch)
		_held += delta
		if _held > HOLD:
			choosing = true
			_aim = Vector2(wrapf(_from.x - me.view.yaw, -PI, PI), me.view.pitch - _from.y)
			choice = pick(_aim)
	elif _held > 0.0:
		if choosing:
			if choice >= 0:
				gesture(me, GESTURES[choice])
		else:
			_point_ahead(me)
		_held = 0.0
		choosing = false

## 0 up, 1 right, 2 down, 3 left, -1 for no choice yet.
static func pick(aim: Vector2) -> int:
	if aim.length() < 0.05:
		return -1
	if absf(aim.y) > absf(aim.x):
		return 0 if aim.y > 0.0 else 2
	return 1 if aim.x > 0.0 else 3

func _point_ahead(me: CoopPlayer) -> void:
	var eye := me.view.aim_origin()
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + me.view.forward() * REACH, Layers.WORLD | Layers.ENEMY | Layers.SLEEPER)
	var hit := me.get_world_3d().direct_space_state.intersect_ray(ray)
	# Through a pane, at what is behind it.
	while hit and (hit.collider as Node).is_in_group(&"pane"):
		ray.exclude += [hit.rid]
		hit = me.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		point(me, hit.position + hit.normal * 0.06)

## `player` points at a place. From this machine's player it is passed on.
func point(player: Player, at: Variant) -> void:
	if not at is Vector3 or not (at as Vector3).is_finite():
		return
	var number := Coop.number(player)
	marks = marks.filter(func(m: Dictionary) -> bool: return m.number != number)
	marks.append({at = at, until = Coop.clock() + LASTS, number = number})
	Sfx.play(&"ui_tick", at if not Coop.mine(player) else null)
	if player is CoopPartner:
		player.diver.strike_pose(&"point", 1.2)
	else:
		Coop.people.do(&"point", at)
	Coop.pointed.emit(player, at)

func gesture(player: Player, what: Variant) -> void:
	if not what is StringName or what not in GESTURES:
		return
	if Coop.mine(player):
		Coop.people.do(&"gesture", what)
	else:
		player.diver.strike_pose(what, 1.6 if what != &"now" else COUNT)
		if what != &"now":
			Game.toast.emit({wave = "%s waves", wait = "%s: wait", five = "%s offers a high five"}[String(what)] % Coop.name_of(player), &"")
	if what == &"now" and Coop.host:
		var when := Coop.clock() + COUNT
		count(when)
		_count.rpc_id(Coop.link.other, when)
	if what == &"five":
		_five[Coop.number(player)] = Coop.clock()
		_try_five()
	Coop.gestured.emit(player, what)

## Hands meet when both have offered within two seconds and stand close.
func _try_five() -> void:
	var me := _me()
	if not Coop.together() or absf(_five[0] - _five[1]) > 2.0 or me.global_position.distance_to(Coop.people.partner.global_position) > 2.6:
		return
	_five = [-10.0, -10.0]
	Sfx.play(&"spanner_hit_wood", me.view.aim_origin() + me.view.forward() * 0.6)
	Settings.rumble(0.4, 0.9, 0.12)
	me.view.add_trauma(0.15)
	Game.toast.emit("High five", &"")

@rpc("authority", "call_remote", "reliable")
func _count(when: float) -> void:
	count(when)

func count(when: float) -> void:
	count_to = when
	_said = -1

## Seconds to go, 0 for a moment at the end, or -1 when nobody is counting.
func counting() -> float:
	return maxf(count_to - Coop.clock(), 0.0) if count_to > 0.0 and Coop.clock() < count_to + 0.8 else -1.0

func _tick_count() -> void:
	var left := counting()
	if left < 0.0:
		return
	var beat := ceili(left)
	if beat != _said:
		_said = beat
		Sfx.play(&"ui_accept" if beat == 0 else &"ui_tick")
		Settings.rumble(0.2, 0.7 if beat == 0 else 0.3, 0.1)
