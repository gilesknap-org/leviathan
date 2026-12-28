class_name LineTool extends Node
# One player's end of the Line: reads the controls, says what is in reach, and moves the player when the line does.
# The player's own movement code is left alone. This runs just before it (to take the button and hold back its idea of
# falling) and just after everything else (to swing, tow or hold still).

signal caught(speed: float)
signal denied

const CONE := 9.0
const PAD_CONE := 13.0
const TAP := 0.22
const GRAVITY := 16.5
## Leaning into a swing. It does less and less from the first angle and nothing past the second: alone you never get the
## whole way, however long you try.
const LEAN := 3.0
const LEAN_FADES := deg_to_rad(28.0)
const LEAN_ENDS := deg_to_rad(42.0)
const TOW := 1.7
const DRAG := 0.04
## With the stick let go a small swing settles.
const SETTLE := 1.6
## Drawing in at the bottom gives more than it should, so that pumping works for people whose timing is only fair.
const PUMP := 1.4
const TOP_SPEED := 15.0

class Before extends Node:
	var tool: LineTool
	func _init(of: LineTool) -> void:
		tool = of
		process_physics_priority = -1
	func _physics_process(delta: float) -> void:
		# Our own doings are heard on the partner's machine too.
		Coop.echo.mine += 1
		tool._before(delta)
		Coop.echo.mine -= 1

var player: Player
var slot := 0
## Feet planted, and forward and back work the winch: whoever is crouched on solid ground, see _match_stance().
var braced := false
var hanging := false
## Something is holding the player in place: a socket, a crane's lever.
var pins := {}
var plug := ""
## In player weights, smoothed: what the hands feel.
var tension := 0.0
var target: Node3D
## What would be the target but for distance or something in the way, and how far it is.
var refused: Node3D
var off_line := false

## This crouch has braced them. Pulled off their feet, they must crouch anew.
var _low := false
## Braced at the lip by the pull itself, without crouching.
var _dug_in := false
var _press := -1.0
var _mine := false
var _vel := Vector3.ZERO
var _pos := Vector3.ZERO
var _pivot := Vector3.INF
var _reach := 0.0
var _give := 0.0
var _ground := 0.0
var _hung := 0.0
var _last_tap := 9.0
var _sent := {}
var _send_wait := 0.0
var _buzz := 0.0

func setup(who: Player) -> void:
	player = who
	slot = Pair.slot_of(who)
	name = "LineTool"
	process_physics_priority = 10
	_ground = player.global_position.y
	add_child(Before.new(self))
	if player.controlled:
		var hud := LineHud.new()
		add_child(hud)
		hud.setup(self)
		_ready_hands()

## The launcher is in your hands when you clip on, whether you carry one or not. Left to load at that moment it would hold
## the whole game up for a second.
func _ready_hands() -> void:
	for sound: StringName in [&"grapple_fire", &"grapple_hit", &"grapple_reel", &"grapple_return"]:
		Sfx.variants(sound)
	player.arsenal.hands._model(&"grapple")

static func of(who: Node) -> LineTool:
	return who.get_node_or_null(^"LineTool") as LineTool

func line() -> CoopLine:
	return CoopLine.current

func on_line() -> bool:
	return is_instance_valid(line()) and line().holds(slot) and line().points.size() > 1

func still() -> bool:
	return braced or plug != "" or not pins.is_empty()

func pin(who: Object, on: bool) -> void:
	if on:
		pins[who.get_instance_id()] = true
	else:
		pins.erase(who.get_instance_id())

func set_plug(socket: String) -> void:
	plug = socket
	braced = false
	_low = false

# ---- controls ----------------------------------------------------------

