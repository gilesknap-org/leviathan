class_name EngineStamps extends Node3D
# Four ore stamps over the only way through the separator. A lever lets them run for a while, on anyone.

const HEADS := 4
const RAISED := 3.4

@export var run_for := 11.0
@export var size := Vector3(5.6, 2.4, 5.4)

var _left := 0.0
var _heads: Array[Node3D] = []
var _was: Array[bool] = [false, false, false, false]
var _hazard: HazardVolume
var _clock := 0.0
var _noise: Node

func _ready() -> void:
	_hazard = HazardVolume.new()
	_hazard.size = size
	_hazard.damage = 210.0
	_hazard.active = false
	_hazard.position.y = size.y * 0.5 + 0.1
	add_child(_hazard)
	var steel := Build.paint("5b5f60", 0.85, 0.42)
	var worn := Build.paint("a8a49a", 0.95, 0.25)
	for i in HEADS:
		var head := Node3D.new()
		head.position = Vector3((i - 1.5) * 1.38, RAISED, 0)
		add_child(head)
		Build.part(head, Build.block(Vector3(1.2, 0.9, 5.0), 0.04), steel, Vector3(0, 0.45, 0))
		Build.part(head, Build.block(Vector3(1.24, 0.14, 5.04), 0.03), worn, Vector3(0, 0.05, 0))
		for z: float in [-1.6, 1.6]:
			Build.part(head, Build.tube(0.11, 0.11, 4.6, 12), worn, Vector3(0, 3.0, z))
		_heads.append(head)

## With two, on both machines; the noise and the harm are the host's.
func run() -> void:
	Coop.tell(self, &"run")

func coop_told(_what: StringName, _value: Variant) -> void:
	_left = run_for
	if Coop.guest:
		return
	Sfx.play(&"foreman_alert", global_position, -2.0, 1.4)

func _physics_process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	var on := _left > 0.0
	_hazard.active = on
	if on:
		_clock += delta
	for i in HEADS:
		var phase := fmod(_clock * 1.15 + [0.0, 0.5, 0.25, 0.75][i], 1.0)
		var lift := smoothstep(0.0, 0.72, phase) - smoothstep(0.80, 0.90, phase)
		var goal := RAISED if not on else 0.12 + lift * (RAISED - 0.12)
		_heads[i].position.y = goal if on else move_toward(_heads[i].position.y, goal, delta * 2.0)
		var down := on and phase > 0.90
		if down and not _was[i] and not Coop.guest:
			Sfx.play(&"foreman_step", _heads[i].global_position, 2.0, 0.85)
			Fx.shake(0.22, global_position, 18.0)
			Fx.rumble_at(global_position, 0.2, 0.6, 0.1, 14.0)
			Fx.burst(&"dust", _heads[i].global_position - Vector3(0, 0.1, 2.2), Vector3.UP, 0.8)
		_was[i] = down
