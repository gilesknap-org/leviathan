class_name Bot extends Node
# Plays like a person: presses keys and moves the mouse through Input, sees only what is in view,
# reacts late, over- and under-shoots. `skill` picks a profile.

const SKILLS := {
	&"average": {reaction = 0.34, turn = 6.5, wobble = 1.9, lag = 0.13, trigger = 0.30, dodge = 0.5, weak = 0.25, sense = 0.6, range = 7.0},
	&"competent": {reaction = 0.23, turn = 9.5, wobble = 1.05, lag = 0.09, trigger = 0.21, dodge = 0.78, weak = 0.6, sense = 0.85, range = 8.5},
}
const KEYS := {
	forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, jump = KEY_SPACE, sprint = KEY_SHIFT, dash = KEY_Q,
	reload = KEY_R, heal = KEY_X, melee = KEY_V, flare = KEY_G, slot2 = KEY_2, slot3 = KEY_3, slot4 = KEY_4, grapple = KEY_C, use = KEY_E,
}

var player: Player
var skill := &"competent"
## Walk here when nothing threatens. INF stands guard.
var goal := Vector3.INF
## Look here when nothing threatens, instead of where it is going.
var stare := Vector3.INF
var active := true

var _p: Dictionary
var _down := {}
var _known := {}
var _target: Enemy
var _wobble := Vector2.ZERO
var _speed := Vector2.ZERO
var _aim_at := Vector3.ZERO
var _trigger := 0.0
var _firing := false
var _strafe := 1.0
var _strafe_wait := 0.0
var _think := 0.0
var _dodges := {}
var _tap := {}
var _rng := RandomNumberGenerator.new()
var _path_wait := 0.0
var _path := PackedVector3Array()
var _leaf_way := Vector3.ZERO
var _leaf_time := 0.0
var _query := NavigationPathQueryParameters3D.new()
var _found := NavigationPathQueryResult3D.new()
var _swap_wait := 0.0
var _heal_wait := 0.0
var _hook_wait := 0.0
var _ring_seen := false

func setup(who: Player, skill_: StringName, seed_ := 0) -> void:
	player = who
	skill = skill_
	_p = SKILLS[skill]
	_rng.seed = seed_
	who.motor.caught.connect(_tell_caught)

## Each of these is a gap in the level just as high as the body: worth a look.
func _tell_caught() -> void:
	print("CAUGHT between floor and roof at %s in %s" % [player.global_position.snappedf(0.01), Game.level_id])

func _exit_tree() -> void:
	release_all()

func release_all() -> void:
	for key: String in _down.keys():
		_key(key, false)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_firing = false

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not player.alive or not active:
		if _down:
			release_all()
		return
	for key: String in _tap.keys():
		_tap[key] -= delta
		if _tap[key] <= 0.0:
			_tap.erase(key)
			_key(key, false)
	_look_around(delta)
	_choose(delta)
	_dodge(delta)
	_aim(delta)
	_shoot(delta)
	_move(delta)
	_manage(delta)

# ---- input -------------------------------------------------------------

func _key(id: String, on: bool) -> void:
	if _down.get(id, false) == on:
		return
	if on:
		_down[id] = true
	else:
		_down.erase(id)
	var event := InputEventKey.new()
	event.physical_keycode = KEYS[id]
	event.keycode = KEYS[id]
	event.pressed = on
	Input.parse_input_event(event)

func tap(id: String, time := 0.07) -> void:
	_key(id, true)
	_tap[id] = time

