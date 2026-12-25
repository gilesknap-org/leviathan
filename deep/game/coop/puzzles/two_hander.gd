class_name TwoHander extends CoopPiece
# The door at the end of a stretch: two handles, too far apart for one, both heaved together. Stays open.
# With no partner in the game at all, one is enough.

signal opened

@export var width := 4.4
@export var height := 3.0
@export var heave := 1.1

var is_open := false
var strain := 0.0
## How long somebody here has been pulling on their own.
var _alone := 0.0
var _slide := 0.0
var _leaves: Array[AnimatableBody3D] = []
var handles: Array[Handle] = []

func _ready() -> void:
	super()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leaf := AnimatableBody3D.new()
		leaf.sync_to_physics = false
		leaf.collision_layer = Layers.WORLD
		leaf.collision_mask = 0
		leaf.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width * 0.5, height, 0.3)
		shape.shape = box
		leaf.add_child(shape)
		leaf.position = Vector3(side * width * 0.25, height * 0.5, 0)
		Build.part(leaf, Build.block(box.size, 0.04), Build.paint("5b4630", 0.5, 0.6))
		add_child(leaf)
		_leaves.append(leaf)
		var h := Handle.new()
		h.name = "Handle%d" % i
		h.verb = "to pull this handle"
		h.position = Vector3(side * (width * 0.5 + 0.35), 1.15, 0.4)
		Build.part(h, Build.tube(0.035, 0.035, 0.8), Build.paint("e39a3b", 0.5, 0.5))
		for y: float in [-0.3, 0.3]:
			Build.part(h, Build.tube(0.025, 0.025, 0.22), Build.paint("4a5055", 0.7, 0.5), Vector3(0, y, -0.11), Vector3(90, 0, 0))
		add_child(h)
		handles.append(h)

func state() -> Variant:
	return [is_open, snappedf(strain, 0.02)]

func save_state() -> Variant:
	return [true, 1.0] if is_open else null

func take(value: Variant, now: bool) -> void:
	strain = value[1]
	if value[0] and not is_open:
		_swing(now)

func _swing(now: bool) -> void:
	is_open = true
	if now:
		_slide = 1.0
		_place()
	else:
		Sfx.play(&"blast_door", global_position)
		feel(0.5, 0.8, 0.3)
	opened.emit()

func run(delta: float) -> void:
	if is_open:
		return
	var a := hands("Handle0")
	var b := hands("Handle1")
	var needed := 2 if Pair.players().size() > 1 else 1
	var both := mini(a, 1) + mini(b, 1) >= needed
	strain = clampf(strain + delta / heave * (1.0 if both else -2.0), 0.0, 1.0) if both or a + b == 0 \
		else move_toward(strain, 0.12, delta * 2.0)
	if strain >= 1.0:
		_swing(false)

func follow(delta: float) -> void:
	var mine := handles.any(func(h: Handle) -> bool: return is_instance_valid(h.holder))
	_alone = _alone + delta if mine and strain < 0.2 and not is_open and Pair.players().size() > 1 else 0.0
	for h in handles:
		h.enabled = not is_open
		h.waiting = "Pull one handle each" if _alone > 0.8 else ""
		if is_instance_valid(h.holder) and h.holder.controlled and not is_open:
			Settings.rumble(0.15 + strain * 0.5, strain * 0.3, 0.1)
	_slide = move_toward(_slide, 1.0 if is_open else 0.0, delta / 0.9)
	_place()

func _place() -> void:
	if Coop.guest:
		return
	var gap := 0.04 * strain + (width * 0.5 + 0.1) * smoothstep(0.0, 1.0, _slide)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_leaves[i].position.x = side * (width * 0.25 + gap)
