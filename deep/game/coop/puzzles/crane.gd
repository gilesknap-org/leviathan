class_name Crane extends CoopPiece
# An overhead crane. The lever is a dead man's handle: the stick drives the hook's trolley while it is held. At the end of
# the rails the trolley stops dead, and what hangs from it does not. The hook is an anchor ring: whoever hangs from it works
# their own length.

## How far the trolley travels: x to both sides, z from 0 to -run_.
@export var half_width := 6.0
@export var length := 18.0
@export var top := 9.0
@export var pace := 5.0

var ring: LineRing
var at := Vector2.ZERO
var speed := Vector2.ZERO
var _trolley: Node3D
var _beam: Node3D
var _levers: Array[String] = []
var _sound: Node
var _shown := Vector2.ZERO

func _ready() -> void:
	super()
	_beam = Build.joint(self, "Beam", Vector3(0, top, 0))
	Build.part(_beam, Build.block(Vector3(half_width * 2 + 2, 0.5, 0.4)), Build.paint("a8641c", 0.4, 0.6), Vector3(0, 0.6, 0))
	for x: float in [-1.0, 1.0]:
		Build.part(self, Build.block(Vector3(0.25, 0.35, length + 2)), Build.paint("4a5055", 0.7, 0.5), Vector3(x * (half_width + 0.8), top + 0.25, -length * 0.5))
		Build.part(self, Build.block(Vector3(0.6, 0.8, 0.3)), Build.paint("a03224", 0.3, 0.6), Vector3(x * (half_width + 0.8), top + 0.5, -length - 0.4))
	_trolley = Build.joint(self, "Trolley", Vector3(0, top, 0))
	_trolley.add_to_group(&"coop_moving")
	_trolley.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	Build.part(_trolley, Build.block(Vector3(0.9, 0.35, 0.9)), Build.paint("3d4448", 0.7, 0.5), Vector3(0, 0.3, 0))
	Build.part(_trolley, Build.block(Vector3(0.12, 0.24, 0.05)), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 0.05, 0.045))
	ring = CoopKit.ring(_trolley, "Wheel", "anchor", Vector3(0, -0.25, 0))

## A cab with the lever, the call button beside it, facing -Z.
func add_cab(id: String, place: Vector3, turn := 0.0) -> Handle:
	var stand := Build.joint(self, "Cab" + id, place, Vector3(0, turn, 0))
	Build.part(stand, Build.block(Vector3(0.7, 1.0, 0.4)), Build.paint("3d4448", 0.6, 0.5), Vector3(0, 0.5, 0))
	var lever := Handle.new()
	lever.name = "Lever" + id
	lever.verb = "to steer the hook"
	lever.drives = true
	lever.position = Vector3(0, 1.12, 0.1)
	Build.part(lever, Build.tube(0.02, 0.03, 0.3), Build.paint("e39a3b", 0.4, 0.5))
	stand.add_child(lever)
	var call_ := Interactable.new()
	call_.name = "Call"
	call_.verb = "Call the hook here"
	call_.position = Vector3(0.9, 1.1, 0.1)
	Build.part(call_, Build.ball(Vector3.ONE * 0.14), Build.paint("cfe6ff", 0.0, 0.4, 1.0))
	Build.part(stand, Build.tube(0.03, 0.03, 1.06), Build.paint("4a5055", 0.7, 0.5), Vector3(0.9, 0.53, 0.1))
	stand.add_child(call_)
	call_.used.connect(func(_p: Player) -> void: ask(&"call", 0, Vector2(place.x, place.z - 3.0)))
	_levers.append(String(lever.name))
	return lever

var _called := Vector2.INF

func state() -> Variant:
	return [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(speed.x, 0.01), snappedf(speed.y, 0.01)]

func take(value: Variant, now: bool) -> void:
	at = Vector2(value[0], value[1])
	speed = Vector2(value[2], value[3]) if not now else Vector2.ZERO
	if now:
		_shown = at

func act(action: StringName, _slot: int, arg: Variant) -> void:
	if action == &"call" and arg is Vector2 and arg.is_finite():
		_called = Vector2(clampf(arg.x, -half_width, half_width), clampf(arg.y, -length, 0.0))

func run(delta: float) -> void:
	var want := Vector2.ZERO
	for lever in _levers:
		if hands(lever):
			want = stick_of(lever) * pace
			if want:
				_called = Vector2.INF
	if _called != Vector2.INF:
		want = (_called - at).limit_length(1.0) * pace
		if at.distance_to(_called) < 0.05:
			_called = Vector2.INF
	speed = speed.move_toward(want, (5.0 if want else 8.0) * delta)
	at += speed * delta
	var held := Vector2(clampf(at.x, -half_width, half_width), clampf(at.y, -length, 0.0))
	if held != at:
		if speed.length() > 1.5:
			Sfx.play(&"lift_stop", _trolley.global_position, 2.0, 0.8)
			Fx.burst(&"sparks", _trolley.global_position, Vector3.UP, 0.8)
		if held.x != at.x:
			speed.x = 0.0
		if held.y != at.y:
			speed.y = 0.0
		at = held

func follow(delta: float) -> void:
	_shown = at if Coop.host else _shown.lerp(at + speed * 0.05, 1.0 - exp(-16.0 * delta))
	if Coop.host:
		_trolley.position = Vector3(_shown.x, top, _shown.y)
	_beam.position.z = _trolley.position.z
	var moving := speed.length() > 0.2
	if moving and not is_instance_valid(_sound):
		_sound = Sfx.loop(&"lift_loop", _trolley)
	elif not moving and is_instance_valid(_sound):
		_sound.queue_free()
		_sound = null