func _mouse(button: MouseButton, on: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = on
	Input.parse_input_event(event)

func _turn(radians: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = radians / (PlayerView.MOUSE * Settings.num(&"mouse_sensitivity"))
	event.relative = event.screen_relative
	Input.parse_input_event(event)

# ---- perception --------------------------------------------------------

func _look_around(delta: float) -> void:
	_think -= delta
	if _think > 0.0:
		return
	_think = 0.08
	var eye := player.view.aim_origin()
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not e.targetable() or not e.hostile_to_player():
			_known.erase(e)
			continue
		var to := e.aim_point() - eye
		var seen := player.view.forward().angle_to(to.normalized()) < deg_to_rad(48)
		var clear := AimAssist._clear(player, eye, e.aim_point())
		# Things close by are heard, whichever way you face.
		var heard: bool = to.length() < 9.0 * _p.sense and e.velocity.length() > 1.0
		if (seen and clear) or heard:
			_known[e] = _known.get(e, {since = 0.0, last = 0.0})
			_known[e].since += 0.08
			_known[e].last = 0.0
			_known[e].clear = clear
		elif _known.has(e):
			_known[e].last += 0.08
			_known[e].clear = clear
			if _known[e].last > 4.0:
				_known.erase(e)

func _choose(_delta: float) -> void:
	for e: Variant in _known.keys():
		if not is_instance_valid(e) or not e.alive:
			_known.erase(e)
	var best: Enemy
	var top := -INF
	for e: Enemy in _known:
		if _known[e].since < _p.reaction:
			continue
		var gap := player.global_position.distance_to(e.global_position)
		var score := -gap + (4.0 if e == _target else 0.0) + (5.0 if e.state == Enemy.State.ATTACK else 0.0) - (8.0 if not _known[e].clear else 0.0)
		if e.id == &"spitter":
			score += 4.0
		if score > top:
			top = score
			best = e
	_target = best

# ---- acting ------------------------------------------------------------

func _dodge(_delta: float) -> void:
	var ring := BotBoss.ring_arrives(player)
	if ring and not _ring_seen and _rng.randf() < _p.dodge:
		tap("jump")
	_ring_seen = ring
	for e: Enemy in _known:
		if e.state != Enemy.State.ATTACK and not e.is_charging():
			_dodges.erase(e)
			continue
		if not _dodges.has(e):
			_dodges[e] = {at = _p.reaction * _rng.randf_range(0.8, 1.4), will = _rng.randf() < _p.dodge, t = 0.0}
		var d: Dictionary = _dodges[e]
		d.t += get_physics_process_delta_time()
		var gap := player.global_position.distance_to(e.global_position)
		if d.will and d.t > d.at and gap < 7.5:
			d.will = false
			_strafe = -_strafe if _rng.randf() < 0.4 else _strafe
			if player.motor.dash_ready <= 0.0:
				tap("dash")
			elif player.motor.on_ground and _rng.randf() < 0.4:
				tap("jump")

func _aim(delta: float) -> void:
	# Hand noise: slow drift plus lag behind anything that moves.
	_wobble += (-_wobble * 3.0 + Vector2(_rng.randfn(), _rng.randfn()) * _p.wobble * 3.2) * delta * 3.0
	var want: Vector3
	if is_instance_valid(_target):
		var gap := player.view.aim_origin().distance_to(_target.aim_point())
		var weak := _weak_spot()
		var point := _target.aim_point()
		if weak and gap < 14.0 and _rng.randf() < _p.weak:
			point = weak.global_position
		if _target is Boss:
			point = BotBoss.aim(_target, player.view.aim_origin())
		if _aim_at == Vector3.ZERO:
			_aim_at = point
		_aim_at = _aim_at.lerp(point, 1.0 - exp(-delta / _p.lag))
		want = _aim_at - player.view.aim_origin()
	else:
		_aim_at = Vector3.ZERO
		var ahead := _way() if goal != Vector3.INF else Vector3(sin(_strafe_wait * 2.0 + player.global_position.x), 0, cos(player.global_position.z + _strafe_wait))
		want = ahead if ahead.length() > 0.1 else player.view.forward()
		if stare != Vector3.INF:
			want = stare - player.view.aim_origin()
	var yaw := atan2(-want.x, -want.z) + deg_to_rad(_wobble.x)
	var pitch := atan2(want.y, Vector2(want.x, want.z).length()) + deg_to_rad(_wobble.y)
	var error := Vector2(wrapf(yaw - player.view.yaw, -PI, PI), pitch - player.view.pitch)
	# A flick followed by correction: speed grows with error up to the wrist's limit.
	var desired := (error * 11.0).limit_length(_p.turn)
	_speed = _speed.lerp(desired, 1.0 - exp(-24.0 * delta))
	_turn(Vector2(-_speed.x, -_speed.y) * delta)

## The head or weak spot on this side of the creature.
func _weak_spot() -> Node3D:
	var best: Node3D = null
	var eye := player.view.aim_origin()
	for box in _target.model.hitboxes:
		if is_instance_valid(box) and box.collision_layer != 0 and box.part in [&"head", &"weak"] \
				and (not best or eye.distance_to(box.global_position) < eye.distance_to(best.global_position)):
			best = box
	return best

func _shoot(delta: float) -> void:
	_trigger -= delta
	if _firing and _trigger < _p.trigger * 0.6 and player.arsenal.current != &"arc_lance":
		_mouse(MOUSE_BUTTON_LEFT, false)
		_firing = false
	if not is_instance_valid(_target) or not _known.has(_target) or not _known[_target].clear:
		return
	var to := _target.aim_point() - player.view.aim_origin()
	if _target is Boss:
		to = BotBoss.aim(_target, player.view.aim_origin()) - player.view.aim_origin()
		_hook_wait -= delta
		if _hook_wait <= 0.0 and BotBoss.wants_hook(player, _target) and player.view.forward().angle_to(to) < 0.05:
			tap("grapple")
			_hook_wait = _rng.randf_range(1.8, 3.5)
	var gap := to.length()
	if player.arsenal.loaded() == 0 and gap < 2.2 and _trigger <= 0.0:
		tap("melee")
		_trigger = 0.5
		return
	if _trigger > 0.0 or player.arsenal.reloading() or _armoured(_target):
		return
	var off := player.view.forward().angle_to(to.normalized())
	if player.arsenal.current == &"arc_lance":
		_firing = player.arsenal.venting <= 0.0 and off < 0.12 and gap < 13.0 + _target.aim_radius()
		_mouse(MOUSE_BUTTON_LEFT, _firing)
		_trigger = 0.1
		return
	if off < atan2(_target.aim_radius() * 1.25, gap) + deg_to_rad(0.6) and gap < (38.0 if player.arsenal.current != &"breacher" else 9.0):
		_mouse(MOUSE_BUTTON_LEFT, true)
		_firing = true
		_trigger = _p.trigger * _rng.randf_range(0.85, 1.35)

## Anyone learns after a few rounds that a charger's front stops them.
func _armoured(e: Enemy) -> bool:
	return e is Charger and not e is Boss and (e as Charger).dazed <= 0.0 and -player.view.forward().dot(e.forward()) > 0.25

func _move(delta: float) -> void:
	_strafe_wait -= delta
	if _strafe_wait <= 0.0:
		_strafe_wait = _rng.randf_range(0.6, 1.8)
		_strafe = -_strafe
	var wish := Vector3.ZERO
	var near := INF
	for e: Enemy in _known:
		var away := (player.global_position - e.global_position) * Vector3(1, 0, 1)
		near = minf(near, away.length())
		var room := BotBoss.distance(e, _p.range) if e is Boss else float(_p.range)
		wish += away.normalized() * clampf((room - away.length()) / 4.0, 0.0, 1.6)
		if e.is_charging():
			# Out of its lane, whichever side is nearer.
			var side := e.forward().cross(Vector3.UP)
			wish += side * (4.0 if side.dot(away) > 0.0 else -4.0) * _p.dodge
	if is_instance_valid(_target):
		var to := (_target.global_position - player.global_position) * Vector3(1, 0, 1)
		if _armoured(_target):
			# Work round to its back, whichever side is nearer.
			var side := to.normalized().cross(Vector3.UP)
			wish = wish * 0.4 + side * (1.2 if side.dot(-_target.forward()) > 0.0 else -1.2) + to.normalized() * (0.5 if to.length() > 5.0 else 0.0)
		else:
			wish += to.normalized().cross(Vector3.UP) * _strafe * 0.8
		if to.length() > 15.0 or not _known.get(_target, {}).get("clear", false):
			wish += to.normalized() * 0.7
	elif goal != Vector3.INF:
		wish = _round_leaf(_way(), delta)
	for spit: Node3D in get_tree().get_nodes_in_group(&"projectile"):
		if spit is Spit and spit._age > _p.reaction:
			var off: Vector3 = (player.global_position - (spit as Spit).mark) * Vector3(1, 0, 1)
			if off.length() < 2.8:
				wish += (off.normalized() if off.length() > 0.2 else player.view.forward().cross(Vector3.UP)) * 3.0 * _p.dodge
	for area: Node3D in get_tree().get_nodes_in_group(&"hazard"):
		# A drill that nobody has switched on is only something to walk past
		if area is HazardVolume and area.follows_flag and not area.is_live():
			continue
		var away := (player.global_position - area.global_position) * Vector3(1, 0, 1)
		if away.length() < 2.6:
			wish += away.normalized() * 2.0
	wish = _avoid_walls(wish)
	var local := Basis(Vector3.UP, player.view.yaw).inverse() * wish.limit_length(1.0)
	_key("forward", local.z < -0.3)
	_key("back", local.z > 0.3)
	_key("left", local.x < -0.3)
	_key("right", local.x > 0.3)
	_key("sprint", local.z < -0.5 and (_target == null or near > 12.0))

## The map of the ways knows nothing of a door that stands open into the room: out past the end of its leaf first.
func _round_leaf(wish: Vector3, delta: float) -> Vector3:
	_leaf_time -= delta
	if _leaf_time > 0.0:
		return _leaf_way
	var side := wish.normalized().cross(Vector3.UP) * PlayerMotor.RADIUS
	for off: Vector3 in [side, -side]:
		var from := player.global_position + Vector3.UP + off
		var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + wish.limit_length(2.5), Layers.WORLD))
		var door := Door.of(hit.collider) if hit else null
		if door and door.is_open:
			var out := door.global_basis.z
			_leaf_way = out * signf(out.dot(player.global_position - door.global_position))
			_leaf_time = 0.2
			return _leaf_way
	return wish

