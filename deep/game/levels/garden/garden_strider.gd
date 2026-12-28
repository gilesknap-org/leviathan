class_name GardenStrider extends AnimatableBody3D
# The strider: a slow walker as tall as a church that ferries whoever steps on to its back over the great hollow. It follows `path` (x and z,
# metres), its back at the node's height, four long legs finding the ground below. It sets off once somebody stands still on it,
# waits at either end, and comes back for whoever stands at the other one. The body is tools/creatures_garden/strider.py, a quarter
# of its size; everything it does is worked out here, bone by bone.

signal set_off(to_far: bool)
signal arrived(at_far: bool)

## The guest's: the body goes where the host says, and the legs, the neck and the lamp are worked out here from how it goes.
class Gait extends Node:
	func _physics_process(delta: float) -> void:
		(get_parent() as GardenStrider).follow(delta)

	func _process(delta: float) -> void:
		(get_parent() as GardenStrider)._process(delta)

@export var path: Array = []
@export var speed := 1.8
## Nobody aboard and somebody this near an end: that is where it goes.
@export var hears := 15.0

const PROPS := "res://levels/garden/props/"
const BODY := "res://levels/garden/creatures/strider.glb"
const SCALE := 4.0
## Its back under each plant that rides on it, measured on the model: how high, and which way it leans (x, z).
const SEATS: Array[Vector3] = [Vector3(0.21, 0.77, 0.19), Vector3(0.24, -0.8, 0.33), Vector3(0.28, 1.31, 0.38), Vector3(0.29, -0.99, 0.46), Vector3(0.29, 1.19, 0.21), Vector3(0.29, -1.39, 0.19), Vector3(0.31, 1.37, 0.0), Vector3(0.3, -1.34, 0.12), Vector3(0.3, 1.29, -0.15), Vector3(0.29, -1.44, -0.28), Vector3(0.28, 1.1, -0.43), Vector3(0.29, -1.15, -0.42), Vector3(0.22, 0.85, -0.41), Vector3(0.23, -0.87, -0.27)]
const LEGS: Array[String] = ["f_l", "f_r", "b_l", "b_r"]
const NECK: Array[StringName] = [&"neck1", &"neck2", &"neck3", &"neck4", &"neck5"]
const LAMP := Vector3(0, 6.6, -8.3)
const HIPS: Array[Vector3] = [Vector3(-2.3, -1.0, -2.3), Vector3(2.3, -1.0, -2.3), Vector3(-2.3, -1.0, 2.4), Vector3(2.3, -1.0, 2.4)]
const STANCE := 1.9              # how far outside its hips it puts its feet
const DECK := 0.0
const BOW := 0.72                # how far the neck leans aside for whoever steps off at the far shelf

var at_far := false
var moving := false
var along := 0.0
var _line := Curve3D.new()
var _base := 0.0
var _pace := 0.0
var _wait := 0.0
## Seconds it still waits for the second one.
var _patience := 14.0
## Seconds it stays for whoever stands here, when somebody waits at the other end.
var _stay := 0.0
var _asked := false
var _ferried := false            # somebody was aboard when it set off
## Who has ridden and has not been off it since: of two, only the other one asks for another ride.
var _rode: Array[Player] = []
var _off := 0.0
var _time := 0.0
var _pad := TriggerVolume.new()
var _look := Node3D.new()
var _feet: Array[Vector3] = []
var _from: Array[Vector3] = []
var _to: Array[Vector3] = []
var _lift: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _turn: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _legs: Array = []
var _skin: Skeleton3D
var _lamp := OmniLight3D.new()
var _gaze := Vector2.ZERO        # where the head is turned, yaw and pitch
var _bow := 0.0
var _aboard := 0.0
var _next := 0

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	sync_to_physics = false
	collision_layer = Layers.WORLD
	collision_mask = 0
	add_to_group(&"nav_ignore")
	add_to_group(&"persistent")
	set_meta(&"surface", &"flesh")