func _before(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(line()):
		return
	_last_tap += delta
	if not player.alive or player.get("down") == true:
		braced = false
		plug = ""
		pins.clear()
		_leave()
		return
	_aim()
	var m := player.motor
	if m.pressed(&"grapple") and (target or on_line() or refused and not _hook_wants()):
		_mine = true
		_press = 0.0
		# Keep the grapple from firing the same press at the wall.
		player.arsenal.grapple.cooldown = maxf(player.arsenal.grapple.cooldown, 0.05)
		# In use, the same button is the winch: only a tap throws, and only once it has proved to be one.
		if target and not hanging and not still():
			_fire()
	elif _mine and m.held(&"grapple"):
		_press += delta
		player.arsenal.grapple.cooldown = maxf(player.arsenal.grapple.cooldown, 0.05)
	elif _mine:
		_mine = false
		if _press >= 0.0 and _press < TAP:
			if target:
				_fire()
			else:
				_tapped()
		_press = -1.0
	if on_line():
		if braced and m.pressed(&"jump"):
			brace(false)
		if hanging and m.pressed(&"jump") and _hung > 0.2:
			_leap()
	else:
		braced = false
		_low = false
	if hanging:
		_pos = player.global_position
		# Hauled up to a lip and pushing at it, you climb over by hand; jump is for leaping off.
		if not player.is_on_floor() and m.input_vector().length() > 0.5 and _vel.length() < 4.5:
			m._buffer = maxf(m._buffer, 0.02)

func _hook_wants() -> bool:
	return Game.loadout.has_weapon(&"grapple") and player.arsenal.grapple.candidate() != null

## Braced goes with crouched, whether crouch is held or toggled. By what the player asks for: under a low roof, where they cannot
## stand up, they may still crawl on.
func _match_stance() -> void:
	if not on_line():
		return
	if not player.motor._crouch_held:
		_low = false
		if not _dug_in:
			brace(false)
	elif not player.is_on_floor():
		_low = braced
	elif not _low and not hanging and not plug:
		_low = true
		_dug_in = false
		brace(true)

func brace(on: bool) -> void:
	if braced == on:
		return
	braced = on
	Sfx.play(&"step_metal" if on else &"mantle", player.global_position, -4.0)
	if player.controlled:
		Settings.rumble(0.25, 0.35 if on else 0.0, 0.07)

func _fire() -> void:
	var key := "@%d" % Pair.slot_of(target) if target is CharacterBody3D else (target as LineRing).key()
	line().ask(&"clip", slot, key)
	Sfx.play(&"grapple_fire", player.global_position + Vector3.UP)
	Sfx.play(&"grapple_hit", target.global_position + (Vector3.UP if target is CharacterBody3D else Vector3.ZERO))
	if player.controlled:
		player.arsenal.hands.gesture(&"grapple")
		Settings.rumble(0.2, 0.6, 0.1)
	_press = TAP

func _tapped() -> void:
	if not on_line():
		if player.controlled:
			Sfx.play(&"ui_deny")
		denied.emit()
		return
	# Letting somebody drop takes two taps.
	if (hanging or line().hanging(line().beyond(slot))) and _last_tap > 0.4:
		_last_tap = 0.0
		return
	line().ask(&"stow", slot)
	Sfx.play(&"grapple_return", null, -4.0)

func _leap() -> void:
	_leave()
	var way := player.velocity
	player.velocity = Vector3(way.x * 1.08, maxf(way.y, 0.0) * 0.8 + 4.6, way.z * 1.08)
	line().ask(&"stow", slot)
	Sfx.play(&"grapple_return", null, -2.0)
	Sfx.play(&"player_jump", null, -4.0)

func _leave() -> void:
	if hanging:
		# Crouch was for sliding down. Where it is toggled, they would land crouched.
		player.motor._crouch_held = false
	hanging = false
	_hung = 0.0
	_give = 0.0

## What the bracket is on.
func _aim() -> void:
	target = null
	refused = null
	if not player.is_inside_tree():
		return
	var eye := player.view.aim_origin()
	var ahead := player.view.forward()
	var cone := PAD_CONE if Controls.pad_active else CONE
	var least := cone
	var least_refused := cone * 0.7
	var things: Array[Node3D] = []
	things.assign(get_tree().get_nodes_in_group(&"line_ring"))
	var partner := Pair.partner_of(player)
	if partner and Pair.is_up(partner) and not (line().holds(slot) and line().holds(1 - slot)):
		things.append(partner)
	for thing in things:
		var body := thing is CharacterBody3D
		if not body and not (thing as LineRing).offered():
			continue
		if not body and (hanging or line().hanging("@%d" % (1 - slot))) and (thing as LineRing).key() == line().over:
			# Nobody means to take the line off the wheel that is holding somebody up.
			continue
		var at := CoopLine.chest(thing) if body else thing.global_position
		var to := at - eye
		var far := to.length()
		var reach := CoopLine.THROW if body or (thing as LineRing).reach <= 0.0 else (thing as LineRing).reach
		if far > reach * 1.8 or far < 0.3:
			continue
		var angle := rad_to_deg(ahead.angle_to(to / far)) - (6.0 if far < 2.5 else 0.0)
		if angle > cone:
			continue
		if far <= reach and _sees(eye, at):
			if angle < least:
				least = angle
				target = thing
		elif angle < least_refused:
			least_refused = angle
			refused = thing

func _sees(from: Vector3, to: Vector3) -> bool:
	var hit := RopePath._ray(player.get_world_3d().direct_space_state, from, to)
	return not hit or (hit.position as Vector3).distance_to(to) < 0.35

# ---- after everyone has moved ------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree() or not is_instance_valid(line()):
		return
	Coop.echo.mine += 1
	_match_stance()
	if still() and player.alive:
		_stand(delta)
	off_line = not on_line()
	if off_line or not player.alive or player.motor.mode in [PlayerMotor.Mode.MANTLE, PlayerMotor.Mode.LADDER, PlayerMotor.Mode.HOOK]:
		_leave()
		tension = move_toward(tension, 0.0, delta * 4.0)
	elif still():
		_leave()
		var pull: float = line().grips[1 - slot].load if line().taut() and line().beyond(slot) == "@%d" % (1 - slot) else 0.0
		tension = lerpf(tension, pull, 1.0 - exp(-9.0 * delta))
	else:
		_on_the_line(delta)
	if player.is_on_floor():
		_ground = player.global_position.y
	_report(delta)
	_feel(delta)
	Coop.echo.mine -= 1

func _on_the_line(delta: float) -> void:
	var l := line()
	var pivot := l.pivot_for(slot)
	var chest := CoopLine.chest(player)
	var reach := maxf((l.length if l.locked else CoopLine.DRUM) - l.spent_beyond(slot), 0.35)
	var gap := chest.distance_to(pivot)
	var grounded := player.is_on_floor()
	if hanging and grounded and _hung > 0.1:
		_leave()
	# Off your own feet, or off the ground because somebody braced is winding you in from above.
	elif not hanging and l.locked and _bears(l) and (gap > reach - 0.03 if not grounded \
			else gap > reach + 0.08 and l.firm(l.beyond(slot)) and pivot.y - chest.y > gap * 0.4):
		hanging = true
		_hung = 0.0
		_vel = player.velocity
		_pos = player.global_position
		_pivot = pivot
		_reach = reach
		var speed := maxf(_vel.dot((chest - pivot).normalized()), 0.0)
		_give = clampf(speed * 0.05, 0.0, 0.5)
		if speed > 2.5:
			caught.emit(speed)
			Sfx.play(&"grapple_hit", player.global_position, clampf(speed - 9.0, -8.0, 2.0))
			if player.controlled:
				Settings.rumble(0.3, clampf(speed / 10.0, 0.3, 1.0), 0.18)
				player.view.add_trauma(clampf(speed * 0.03, 0.05, 0.35))
	if hanging:
		_hang(delta, pivot, reach)
	else:
		_leash(delta, pivot, reach, gap, grounded)

## Whether the other end holds: a loose partner on their feet still does, but is towed.
func _bears(l: CoopLine) -> bool:
	return l.beyond(slot) != ""

func _hang(delta: float, pivot: Vector3, reach: float) -> void:
	var up := Vector3.UP * CoopLine.CHEST
	# A bend that moved further than anything it could be riding on is another bend.
	var same := pivot.distance_to(_pivot) < 0.12
	var drift := (pivot - _pivot) / delta if same else Vector3.ZERO
	player.global_position = _pos
	_hung += delta
	_give = maxf(_give - delta * 1.4, 0.0)
	var v := _vel
	v += (Vector3.DOWN * GRAVITY + _leaning(v - drift, pivot, reach)) * delta
	var idle := player.motor._wish().length() < 0.1
	v -= (v - drift) * (lerpf(SETTLE, DRAG, clampf((v - drift).length() / 4.0, 0.0, 1.0)) if idle else DRAG) * delta
	var chest := _pos + up
	var free := reach + _give
	# Drawing in quickens a swing and paying out slows it, as on a playground.
	if same and _reach > 0.5 and reach > 0.5:
		var in_ := (pivot - chest).normalized()
		var along := v.dot(in_)
		v = in_ * along + (v - in_ * along) * clampf(pow(_reach / reach, PUMP) if _reach > reach else _reach / reach, 0.96, 1.07)
	var next := chest + v * delta
	var away := next - pivot
	var out := away.length()
	var pull := 0.0
	if out > free:
		var dir := away / out
		# Two people on one line over a beam share what there is.
		var share := 0.5 if line().hanging(line().beyond(slot)) and not line().firm(line().beyond(slot)) else 1.0
		next = pivot + dir * lerpf(out, free, share if out - free > 0.02 or share == 1.0 else 1.0)
		var speed := (v - drift).dot(dir)
		pull = -dir.y + (v - drift).length_squared() / maxf(out, 1.0) / GRAVITY
		if speed > 0.0:
			v -= dir * speed
		elif speed < -0.4:
			# Hauled up: carry the winch's pace, not a leftover of it.
			v -= dir * (speed + 0.4) * minf(delta * 8.0, 1.0)
	v = v.limit_length(TOP_SPEED)
	player.floor_snap_length = 0.0
	player.velocity = ((next - chest) / delta).limit_length(TOP_SPEED + 4.0)
	player.move_and_slide()
	for i in player.get_slide_collision_count():
		var n := player.get_slide_collision(i).get_normal()
		if v.dot(n) < 0.0:
			v = v.slide(n) * 0.98 + n * minf(-v.dot(n) * 0.25, 1.5)
	player.motor.on_ground = player.is_on_floor()
	player.velocity = v
	_vel = v
	_pos = player.global_position
	_pivot = pivot
	_reach = reach
	tension = lerpf(tension, clampf(pull, 0.0, 3.0), 1.0 - exp(-10.0 * delta))

func _leaning(v: Vector3, pivot: Vector3, reach: float) -> Vector3:
	var lean := player.motor._wish() * LEAN
	if lean.dot(v) <= 0.0:
		return lean
	# How far out this swing will carry as it is.
	var below := pivot.y - CoopLine.chest(player).y
	var top := acos(clampf((below - v.length_squared() * 0.5 / GRAVITY) / maxf(reach, 0.5), -1.0, 1.0))
	return lean * (1.0 - smoothstep(LEAN_FADES, LEAN_ENDS, top))

## On foot, or falling with line to spare: the end of the line is the end of your walk, and a falling partner tows you.
func _leash(delta: float, pivot: Vector3, reach: float, gap: float, grounded: bool) -> void:
	var l := line()
	var to := pivot - CoopLine.chest(player)
	var pull := 0.0
	if grounded and l.hanging(l.beyond(slot)) and l.taut():
		var flat := to * Vector3(1, 0, 1)
		pull = l.grips[1 - slot].load
		if flat.length() < 0.95 and to.y < 0.6:
			# Heels at the lip.
			brace(true)
			_dug_in = true
		else:
			_shift(flat.normalized() * TOW * delta)
	elif gap > reach + 0.01:
		var dir := to / maxf(gap, 0.01)
		var step := dir * minf(gap - reach, 0.4)
		if grounded and not l.firm(l.beyond(slot)):
			step = step * Vector3(1, 0, 1) * 0.5
		_shift(step)
		var out := -player.velocity.dot(dir)
		if out > 0.0:
			player.velocity += dir * out
		pull = 0.6
	tension = lerpf(tension, pull, 1.0 - exp(-8.0 * delta))

## Move without going through things, sliding along them.
func _shift(by: Vector3) -> void:
	for i in 3:
		var hit := player.move_and_collide(by)
		if not hit:
			return
		by = hit.get_remainder().slide(hit.get_normal())

## Feet planted: undo the walking of this tick but ride whatever is underfoot.
func _stand(delta: float) -> void:
	if player.is_on_floor():
		var own := player.get_real_velocity() - player.get_platform_velocity()
		player.global_position -= Vector3(own.x, 0, own.z) * delta
		player.velocity = Vector3(0, player.velocity.y, 0)

func _reel() -> float:
	if off_line:
		return 0.0
	var m := player.motor
	if hanging:
		if m.held(&"crouch"):
			return 1.0
		return -0.85 if _mine and _press > TAP else 0.0
	if braced or plug:
		var stick := m.input_vector().y
		if absf(stick) > 0.25:
			return -signf(stick) * clampf((absf(stick) - 0.15) / 0.8, 0.0, 1.0)
		return -1.0 if _mine and _press > TAP else 0.0
	return 0.0

func _report(delta: float) -> void:
	var fallen := not player.is_on_floor() and _ground - player.global_position.y > 0.7
	var grip := {
		braced = braced or not pins.is_empty(), reel = snappedf(_reel(), 0.1), hanging = hanging,
		grab = not off_line and (fallen or _mine and _press > TAP and not hanging), plug = plug, load = snappedf(tension, 0.1),
	}
	line().grips[slot] = grip
	_send_wait -= delta
	if grip != _sent or _send_wait <= 0.0:
		_sent = grip
		_send_wait = 0.25
		line().report(slot, grip)

## What the hands and eyes are told about the load.
func _feel(delta: float) -> void:
	if not player.controlled:
		return
	_buzz -= delta
	if tension > 0.25 and _buzz <= 0.0:
		_buzz = 0.12
		var reeling := absf(_reel()) > 0.1
		Settings.rumble(clampf(tension * 0.12, 0.0, 0.4) + (0.14 if reeling else 0.0), 0.12 if reeling else 0.0, 0.14)

func _process(delta: float) -> void:
	if is_instance_valid(player) and player.controlled and tension > 0.1 and not Settings.on(&"reduce_motion") and _pivot != Vector3.INF and hanging:
		var side := (_pivot - CoopLine.chest(player)).normalized().dot(player.view.global_basis * Basis(Vector3.UP, player.view.yaw).x)
		player.view._tilt += -side * 0.5 * minf(tension, 1.5) * delta
