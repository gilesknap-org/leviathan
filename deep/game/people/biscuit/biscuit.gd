class_name Biscuit extends CharacterBody3D
# A baby warden that has decided you are its friend. Drop the scene in any level: it follows, looks at things, points at
# what you have missed, steals a wrench, likes being stroked and curls up when it is frightened. It has no health, blocks
# nobody, is hit by nothing, and frightens single skitters by accident.
#   group "biscuit_spot"    things worth pointing at: Node3D, optional metadata `flag` (points until it is set)
#   group "biscuit_likes"   things to go and sniff
# set_following(false) makes it wait where it is.
# With two there is one of it: the host's. It keeps to whoever is nearest, and the guest's does what it is told (_mirror).

signal pointed(at: Node3D)
signal stroked
signal arrived

enum Do { WAIT, FOLLOW, LOOK, POINT, STEAL, STROKE, CURL, REST, SCARE, GO, ACT }

const GRAVITY := 20.0
const NEAR := 2.1
const FAR := 3.6
const LOST := 26.0
## Times a second the guest is told.
const TOLD := 15.0
## From the mouth bone's axes to a thing held crosswise.
const ACROSS := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)

@export var following := true
## Has a wrench of Tully's and would like you to know it.
@export var may_steal := true

var doing := Do.FOLLOW
var model := BiscuitModel.new()
var agent := NavigationAgent3D.new()
var friend: Player
var goal := Vector3.INF
var _touch := Interactable.new()
var _time := 0.0
var _still := 0.0
var _next_idea := 12.0
var _stuck := 0.0
var _last_gap := 0.0
var _spot: Node3D
var _seen := {}
var _path_wait := 0.0
var _side := 1.0
## Working away at whatever is in its mouth. For staging.
var chewing := false
var _mouth := Node3D.new()
var _prize: Node3D
var _snack: Node3D
var _foe: Enemy
var _look_wait := 0.0
var _friend_was := Vector3.INF
var _good := Vector3.INF
var _trapped := false
var _mutter := 8.0
var _stride := 0.0
var _tell_wait := 0.0
var _pick_wait := 0.0
## Guest: what the host last said of it: [place, yaw, clip, pace, mood, watching, wrench, snack, chewing, may be stroked].
var _said := []

func _init() -> void:
	collision_layer = 0
	collision_mask = Layers.WORLD
	add_to_group(&"biscuit")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

func _ready() -> void:
	floor_max_angle = deg_to_rad(56)
	floor_snap_length = 0.5
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.24
	shape.shape = ball
	shape.position.y = 0.25
	add_child(shape)
	add_child(model)
	agent.path_desired_distance = 0.6
	agent.target_desired_distance = 0.6
	agent.path_max_distance = 4.0
	agent.path_search_max_polygons = 0
	agent.radius = 0.3
	add_child(agent)
	_touch.name = "Stroke"
	_touch.verb = "Stroke Biscuit"
	_touch.position.y = 0.5
	_touch.used.connect(_on_stroked)
	add_child(_touch)
	_open_wide()
	_prize = _wrench()
	_prize.hide()
	_mouth.add_child(_prize)
	RestPaint.hold(_prize)
	_snack = hard_tack()
	_snack.transform = Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.03, 0.035, 0.0))
	_snack.hide()
	_mouth.add_child(_snack)
	Fx.warm(global_position)

func set_following(on: bool) -> void:
	following = on
	if doing in [Do.WAIT, Do.FOLLOW]:
		_to(Do.FOLLOW if on else Do.WAIT)

## Pinned under something: curled up, and calling. Call with false when it is out.
func trap(on: bool) -> void:
	_trapped = on
	_to(Do.CURL if on else Do.FOLLOW)
	if not on:
		model.feel("happy")

## For staging: hold one clip and one mood until told otherwise.
func act(clip: StringName, mood: String) -> void:
	_trapped = false
	_to(Do.ACT)
	model.play(clip)
	if clip in [&"uncurl", &"steal", &"happy", &"stroke"]:
		_say(StringName("biscuit_" + clip))
	model.feel(mood)

## What it has in its mouth: 0 nothing, 1 Tully's wrench, 2 the wrench and a biscuit.
func hold_wrench(count: int) -> void:
	_prize.visible = count > 0
	_snack.visible = count > 1

## Walk there and stop; `arrived` when it does. For staging.
func go(to: Vector3) -> void:
	goal = to
	_to(Do.GO)

