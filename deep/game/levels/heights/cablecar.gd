class_name HeightsCableCar extends Node3D
# The cable car: once it admits somebody they step in, and it leaves. In the Heights it hangs with its gate shut and admits nobody;
# one boards it at the Kettle.

signal leaving

@export var travel := Vector3(0, 2.6, -46)
@export var speed := 4.2

var open := false
var away := false
var _car := HeightsParts.body(&"wood")
var _gate: Node3D
var _gate_shape: CollisionShape3D
var _pad := TriggerVolume.new()
var _t := 0.0

func _ready() -> void:
	_car.name = "Car"
	add_child(_car)
	_car.add_child(HeightsParts.part(self, "cablecar"))
	HeightsParts.block(_car, Vector3(3.4, 0.2, 4.0), Vector3(0, -0.1, 0))
	HeightsParts.block(_car, Vector3(3.6, 0.2, 4.2), Vector3(0, 2.8, 0))
	HeightsParts.block(_car, Vector3(3.4, 2.7, 0.12), Vector3(0, 1.35, -2.0))
	for x: float in [-1.7, 1.7]:
		HeightsParts.block(_car, Vector3(0.12, 2.7, 4.0), Vector3(x, 1.35, 0))
		HeightsParts.block(_car, Vector3(0.6, 2.7, 0.12), Vector3(x * 0.82, 1.35, 2.0))
	_gate = HeightsParts.part(self, "cargate")
	_gate.position = Vector3(0, 0, 2.0)
	_car.add_child(_gate)
	_gate_shape = HeightsParts.block(_car, Vector3(2.2, 2.6, 0.12), Vector3(0, 1.3, 2.0))
	_pad.size = Vector3(2.4, 2.0, 2.2)
	_pad.position = Vector3(0, 1.1, -0.4)
	_car.add_child(_pad)
	if Game.level is Level:
		(Game.level as Level).way_out(_pad, _go)
	else:
		_pad.player_entered.connect(func(_p: Player) -> void: _go())

func admit() -> void:
	if open:
		return
	open = true
	_gate_shape.disabled = true
	Sfx.play(&"door_open", global_position)
	create_tween().tween_property(_gate, "position:x", 2.0, 0.9)
	HeightsParts.chirp(self, "bell")

func _go() -> void:
	if open and not away:
		Coop.tell(self, &"gone")

## On both machines: the gate shuts behind whoever is in it.
func coop_told(_what: StringName, _value: Variant) -> void:
	away = true
	_gate_shape.set_deferred(&"disabled", false)
	create_tween().tween_property(_gate, "position:x", 0.0, 0.6)
	await get_tree().create_timer(0.9, false).timeout
	HeightsParts.chirp(self, "bell")
	Sfx.loop(&"cable_car", _car)
	leaving.emit()

func _physics_process(delta: float) -> void:
	# The other machine has it from the host.
	if Coop.guest or not away or not _gate_shape or _gate_shape.disabled:
		return
	_t = minf(_t + delta * speed / travel.length() * minf(0.15 + _t * 9.0, 1.0), 1.0)
	_car.position = travel * _t
	_car.rotation.z = sin(_t * 26.0) * 0.012