func _ready() -> void:
	_base = position.y
	for p: Array in path:
		_line.add_point(Vector3(p[0], 0, p[1]))
	for i in range(1, path.size() - 1):          # soften the corners
		var t := (_line.get_point_position(i + 1) - _line.get_point_position(i - 1)) / 6.0
		_line.set_point_in(i, -t)
		_line.set_point_out(i, t)
	_line.bake_interval = 0.5
	_shapes()
	add_child(_look)
	_dress()
	for l: OmniLight3D in [_lamp, OmniLight3D.new()]:
		l.light_color = Color("ffc98c")
		l.light_energy = 2.2
		l.omni_range = 8.0
		l.position = LAMP if l == _lamp else Vector3(0, -3.2, 0)
		_look.add_child(l)
	_pad.size = Vector3(4.2, 2.4, 5.0)
	_pad.position.y = 1.2
	_pad.name = "Pad"
	_pad.add_to_group(&"coop_local")
	add_child(_pad)
	if Coop.guest:
		var gait := Gait.new()
		gait.name = "Gait"
		add_child(gait)
	_place(0.0)
	for i in 4:
		_feet.append(_ground(_wanted(i, 0.0)))
	_from = _feet.duplicate()
	_to = _feet.duplicate()

func _dress() -> void:
	var body: Node3D = (load(BODY) as PackedScene).instantiate()
	body.scale = Vector3.ONE * SCALE
	_look.add_child(body)
	_skin = body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		m.extra_cull_margin = 6.0
	GardenLife.lift(body, 0.62)
	for i in 4:
		var bones := []
		for part: String in ["thigh", "shin", "foot"]:
			bones.append(_skin.find_bone(part + LEGS[i]))
		var at: Array[Vector3] = []
		for n: int in bones:
			at.append(_skin.get_bone_global_rest(n).origin)
		var side := Vector3(signf(HIPS[i].x), 0.0, signf(HIPS[i].z) * 0.55)
		var d := (at[2] - at[0]).normalized()
		side = (side - d * side.dot(d)).normalized()
		# What turns a frame laid along a leg into that leg's bone
		var hold := [_span(at[0], at[1], side, 1.0 / SCALE).affine_inverse() * _skin.get_bone_global_rest(bones[0]),
			_span(at[1], at[2], side, 1.0 / SCALE).affine_inverse() * _skin.get_bone_global_rest(bones[1]),
			Transform3D(Basis.from_scale(Vector3.ONE / SCALE), at[2]).affine_inverse() * _skin.get_bone_global_rest(bones[2])]
		_legs.append([bones, hold])
	# A little of the garden rides along
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in 14:
		var a := (0.29 + 0.42 * (i / 2) / 6.0) * PI * (1.0 if i % 2 else -1.0) + dice.randf_range(-0.05, 0.05)
		var plant := _part(["bloom_a", "fern", "star", "bloom_b", "fern", "beads", "bloom_c"][(i * 3) % 7])
		var seat := SEATS[i]
		plant.position = Vector3(sin(a) * 2.75, seat.x - 0.02, -cos(a) * 3.15)
		plant.rotation = Vector3(0, dice.randf() * TAU, -sin(a) * 0.25)
		if plant.name in [&"star", &"beads"]:		# what lies flat has to lie as the back does
			plant.basis = Basis(Quaternion(Vector3.UP, Vector3(seat.y, 1.0, seat.z).normalized())) * Basis(Vector3.UP, plant.rotation.y)
		plant.scale = Vector3.ONE * dice.randf_range(0.28, 0.46)
		_look.add_child(plant)

func _part(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = id
	if ResourceLoader.exists(PROPS + id + ".res"):
		m.mesh = load(PROPS + id + ".res")
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return m

func _shapes() -> void:
	var deck := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = 3.0
	disc.height = 0.6
	deck.shape = disc
	deck.position.y = DECK - 0.3
	add_child(deck)
	# A low rim, open fore and aft where one steps on and off
	for i in 16:
		var a := TAU * i / 16.0
		if absf(sin(a)) < 0.5:
			continue
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.3, 1.1, 1.25)
		s.shape = b
		s.position = Vector3(sin(a) * 3.0, 0.35, -cos(a) * 3.3)
		s.rotation.y = -a + PI * 0.5
		add_child(s)

