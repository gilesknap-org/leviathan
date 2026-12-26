class_name EngineBore extends Node3D
# The drill string. The node sits where it enters her with +Y up the bore; the level's own mesh, or bore.glb, hangs from it.

## Metres up the bore from where it enters her.
const CLAMP := 2.35

@export var spin := 0.7

var turning := true
var _pace := 0.0
var _body: Node3D
## The clamp one pulls on. It goes with the string but does not turn with it.
var _bar: Node3D
var _hum: Node

func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_bar = Node3D.new()
	add_child(_bar)
	if ResourceLoader.exists("res://models/setpieces/bore.glb"):
		_real()
		for id: String in ["Bore", "PullBar"]:
			(Game.level.find_child(id, true, false) as Node3D).hide()
	else:
		(Game.level.find_child("Bore", true, false) as Node3D).reparent.call_deferred(_body, true)
		(Game.level.find_child("PullBar", true, false) as Node3D).reparent.call_deferred(_bar, true)
	_hum = Sfx.loop(&"foreman_saw", self, -14.0)

## The modelled drill lies along +Z with its tip at the origin and its clamp 7.25 m up; here +Y goes up the bore and the clamp is where
## the player pulls. This level has an engine house of its own.
func _real() -> void:
	var it := (load("res://models/setpieces/bore.glb") as PackedScene).instantiate() as Node3D
	_body.add_child(it)
	it.rotation.x = -PI / 2.0
	it.position.y = CLAMP - 7.25
	for id: String in ["rig_head", "lamp_rig", "control_desk"]:
		var part := it.find_child(id, true, false) as Node3D
		if part:
			part.hide()
	var clamp_ := it.find_child("collar", true, false) as Node3D
	if clamp_:
		clamp_.reparent.call_deferred(_bar, true)
	for id: String in ["drill_string", "final_section", "bit"]:
		EngineStill.stand_in(it.find_child(id, true, false), _bar)

func slide(metres: float) -> void:
	_at(metres)

## All the way out, with nothing holding it.
func fly() -> void:
	var t := create_tween()
	t.tween_method(_at, _body.position.y, 12.5, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		Sfx.play(&"blast_door", global_position, 4.0, 0.6)
		Fx.shake(0.8))
	t.tween_method(_at, 12.5, 11.6, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _at(metres: float) -> void:
	_body.position.y = metres
	_bar.position.y = metres

func gone() -> void:
	slide(11.6)
	still()

func still() -> void:
	turning = false
	if is_instance_valid(_hum):
		_hum.queue_free()

func _process(delta: float) -> void:
	_pace = move_toward(_pace, spin if turning else 0.0, delta * 0.35)
	_body.rotate_y(_pace * delta)