func _avoid_walls(wish: Vector3) -> Vector3:
	if wish.length() < 0.1:
		return wish
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * 0.6
	var best := wish
	var top := -INF
	for i in 8:
		var dir := wish.normalized().rotated(Vector3.UP, i * PI / 4.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 3.0, Layers.WORLD))
		var room: float = from.distance_to(hit.position) if hit else 3.0
		var score := dir.dot(wish.normalized()) * 1.4 + minf(room, 2.5) * 0.8
		if score > top:
			top = score
			best = dir * wish.length()
	return best

func _way() -> Vector3:
	_path_wait -= get_physics_process_delta_time()
	if _path_wait <= 0.0:
		_path_wait = 0.4
		_query.map = player.get_world_3d().navigation_map
		_query.start_position = player.global_position
		_query.target_position = goal
		_query.path_search_max_polygons = 0
		# Players may also drop where enemies could not climb back.
		_query.navigation_layers = 5
		NavigationServer3D.query_path(_query, _found)
		_path = _found.path
	while _path.size() > 1 and _path[0].distance_to(player.global_position) < 1.0:
		_path.remove_at(0)
	return (_path[0] - player.global_position) * Vector3(1, 0, 1) if _path else Vector3.ZERO

func _manage(delta: float) -> void:
	_swap_wait -= delta
	_heal_wait -= delta
	var near := INF
	for e: Enemy in _known:
		near = minf(near, player.global_position.distance_to(e.global_position))
	var arsenal := player.arsenal
	if player.health < 45.0 and Game.loadout.injectors > 0 and _heal_wait <= 0.0:
		tap("heal")
		_heal_wait = _rng.randf_range(1.5, 2.5)
	if arsenal.data and not arsenal.reloading() and arsenal.reserve() > 0:
		if arsenal.loaded() == 0 or (arsenal.loaded() < arsenal.data.magazine * 0.5 and near > 9.0):
			tap("reload")
	if _swap_wait > 0.0:
		return
	_swap_wait = 0.4
	var shells := arsenal.loaded(&"breacher") + arsenal.reserve(&"breacher")
	if Game.loadout.has_weapon(&"arc_lance") and is_instance_valid(_target) and _target is Boss:
		var cool := arsenal.venting <= 0.0 and arsenal.heat < 0.3
		if arsenal.current != &"arc_lance" and cool and near < 14.0:
			tap("slot4")
			_swap_wait = 1.0
			return
		if arsenal.current == &"arc_lance" and (arsenal.venting > 0.0 or near > 16.0):
			_mouse(MOUSE_BUTTON_LEFT, false)
			tap("slot2")
			_swap_wait = 1.0
			return
		if arsenal.current == &"arc_lance":
			return
	var close := 6.5 if is_instance_valid(_target) and _target is Boss else 4.5
	if Game.loadout.has_weapon(&"breacher") and shells > 0 and near < close and arsenal.current != &"breacher":
		tap("slot3")
		_swap_wait = 1.2
	elif arsenal.current == &"breacher" and (near > 8.0 or shells == 0) and not arsenal.reloading():
		tap("slot2")
		_swap_wait = 1.0
	var pack := 0
	for e: Enemy in _known:
		pack += int(e.id == &"skitter" and player.global_position.distance_to(e.global_position) < 9.0)
	if pack >= 3 and Game.loadout.flares > 0 and get_tree().get_nodes_in_group(&"flare").is_empty():
		tap("flare")