func riding() -> bool:
	return _pad.has_player()

func carries(who: Node3D) -> bool:
	return is_instance_valid(who) and who in _pad.get_overlapping_bodies()

## The other one is near, on their feet, and not on its back yet: it does not leave without them. Not for ever.
func _waits() -> bool:
	return _patience > 0.0 and Coop.together() and Coop.all_up() and Coop.players().any(func(p: Player) -> bool:
		return not carries(p) and p.global_position.distance_to(global_position) < 30.0)

func length() -> float:
	return _line.get_baked_length()

func call_to(far: bool) -> void:
	if at_far != far and not moving:
		_go(far)

func _go(far: bool) -> void:
	moving = true
	at_far = far
	_ferried = riding()
	_rode.assign(Coop.players().filter(carries))
	Sfx.play(&"strider_call", global_position + Vector3.UP * 2.0)
	_patience = 14.0
	_stay = 6.0
	_asked = false
	Coop.tell(self, &"goes", far)
	set_off.emit(far)

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"goes" and value is bool and Coop.guest:
		at_far = value

func _physics_process(delta: float) -> void:
	_time += delta
	var lv := Game.level as Level
	if riding():
		_off = 0.0
		if not moving and Coop.together():
			_fetch(delta)
		if not moving and _wait > 1.0 and _waits():
			_patience -= delta
			if not _asked:
				_asked = true
				for p in Coop.players():
					if carries(p):
						Coop.tale.ask_to_wait(p)
		else:
			_wait += delta
		if not moving and _wait > 1.4:
			_go(not at_far)
	else:
		_wait = 0.0
		_off += delta
		if not moving:
			_stay -= delta
		if lv and is_instance_valid(lv.player) and _off > 2.0:
			_listen()
	var goal := length() if at_far else 0.0
	var gap := absf(goal - along)
	if moving:
		_pace = move_toward(_pace, minf(speed, 0.25 + gap * 0.45), delta * 0.5)
		along = move_toward(along, goal, _pace * delta)
		if along == goal:
			moving = false
			_pace = 0.0
			# Whoever has ridden may stay aboard and look about: only stepping off and on again asks for another ride
			_wait = -INF if _ferried else -1.5
			arrived.emit(at_far)
	_place(delta)
	_walk(delta)

## Guest: how fast it goes and which leg it lifts.
func follow(delta: float) -> void:
	_time += delta
	var was := along
	along = _line.get_closest_offset(Vector3(position.x, 0, position.z))
	_pace = lerpf(_pace, minf(absf(along - was) / maxf(delta, 0.001), speed), 1.0 - exp(-4.0 * delta))
	moving = _pace > 0.1
	_look.rotation = Vector3(sin(_time * 0.95 + 0.7) * 0.012, 0, sin(_time * 0.95) * (0.008 + 0.018 * _pace / speed))
	_walk(delta)

## With two, one may stay aboard while the other climbs on, or waits at the other end: neither keeps it standing.
func _fetch(delta: float) -> void:
	_rode = _rode.filter(func(p: Variant) -> bool: return is_instance_valid(p) and carries(p))
	if _wait < 0.0 and Coop.players().any(func(p: Player) -> bool: return carries(p) and p not in _rode):
		_wait = 0.0
	elif is_inf(_wait):
		_stay -= delta
		_listen()

## Somebody was left behind on a shelf, or is down on the lake's floor: go to the end where they will be. Whoever stands at this end
## may still climb on for a moment, but does not keep it from the one who waits over there.
func _listen() -> void:
	var here := false
	var there := false
	for p in Coop.players():
		var at := _bank(p)
		here = here or at == int(at_far)
		there = there or at == int(not at_far)
	if there and (not here or _stay <= 0.0):
		_go(not at_far)

