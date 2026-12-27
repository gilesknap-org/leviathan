class_name FeverClot extends AnimatableBody3D
# One raft of the vein ride. Moves in physics so that the player is carried.

const WIDE := 1.5

var canal: FeverCanal
var branch := "spring"
var along := 0.0
var side := 0.0
## Who stands on it. Two lean it together: one alone brings it half the way, and against each other it goes straight on.
var riders: Array[Player] = []
var orbit := -1.0
var _here := Vector3.ZERO
var _rest := 0.0
var _dip := 0.0
var _speed := 0.0
var _age := 0.0
var _rode := false
## Seconds it still waits for the second one.
var _patience := 12.0

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	sync_to_physics = false
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"flesh")

func _ready() -> void:
	add_to_group(&"nav_ignore")
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = 2.35
	disc.height = 0.8
	shape.shape = disc
	shape.position.y = 0.02
	add_child(shape)
	var m := MeshInstance3D.new()
	m.mesh = load("res://levels/l4_fever/props/clot.res")
	m.rotation.y = randf() * TAU
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	side = randf_range(-0.6, 0.6)
	var on := TriggerVolume.new()
	on.size = Vector3(4.2, 1.8, 4.2)
	on.position.y = 1.25
	add_child(on)
	on.name = "On"
	on.player_entered.connect(func(p: Player) -> void:
		riders.append(p)
		_dip = 0.16
		if not _rode:
			_rode = true
			canal.boarded.emit(self))
	on.player_left.connect(func(p: Player) -> void: riders.erase(p))
	_here = _goal()
	position = _here
	reset_physics_interpolation()

func _goal() -> Vector3:
	if orbit >= 0.0:
		return canal.basin + Vector3(cos(orbit), 0, sin(orbit)) * 5.6
	var here := canal.at(branch, along)
	return here[0] + here[1].cross(Vector3.UP) * side

func ridden() -> bool:
	return riders.any(func(p: Variant) -> bool: return is_instance_valid(p))

func riding() -> bool:
	return riders.any(func(p: Variant) -> bool: return is_instance_valid(p) and p.motor.on_ground)

## How far to the right of its middle they stand, on the whole.
func _lean(right: Vector3) -> float:
	var sum := 0.0
	var n := 0
	for p in riders:
		if is_instance_valid(p) and p.motor.on_ground:
			sum += (p.global_position - global_position).dot(right)
			n += 1
	return sum / maxi(n, 1)

## The other one is still on the dock, on their feet: it does not leave without them. Not for ever.
func _waits() -> bool:
	return riders.size() == 1 and _patience > 0.0 and Coop.together() and Coop.all_up() and Coop.players().any(func(p: Player) -> bool:
		return p not in riders and p.global_position.distance_to(global_position) < 16.0)

func _physics_process(delta: float) -> void:
	_age += delta
	var want: float = FeverCanal.SPEED[branch]
	if orbit >= 0.0:
		orbit += delta * 0.24
		want = 3.0
	else:
		_travel(delta, want)
	var goal := _goal()
	var steer := _here.lerp(goal, 1.0 - exp(-5.0 * delta))
	_here = _here + (steer - _here).limit_length(maxf(want, 3.0) * 1.7 * delta)
	_dip = lerpf(_dip, 0.05 if riding() else 0.0, 1.0 - exp(-3.0 * delta))
	var swell := sin(_age * 1.7 + get_index()) * 0.05 * (1.0 + 1.2 * float(branch == "rapids"))
	position = _here + Vector3(0, swell - _dip, 0)

func _travel(delta: float, want: float) -> void:
	if riding():
		var right := canal.at(branch, along)[1].cross(Vector3.UP)
		side += clampf(_lean(right) * 1.5, -1.7, 1.7) * delta
	side = clampf(side, -WIDE, WIDE)
	if branch == "spring" and _rest <= 0.0 and along > canal.dock_at - 2.0 and along < canal.dock_at + 0.6 and not riding():     # it takes 1.8 m to stop
		want = 0.0
		_rest -= delta
		if _rest < -7.0:                    # nobody came: drift on
			_rest = 6.0
	elif branch == "spring" and _rest <= 0.0 and along > canal.dock_at - 2.0 and along < canal.dock_at + 0.6 and _waits():
		want = 0.0
		_patience -= delta
	elif branch == "spring" and not riding() and _queue():
		want = 0.0
	elif branch == "lock" and canal.valve and not canal.valve.passable() and along > canal.valve_at - 5.5 and along < canal.valve_at - 1.0:
		want = 0.0
	elif branch == "lock" and canal.valve and ridden() and along > canal.valve_at - 1.0 and along < canal.valve_at + 4.0:
		canal.valve.hold_open()                  # it does not shut on somebody halfway through
	_rest = maxf(_rest - delta, 0.0) if _rest > 0.0 else _rest
	_speed = move_toward(_speed, want, (3.0 if want > _speed else 6.0) * delta)
	along += _speed * delta
	if along < canal.length(branch):
		return
	along -= canal.length(branch)
	var lean := side if absf(side) > 0.15 or ridden() else randf_range(-1, 1)
	var next := canal.choose(branch, lean)
	if next:
		branch = next
		side *= 0.4
		if ridden():
			canal.entered.emit(branch)
	else:
		orbit = atan2(_here.z - canal.basin.z, _here.x - canal.basin.x)
		orbit = fposmod(orbit, TAU)
		if _full():
			_restart()

## Another one waits at the dock, just ahead.
func _queue() -> bool:
	return canal.rafts.any(func(c: FeverClot) -> bool: return c != self and c.branch == "spring" and c.orbit < 0.0 and c._rest < 0.0 and c.along - along > 0.0 and c.along - along < 7.0)

func _full() -> bool:
	return canal.rafts.filter(func(c: FeverClot) -> bool: return c.orbit >= 0.0).size() > 3 and not ridden()

## Sinks here and comes up again at the spring.
func _restart() -> void:
	orbit = -1.0
	branch = "spring"
	along = 0.0
	side = randf_range(-0.6, 0.6)
	_rest = 0.0
	_rode = false
	_patience = 12.0
	_here = _goal()
	position = _here
	reset_physics_interpolation()

## Someone waits at the spring but every clot is in the basin: let the oldest go round again.
func recycle() -> void:
	if orbit >= 0.0 and not ridden():
		_restart()
