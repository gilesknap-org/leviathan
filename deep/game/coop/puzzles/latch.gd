class_name Latch extends CoopPiece
# A lever that stays thrown. `thrown` fires on every machine.

signal thrown

@export var verb := "to flip the latch"
@export var hold_time := 0.4
@export var extra_reach := 0.4

var on := false
var use := Interactable.new()
var _arm: Node3D
var _lamp: StandardMaterial3D

func _ready() -> void:
	super()
	use.name = "Use"
	use.verb = verb
	use.hold_time = hold_time
	use.extra_reach = extra_reach
	use.position.z = 0.15
	use.used.connect(func(p: Player) -> void: ask(&"throw", Pair.slot_of(p)))
	add_child(use)
	Build.part(self, Build.block(Vector3(0.3, 0.5, 0.16), 0.02), Build.paint("3d4448", 0.7, 0.5), Vector3(0, 0, -0.02))
	Build.part(self, Build.block(Vector3(0.03, 0.1, 0.03)), Build.paint("3d4448", 0.7, 0.5), Vector3(0, 0.27, 0.04))
	_arm = Build.joint(self, "Arm", Vector3(0, 0, 0.08), Vector3(50, 0, 0))
	Build.part(_arm, Build.tube(0.02, 0.02, 0.34), Build.paint("8f9599", 1.0, 0.3), Vector3(0, 0.15, 0))
	Build.part(_arm, Build.ball(Vector3.ONE * 0.09, 10), Build.paint("a03224", 0.0, 0.5), Vector3(0, 0.32, 0))
	_lamp = Build.paint("cfe6ff", 0.0, 0.3, 3.0).duplicate()
	Build.part(self, Build.ball(Vector3.ONE * 0.07, 8), _lamp, Vector3(0, 0.32, 0.04))

func state() -> Variant:
	return on

func save_state() -> Variant:
	return true if on else null

func act(_action: StringName, _slot: int, _arg: Variant) -> void:
	take(true, false)

func take(value: Variant, now: bool) -> void:
	if value == on:
		return
	on = value
	if on:
		if not now:
			Sfx.play(&"switch", global_position)
			feel(0.2, 0.6, 0.12)
		thrown.emit()

func follow(delta: float) -> void:
	use.enabled = not on
	_arm.rotation.x = lerp_angle(_arm.rotation.x, deg_to_rad(130.0 if on else 50.0), 1.0 - exp(-12.0 * delta))
	_lamp.emission_energy_multiplier = 0.2 if on else 3.0