func _to(next: Do) -> void:
	doing = next
	_time = 0.0
	_stuck = 0.0
	_path_wait = 0.0

func _physics_process(delta: float) -> void:
	# A scene moves it on both machines by itself
	if Coop.guest and not Story.in_cutscene:
		_mirror(delta)
		return
	_time += delta
	_look_wait -= delta
	_choose_friend(delta)
	var wish := Vector3.ZERO
	if friend:
		_still = _still + delta if _friend_was.distance_to(friend.global_position) < 0.02 else 0.0
		_friend_was = friend.global_position
		_touch.enabled = doing not in [Do.CURL, Do.SCARE, Do.STEAL, Do.ACT] and not Game.in_combat()
		_mind_danger()
		wish = _act(delta)
	_move(wish, delta)
	_murmur(delta)
	_share(delta)

# ---- for two -----------------------------------------------------------

## The nearer one, once they are clearly nearer: it does not run to and fro between two who stand together.
func _choose_friend(delta: float) -> void:
	if not is_instance_valid(friend):
		friend = get_tree().get_first_node_in_group(&"player")
	_pick_wait -= delta
	if not Coop.together() or not friend or _pick_wait > 0.0 or doing not in [Do.FOLLOW, Do.REST, Do.WAIT, Do.CURL]:
		return
	_pick_wait = 1.0
	for p in Coop.players():
		if p != friend and p.alive and (not friend.alive or p.global_position.distance_to(global_position) * 1.8 < friend.global_position.distance_to(global_position)):
			friend = p
			_friend_was = p.global_position
			return

func _share(delta: float) -> void:
	_tell_wait -= delta
	if _tell_wait > 0.0 or not Coop.together() or Story.in_cutscene:
		return
	_tell_wait = 1.0 / TOLD
	# No infinity goes over the line
	var eyes: Variant = model.watching if model.watching.is_finite() else null
	Coop.tell(self, &"is", [global_position, rotation.y, model.clip, model.pace, model.mood_now, eyes, _prize.visible, _snack.visible, chewing, _touch.enabled], true)

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"is" and value is Array and value.size() == 10:
		_said = value

func _mirror(delta: float) -> void:
	if _said.is_empty():
		_touch.enabled = false
		return
	var to: Vector3 = _said[0]
	if global_position.distance_to(to) > 4.0:
		global_position = to
		rotation.y = _said[1]
		reset_physics_interpolation()
	global_position = global_position.lerp(to, 1.0 - exp(-12.0 * delta))
	rotation.y = lerp_angle(rotation.y, _said[1], 1.0 - exp(-12.0 * delta))
	velocity = Vector3.ZERO
	model.play(_said[2], _said[3])
	if model.mood_now != _said[4]:
		model.feel(_said[4])
	model.watching = _said[5] if _said[5] is Vector3 else Vector3.INF
	if _prize.visible and not _said[6]:
		_leave_wrench()
	_prize.visible = _said[6]
	_snack.visible = _said[7]
	chewing = _said[8]
	_touch.enabled = _said[9]

# ---- what it does ------------------------------------------------------

func _act(delta: float) -> Vector3:
	var gap := global_position.distance_to(friend.global_position)
	match doing:
		Do.WAIT:
			_settle(delta)
			return Vector3.ZERO
		Do.FOLLOW:
			return _follow(gap, delta)
		Do.REST:
			_settle(delta)
			if gap > FAR + 1.5 and following:
				_to(Do.FOLLOW)
			elif following and _time > 9.0 and _still > 6.0:
				_have_idea()
			return Vector3.ZERO
		Do.LOOK:
			if not is_instance_valid(_spot) or gap > 17.0 or _time > 14.0:
				return _done()
			model.watching = _spot.global_position
			if _reach(_spot.global_position, 1.0):
				model.feel("curious")
				_time = maxf(_time, 9.0)
				if model.clip != &"sniff":
					_say(&"biscuit_sniff")
				model.play(&"sniff")
				return Vector3.ZERO
			return _walk(_spot.global_position, 2.2, delta)
		Do.POINT:
			return _point(gap, delta)
		Do.STEAL:
			return _steal(delta)
		Do.STROKE:
			_face(friend.global_position - global_position, delta)
			if _time > 2.6:
				return _done()
			return Vector3.ZERO
		Do.CURL:
			model.play(&"curl")
			model.feel("afraid")
			if _trapped:
				if _time > 5.2 and gap < 70.0:
					_time = 0.0
					_say(&"biscuit_cry")
				return Vector3.ZERO
			if _time > 1.5 and not Game.in_combat() and Game.calm_for() > 1.2:
				model.play(&"shake")
				model.feel("happy")
				_say(&"biscuit_uncurl")
				_to(Do.STROKE)
			elif gap > LOST:
				_to(Do.FOLLOW)
			return Vector3.ZERO
		Do.SCARE:
			return _scare(delta)
		Do.GO:
			if _reach(goal, 0.7) or _time > 20.0:
				arrived.emit()
				_to(Do.FOLLOW if following else Do.WAIT)
				return Vector3.ZERO
			return _walk(goal, 3.4, delta)
	return Vector3.ZERO

