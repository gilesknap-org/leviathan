class_name Mover extends CoopPiece
# A slab that goes from here to there: a drawbridge, a gate, a hatch. Set `wanted` on the host. It never closes on anyone.

signal arrived(open: bool)

@export var size := Vector3(3, 3, 0.2)
@export var travel := Vector3(0, 3, 0)
@export var seconds := 1.2
@export var close_seconds := 0.0
@export var colour := "6a5a3c"
## Remembered in a save.
@export var keeps := true

var wanted := false
var t := 0.0
var body := AnimatableBody3D.new()
var _shown := 0.0
var _sound: Node

func _ready() -> void:
	super()
	body.name = "Body"
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	body.sync_to_physics = false
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	Build.part(body, Build.block(size, 0.02), Build.paint(colour, 0.6, 0.55))
	if Coop.host:
		_place()

func open(on := true) -> void:
	if Coop.host:
		wanted = on

func is_open() -> bool:
	return t >= 1.0

func state() -> Variant:
	return [wanted, snappedf(t, 0.01)]

func save_state() -> Variant:
	return state() if keeps and wanted else null

func take(value: Variant, now: bool) -> void:
	wanted = value[0]
	t = value[1]
	if now:
		t = 1.0 if wanted else 0.0
		_shown = t
		# follow() only moves it when something changes
		if Coop.host:
			_place()

func run(delta: float) -> void:
	var goal := 1.0 if wanted else 0.0
	if t == goal or not wanted and in_the_way():
		return
	t = move_toward(t, goal, delta / maxf(seconds if wanted or close_seconds <= 0.0 else close_seconds, 0.01))
	if t == goal:
		arrived.emit(wanted)

## Anyone standing where it shuts.
func in_the_way() -> bool:
	for p in Pair.players():
		var at := to_local(p.global_position + Vector3.UP * 0.9).abs() - size * 0.5
		if at.x < 0.45 and at.y < 0.9 and at.z < 0.45:
			return true
	return false

func follow(delta: float) -> void:
	var was := _shown
	_shown = t if Coop.host else move_toward(_shown, t, delta * 1.6 / maxf(seconds, 0.01))
	if _shown == was:
		if is_instance_valid(_sound):
			_sound.queue_free()
			Sfx.play(&"lift_stop", body.global_position, -6.0)
		_sound = null
		return
	if not is_instance_valid(_sound):
		_sound = Sfx.loop(&"lift_loop", body)
	if Coop.host:
		_place()

func _place() -> void:
	body.position = travel * smoothstep(0.0, 1.0, _shown)
