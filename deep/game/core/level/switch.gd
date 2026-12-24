class_name Switch extends Interactable
# Sets a flag, opens doors and calls anything connected to `switched`.

signal switched(on: bool)

@export var flag := &""
@export var doors: Array[Door] = []
## Can be thrown back again.
@export var two_way := false
@export var objective := ""
@export var direct := &""
@export var sound := &"switch"

var is_on := false
var _lever: Node3D
var _lamp: StandardMaterial3D

func _ready() -> void:
	super()
	add_to_group(&"persistent")
	if verb == "Use":
		verb = "Throw switch"
	_lever = get_node_or_null("Lever")
	if get_children().filter(func(n: Node) -> bool: return n is VisualInstance3D or n.name == "Lever").is_empty():
		Build.part(self, Build.block(Vector3(0.28, 0.42, 0.12), 0.02), Build.paint("4a5055", 0.7, 0.5))
		_lever = Build.joint(self, "Lever", Vector3(0, -0.04, 0.07), Vector3(-50, 0, 0))
		Build.part(_lever, Build.tube(0.014, 0.014, 0.2), Build.paint("8f9599", 1.0, 0.3), Vector3(0, 0.1, 0))
		Build.part(_lever, Build.ball(Vector3.ONE * 0.055, 10), Build.paint("a03224", 0.0, 0.5), Vector3(0, 0.2, 0))
		_lamp = Build.paint("ff5030", 0.0, 0.3, 3.0).duplicate()
		Build.part(self, Build.ball(Vector3.ONE * 0.04, 8), _lamp, Vector3(0.08, 0.15, 0.06))

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return true if is_on else null

func load_state(_value: Variant) -> void:
	is_on = true
	spent = true
	_show(true)

func can_use(player: Player) -> bool:
	return (two_way or not is_on) and super(player)

func _use(_player: Player) -> void:
	throw(not is_on)

func throw(on: bool) -> void:
	is_on = on
	Sfx.play(sound, global_position)
	Settings.rumble(0.2, 0.6, 0.12)
	_show(false)
	if flag:
		Game.set_flag(flag, on)
	for door in doors:
		if door:
			door.open() if on else door.close()
	if objective and on:
		Game.set_objective(objective)
	if direct and on:
		Story.direct(direct)
	switched.emit(on)

func _show(now: bool) -> void:
	if _lever:
		var tilt := deg_to_rad(50.0 if is_on else -50.0)
		if now:
			_lever.rotation.x = tilt
		else:
			create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_lever, "rotation:x", tilt, 0.25)
	if _lamp:
		_lamp.albedo_color = Color("9be04a") if is_on else Color("ff5030")
		_lamp.emission = _lamp.albedo_color