## The end at which somebody waits: 0 near, 1 far, -1 neither.
func _bank(who: Player) -> int:
	for far: bool in [false, true]:
		var end := _line.sample_baked(length() if far else 0.0)
		var at := Vector3(who.global_position.x, 0, who.global_position.z)
		if at.distance_to(Vector3(end.x, 0, end.z)) < hears and absf(who.global_position.y - _base) < 4.0:
			return int(far)
	return 0 if at_far and who.global_position.y < _base - 6.0 else -1

func _place(delta: float) -> void:
	var at := _line.sample_baked(along)
	var ahead := _line.sample_baked(minf(along + 3.0, length())) - _line.sample_baked(maxf(along - 3.0, 0.0))
	var yaw := atan2(-ahead.x, -ahead.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-delta * 0.8)) if delta > 0.0 else yaw
	var step := _pace / speed
	position = Vector3(at.x, _base + sin(_time * 1.05) * 0.05 + sin(_time * 1.9) * 0.05 * step, at.z)
	_look.rotation = Vector3(sin(_time * 0.95 + 0.7) * 0.012, 0, sin(_time * 0.95) * (0.008 + 0.018 * step))

func _wanted(i: int, lead: float) -> Vector3:
	var out := HIPS[i] + Vector3(signf(HIPS[i].x) * STANCE, 0, signf(HIPS[i].z) * 1.0 - lead)
	return global_transform * out

func _ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, _base - 4.5, at.z), Vector3(at.x, _base - 30.0, at.z), Layers.WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else Vector3(at.x, _base - 20.5, at.z)

## One leg at a time, the one that lags most, slow and high.
func _walk(delta: float) -> void:
	if _feet.size() < 4:
		return
	var busy := false
	for i in 4:
		if _lift[i] < 1.0:
			busy = true
			_lift[i] = minf(_lift[i] + delta / 1.05, 1.0)
			var k := smoothstep(0.0, 1.0, _lift[i])
			_feet[i] = _from[i].lerp(_to[i], k) + Vector3.UP * sin(k * PI) * 2.4
			_turn[i] = lerp_angle(_turn[i], rotation.y, k)
			if _lift[i] == 1.0:
				if not Coop.guest:
					Sfx.play(&"strider_step", _feet[i])
					Fx.shake(0.05, _feet[i], 30.0)
	if busy:
		return
	var worst := 1.1 if moving else 1.6
	var which := -1
	for i: int in [_next, (_next + 1) % 4, (_next + 2) % 4, (_next + 3) % 4]:
		var want := _wanted(i, _pace * 1.5)
		var d := Vector2(want.x - _feet[i].x, want.z - _feet[i].z).length()
		if d > worst:
			worst = d
			which = i
	if which >= 0:
		_from[which] = _feet[which]
		_to[which] = _ground(_wanted(which, _pace * 2.2))
		_lift[which] = 0.0
		_next = [3, 2, 0, 1][which]

func _process(delta: float) -> void:
	if _feet.size() < 4:
		return
	var body := get_global_transform_interpolated() * _look.transform
	var back := (body * Transform3D(Basis.from_scale(Vector3.ONE * SCALE), Vector3.ZERO)).affine_inverse()
	for i in 4:
		_leg(i, back, body * HIPS[i], _feet[i] + Vector3.UP * 0.8, body.basis * Vector3(signf(HIPS[i].x), 0.0, signf(HIPS[i].z) * 0.55))
	_neck(body, delta)
	for i in 3:
		for s: String in ["_l", "_r"]:
			for k in 3:
				var w := _time * 0.8 - k * 0.7 + i * 1.9 + (0.8 if s == "_l" else 0.0)
				_bend(StringName("drop%d%s%s" % [i, "abc"[k], s]), Basis.from_euler(Vector3(sin(w) * 0.06 + _pace * 0.05, 0, cos(w * 0.83) * 0.05)))