func _done() -> Vector3:
	model.watching = Vector3.INF
	model.feel("calm")
	_to(Do.FOLLOW if following else Do.WAIT)
	return Vector3.ZERO

## Stands, sits, then sleeps, watching you as long as it can.
func _settle(delta: float) -> void:
	model.watching = friend.eye_position() if global_position.distance_to(friend.global_position) < 9.0 else Vector3.INF
	var dir := friend.global_position - global_position
	if _time < 24.0 and absf(angle_difference(rotation.y, atan2(-dir.x, -dir.z))) > 0.9:
		_face(dir, delta)
	if _time < 3.5:
		model.play(&"idle")
	elif _time < 24.0:
		model.play(&"sit")
	else:
		model.feel("sleepy")
		model.play(&"sleep")

func _follow(gap: float, delta: float) -> Vector3:
	model.watching = Vector3.INF
	if gap > LOST and _hidden():
		_catch_up()
		return Vector3.ZERO
	var place := _heel()
	if gap < NEAR + 1.0 and _in_the_way():
		_side = -_side if fmod(_time, 1.6) < delta else _side
		return _walk(place, 3.2, delta)
	if gap < FAR and friend.velocity.length() < 0.6:
		_to(Do.REST)
		return Vector3.ZERO
	_next_idea -= delta
	if _next_idea < 0.0 and gap < 9.0 and not Game.in_combat():
		_have_idea()
		return Vector3.ZERO
	var speed := clampf((global_position.distance_to(place) - 0.6) * 1.5, 0.0, 9.0)
	return _walk(place, maxf(speed, 1.2) if speed > 0.35 else 0.0, delta)

## Beside you and half a step back, on whichever side it already is.
func _heel() -> Vector3:
	var ahead := friend.view.forward()
	var right := Vector3(-ahead.z, 0, ahead.x).normalized()
	var off := global_position - friend.global_position
	if absf(off.dot(right)) > 0.8:
		_side = signf(off.dot(right))
	return friend.global_position + right * _side * 1.7 - Vector3(ahead.x, 0, ahead.z).normalized() * 0.9

func _in_the_way() -> bool:
	var ahead := friend.view.forward()
	var to := (global_position - friend.global_position)
	to.y = 0.0
	return to.normalized().dot(Vector3(ahead.x, 0, ahead.z).normalized()) > 0.72 and to.length() < 2.4 and friend.velocity.length() > 0.5

func _have_idea() -> void:
	_next_idea = randf_range(16.0, 30.0)
	for s: Node3D in get_tree().get_nodes_in_group(&"biscuit_spot"):
		var flag: Variant = s.get_meta(&"flag", "")
		if not _seen.has(s) and s.global_position.distance_to(friend.global_position) < 17.0 and not (flag and Game.flag(StringName(flag))):
			_spot = s
			_seen[s] = true
			_say(&"biscuit_call")
			_to(Do.POINT)
			return
	if may_steal and randf() < 0.3 and _still > 2.0:
		_to(Do.STEAL)
		return
	var best := 13.0
	_spot = null
	for s: Node3D in get_tree().get_nodes_in_group(&"biscuit_likes"):
		var d := s.global_position.distance_to(global_position)
		if d < best and _seen.get(s, -99.0) is float and _clock() - float(_seen.get(s, -99.0)) > 60.0:
			best = d
			_spot = s
	if _spot:
		_seen[_spot] = _clock()
		_to(Do.LOOK)

