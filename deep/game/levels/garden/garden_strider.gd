class_name GardenStrider extends AnimatableBody3D
# The strider: a slow walker as tall as a church that ferries whoever steps on to its back over the great hollow. It follows `path` (x and z,
# metres), its back at the node's height, four long legs finding the ground below. It sets off once somebody stands still on it,
# waits at either end, and comes back for whoever stands at the other one. First body; the modelled one replaces the four meshes.

signal set_off(to_far: bool)
signal arrived(at_far: bool)

@export var path: Array = []
@export var speed := 1.8
## Nobody aboard and somebody this near an end: that is where it goes.
@export var hears := 15.0

const PROPS := "res://levels/garden/props/"
const HIPS: Array[Vector3] = [Vector3(-2.3, -1.0, -2.3), Vector3(2.3, -1.0, -2.3), Vector3(-2.3, -1.0, 2.4), Vector3(2.3, -1.0, 2.4)]
const STANCE := 1.9              # how far outside its hips it puts its feet
const DECK := 0.0

var at_far := false
var moving := false
var along := 0.0
var _line := Curve3D.new()
var _base := 0.0
var _pace := 0.0
var _wait := 0.0
var _off := 0.0
var _time := 0.0
var _pad := TriggerVolume.new()
var _look := Node3D.new()
var _feet: Array[Vector3] = []
var _from: Array[Vector3] = []
var _to: Array[Vector3] = []
var _lift: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _legs: Array = []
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
	_look.add_child(_part("strider_back"))
	for i in 4:
		var leg := [_part("strider_thigh"), _part("strider_shin"), _part("strider_foot")]
		for m: MeshInstance3D in leg:
			m.top_level = true
			m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(m)
		_legs.append(leg)
	for spot: Vector3 in [Vector3(0, 3.4, -8.3), Vector3(0, -2.6, 0)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffd9a0")
		l.light_energy = 2.2
		l.omni_range = 8.0
		l.position = spot
		_look.add_child(l)
	_pad.size = Vector3(4.2, 2.4, 5.0)
	_pad.position.y = 1.2
	add_child(_pad)
	_place(0.0)
	for i in 4:
		_feet.append(_ground(_wanted(i, 0.0)))
	_from = _feet.duplicate()
	_to = _feet.duplicate()

func _part(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = id
	if ResourceLoader.exists(PROPS + id + ".res"):
		m.mesh = load(PROPS + id + ".res")
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.extra_cull_margin = 3.0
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

func length() -> float:
	return _line.get_baked_length()

func call_to(far: bool) -> void:
	if at_far != far and not moving:
		_go(far)

func _go(far: bool) -> void:
	moving = true
	at_far = far
	Sfx.play(&"strider_call", global_position + Vector3.UP * 2.0)
	set_off.emit(far)

func _physics_process(delta: float) -> void:
	_time += delta
	var lv := Game.level as Level
	var who: Player = lv.player if lv and is_instance_valid(lv.player) else null
	if riding():
		_off = 0.0
		_wait += delta
		if not moving and _wait > 1.4:
			_go(not at_far)
	else:
		_wait = 0.0
		_off += delta
		if who and _off > 2.0:
			_listen(who)
	var goal := length() if at_far else 0.0
	var gap := absf(goal - along)
	if moving:
		_pace = move_toward(_pace, minf(speed, 0.25 + gap * 0.45), delta * 0.5)
		along = move_toward(along, goal, _pace * delta)
		if along == goal:
			moving = false
			_pace = 0.0
			_wait = -1.5
			arrived.emit(at_far)
	_place(delta)
	_walk(delta)

## Left behind on a shelf, or down on the lake's floor: go to the end where they will be.
func _listen(who: Player) -> void:
	for far: bool in [false, true]:
		var end := _line.sample_baked(length() if far else 0.0)
		var at := Vector3(who.global_position.x, 0, who.global_position.z)
		if at.distance_to(Vector3(end.x, 0, end.z)) < hears and absf(who.global_position.y - _base) < 4.0:
			if at_far != far:
				_go(far)
			return
	if at_far and who.global_position.y < _base - 6.0:
		_go(false)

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
			if _lift[i] == 1.0:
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

func _process(_delta: float) -> void:
	if _feet.size() < 4:
		return
	var body := get_global_transform_interpolated() * _look.transform
	for i in 4:
		_leg(_legs[i], body * HIPS[i], _feet[i] + Vector3.UP * 0.8, body.basis * Vector3(signf(HIPS[i].x), 0.0, signf(HIPS[i].z) * 0.55))

## Two bones from hip to foot, the knee high and outwards.
func _leg(parts: Array, hip: Vector3, foot: Vector3, out: Vector3) -> void:
	var d := foot - hip
	var l := maxf(d.length(), 0.1)
	var a := maxf(9.6, l * 0.52)
	var b := maxf(11.8, l * 0.54)
	var x := (l * l + a * a - b * b) / (2.0 * l)
	var bend := sqrt(maxf(a * a - x * x, 0.0))
	var dir := d / l
	var side := (out - dir * out.dot(dir)).normalized()
	var knee := hip + dir * x + side * bend
	_bone(parts[0], hip, knee, side)
	_bone(parts[1], knee, foot, side)
	parts[2].global_transform = Transform3D(Basis.IDENTITY, foot - Vector3.UP * 0.8)

func _bone(m: MeshInstance3D, a: Vector3, b: Vector3, side: Vector3) -> void:
	var y := a - b
	var l := y.length()
	y /= l
	var z := side.cross(y).normalized()
	m.global_transform = Transform3D(Basis(y.cross(z), y * l, z), a)

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if at_far else null

func load_state(_value: Variant) -> void:
	at_far = true
	along = length()
	_place(0.0)
	for i in 4:
		_feet[i] = _ground(_wanted(i, 0.0))