## Two bones from hip to foot, the knee high and outwards.
func _leg(i: int, back: Transform3D, hip: Vector3, foot: Vector3, out: Vector3) -> void:
	var d := foot - hip
	var l := maxf(d.length(), 0.1)
	var a := maxf(9.6, l * 0.52)
	var b := maxf(11.8, l * 0.54)
	var x := (l * l + a * a - b * b) / (2.0 * l)
	var bend := sqrt(maxf(a * a - x * x, 0.0))
	var dir := d / l
	var side := (out - dir * out.dot(dir)).normalized()
	var knee := hip + dir * x + side * bend
	var bones: Array = _legs[i][0]
	var hold: Array = _legs[i][1]
	_skin.set_bone_global_pose(bones[0], back * _span(hip, knee, side, 1.0) * hold[0])
	_skin.set_bone_global_pose(bones[1], back * _span(knee, foot, side, 1.0) * hold[1])
	_skin.set_bone_global_pose(bones[2], back * Transform3D(Basis(Vector3.UP, _turn[i]), foot) * hold[2])

## A frame at a, its y from b to a and as long as that, its z sideways.
func _span(a: Vector3, b: Vector3, side: Vector3, thick: float) -> Transform3D:
	var y := a - b
	var l := y.length()
	y /= l
	var z := side.cross(y).normalized()
	return Transform3D(Basis(y.cross(z) * thick, y * l, z * thick), a)

## Turn a bone from its rest by a rotation given in the body's own axes; what hangs from it follows.
func _bend(bone: StringName, by: Basis) -> void:
	var i := _skin.find_bone(bone)
	var g := _skin.get_bone_global_rest(i).basis.orthonormalized()
	_skin.set_bone_pose_rotation(i, (_skin.get_bone_rest(i).basis.orthonormalized() * (g.inverse() * by * g)).get_rotation_quaternion())

## It looks round at whoever climbs on, then minds the way, and now and then looks back to see that they are still there.
func _neck(body: Transform3D, delta: float) -> void:
	var lv := Game.level as Level
	var who: Player = Coop.nearest(global_position) if lv and is_instance_valid(lv.player) else null
	_aboard = _aboard + delta if riding() else 0.0
	var want := Vector2(sin(_time * 0.21) * 0.25, 0.0)
	if who:
		var to := body.affine_inverse() * (who.global_position + Vector3.UP * 1.5) - Vector3(0, 5.0, -5.6)
		var far := to.length()
		if (_aboard > 0.0 and (_aboard < 7.0 or fmod(_aboard, 24.0) > 18.5)) or (_aboard == 0.0 and far < 34.0):
			want = Vector2(clampf(atan2(-to.x, -to.z), -2.3, 2.3), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.75, 0.4))
	var bow := 1.0 if at_far and absf(length() - along) < 3.0 else 0.0
	var ease_ := 1.0 - exp(-delta * 1.1)
	_gaze = _gaze.lerp(want, ease_)
	_bow = lerpf(_bow, bow, ease_)
	for i in NECK.size():
		var w := _time * 0.7 - i * 0.55
		var by := Basis.from_euler(Vector3(sin(w) * 0.022, _gaze.x * [0.04, 0.16, 0.24, 0.24, 0.17][i], cos(w * 0.8) * 0.018))
		if i < 2:
			by = Basis(Vector3.BACK, _bow * [BOW, -BOW * 0.55][i]) * by
		_bend(NECK[i], by)
	_bend(&"head", Basis.from_euler(Vector3(_gaze.y * 0.8 + sin(_time * 0.7 - 2.8) * 0.03, _gaze.x * 0.15, 0)))
	var h := _skin.find_bone(&"head")
	_lamp.position = (_skin.get_bone_global_pose(h) * _skin.get_bone_global_rest(h).affine_inverse() * (LAMP / SCALE)) * SCALE

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if at_far else null

## Guest: where it is comes with everything that moves. This is only where it is going; a save alone puts it at the end.
func show_state(value: Variant) -> void:
	at_far = value == true

func load_state(_value: Variant) -> void:
	at_far = true
	along = length()
	_place(0.0)
	for i in 4:
		_feet[i] = _ground(_wanted(i, 0.0))