## Runs to the thing, points at it with its whole body, and waits to be admired.
func _point(gap: float, delta: float) -> Vector3:
	if not is_instance_valid(_spot) or _time > 45.0 or gap > 30.0:
		return _done()
	if not _reach(_spot.global_position, 1.7):
		return _walk(_spot.global_position, 5.0, delta)
	_face(_spot.global_position - global_position, delta)
	model.watching = _spot.global_position
	model.feel("curious")
	model.play(&"point")
	if _look_wait < 0.0:
		_look_wait = 4.5
		_say(&"biscuit_call")
	if gap < 3.4:
		pointed.emit(_spot)
		model.feel("happy")
		model.play(&"happy")
		_to(Do.STROKE)
	return Vector3.ZERO

## Comes up, takes the wrench, and does two laps of honour. Drops it when it forgets why.
func _steal(delta: float) -> Vector3:
	if not _prize.visible:
		if _reach(friend.global_position, 1.3) or _time > 6.0:
			_prize.show()
			_time = 0.0
			model.play(&"steal")
			model.feel("happy")
			_say(&"biscuit_steal")
			return Vector3.ZERO
		return _walk(friend.global_position, 2.0, delta)
	if _time < 0.7:
		return Vector3.ZERO
	if _time > 9.0:
		_prize.hide()
		_drop_wrench()
		return _done()
	var a := _time * 1.5 * _side
	return _walk(friend.global_position + Vector3(cos(a), 0, sin(a)) * 3.4, 5.6, delta, true)

func _on_stroked(who: Player) -> void:
	friend = who
	model.watching = friend.eye_position()
	model.play(&"stroke")
	model.feel("happy")
	_say(&"biscuit_stroke")
	stroked.emit()
	_to(Do.STROKE)

# ---- fright ------------------------------------------------------------

func _mind_danger() -> void:
	if doing in [Do.CURL, Do.SCARE, Do.GO, Do.ACT]:
		return
	var near: Array[Enemy] = []
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.faction == Enemy.PARASITE and not e.dormant and e.global_position.distance_to(global_position) < 11.0:
			near.append(e)
	if near.is_empty():
		return
	if near.size() == 1 and near[0].id == &"skitter" and not _seen.has(near[0]):
		_foe = near[0]
		_seen[_foe] = true
		_to(Do.SCARE)
	elif near.any(func(e: Enemy) -> bool: return e.is_hunting()):
		_drop_wrench()
		hold_wrench(0)
		_to(Do.CURL)
		_say(&"biscuit_curl")

## It only wanted to say hello. The skitter did not know that.
func _scare(delta: float) -> Vector3:
	if not is_instance_valid(_foe) or not _foe.alive or _time > 5.0:
		return _done()
	if not _reach(_foe.global_position, 1.5):
		return _walk(_foe.global_position, 6.4, delta)
	model.play(&"happy")
	model.feel("happy")
	_say(&"biscuit_brave")
	_foe.stagger()
	_foe._knock += (_foe.global_position - global_position).normalized() * 7.0 + Vector3.UP * 2.0
	_to(Do.STROKE)
	return Vector3.ZERO

# ---- getting about -----------------------------------------------------

func _reach(at: Vector3, how: float) -> bool:
	var off := at - global_position
	return Vector2(off.x, off.z).length() < how and absf(off.y) < 2.0

func _walk(to: Vector3, speed: float, delta: float, straight := false) -> Vector3:
	if speed <= 0.0:
		model.play(&"idle")
		return Vector3.ZERO
	_path_wait -= delta
	if _path_wait <= 0.0:
		_path_wait = 0.25
		agent.target_position = to
	var next := to if straight else agent.get_next_path_position()
	var dir := next - global_position
	var rise := dir.y
	dir.y = 0.0
	if dir.length() < 0.15:
		dir = to - global_position
		dir.y = 0.0
	dir = dir.normalized()
	_face(dir, delta)
	# Hops up what it cannot step up, a little higher than it needs to
	if is_on_floor() and (is_on_wall() or rise > 0.45) and velocity.length() < speed * 0.6:
		velocity.y = sqrt(2.0 * GRAVITY * clampf(rise + 0.35, 0.45, 1.6))
		model.play(&"jump")
	elif is_on_floor():
		var fast := speed > 2.6
		model.play(&"run" if fast else &"walk", clampf(speed / (BiscuitModel.RUN if fast else BiscuitModel.WALK), 0.6, 1.9))
	var gap := global_position.distance_to(to)
	_stuck = _stuck + delta if absf(gap - _last_gap) < speed * delta * 0.2 else maxf(_stuck - delta * 2.0, 0.0)
	_last_gap = gap
	if _stuck > 2.5 and _hidden():
		_catch_up()
	return dir * speed

func _face(dir: Vector3, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-9.0 * delta))

func _move(wish: Vector3, delta: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(wish, (22.0 if is_on_floor() else 5.0) * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	if is_on_floor():
		_good = global_position
	elif _good != Vector3.INF and global_position.y < _good.y - 14.0:
		_catch_up()

## Nobody is looking at it, so it may cheat.
func _hidden() -> bool:
	return Coop.watchers(get_viewport().get_camera_3d()).all(func(cam: Camera3D) -> bool:
		return not cam.is_position_in_frustum(global_position + Vector3.UP * 0.4) or cam.global_position.distance_to(global_position) > 60.0)

func _catch_up() -> void:
	if not is_instance_valid(friend):
		return
	var behind := friend.global_position - friend.view.forward().slide(Vector3.UP).normalized() * 7.0
	var at := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, behind)
	if absf(at.y - friend.global_position.y) > 5.0 or at.distance_to(friend.global_position) > 14.0:
		return
	global_position = at + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_stuck = 0.0
	reset_physics_interpolation()

# ---- the wrench --------------------------------------------------------

## Things are carried on the bone between its teeth, crosswise.
func _open_wide() -> void:
	for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		if s.find_bone("mouth") >= 0:
			var jaw := BoneAttachment3D.new()
			jaw.bone_name = "mouth"
			s.add_child(jaw)
			jaw.add_child(_mouth)
			_mouth.basis = ACROSS
			return
	model.add_child(_mouth)
	_mouth.position = Vector3(0, 0.42, -0.52)
	_mouth.rotation_degrees = Vector3(0, 90, 8)

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 if chewing else 0.0
	_prize.basis = Basis(Vector3.RIGHT, sin(t * 15.0) * 0.16) * Basis(Vector3.BACK, sin(t * 7.5) * 0.12)

## A ship's biscuit.
static func hard_tack() -> Node3D:
	var m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.042
	disc.bottom_radius = 0.04
	disc.height = 0.012
	m.mesh = disc
	var baked := StandardMaterial3D.new()
	baked.albedo_color = Color("c98f4e")
	baked.roughness = 0.9
	m.material_override = baked
	return m

func _wrench() -> Node3D:
	var holder := Node3D.new()
	for part: Array in [[Vector3(0.03, 0.012, 0.26), Vector3.ZERO], [Vector3(0.075, 0.016, 0.05), Vector3(0, 0, -0.14)], [Vector3(0.018, 0.016, 0.05), Vector3(0.03, 0, -0.18)],
			[Vector3(0.018, 0.016, 0.05), Vector3(-0.03, 0, -0.18)], [Vector3(0.06, 0.016, 0.05), Vector3(0, 0, 0.14)]]:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		m.mesh = box
		m.position = part[1]
		m.material_override = WorldMaterials.find("steel_galv")
		holder.add_child(m)
	return holder

func _drop_wrench() -> void:
	if not _prize.visible:
		return
	Sfx.play(&"spanner_hit_metal", global_position, -8.0)
	_leave_wrench()

func _leave_wrench() -> void:
	var left := _wrench()
	left.name = "Wrench"
	get_parent().add_child(left)
	left.global_position = global_position + Vector3.UP * 0.03
	left.rotation = Vector3(0, randf() * TAU, 0)
	get_tree().create_timer(60.0, false).timeout.connect(left.queue_free)

func _say(sound: StringName) -> void:
	Sfx.play(sound, global_position + Vector3.UP * 0.4)

## Snores, mutters and feet: what it does without thinking.
func _murmur(delta: float) -> void:
	_mutter -= delta
	if _mutter < 0.0 and not _trapped:
		if model.clip == &"sleep":
			_mutter = 3.6
			_say(&"biscuit_sleep")
		elif doing in [Do.REST, Do.FOLLOW]:
			_mutter = randf_range(9.0, 20.0)
			_say(&"biscuit_happy" if doing == Do.FOLLOW and velocity.length() > 3.0 else &"biscuit_idle")
	var pace := Vector2(velocity.x, velocity.z).length()
	_stride += pace * delta
	if is_on_floor() and _stride > (0.62 if pace > 2.6 else 0.34):
		_stride = 0.0
		_say(&"biscuit_footstep")

func _clock() -> float:
	return Time.get_ticks_msec() / 1000.0
