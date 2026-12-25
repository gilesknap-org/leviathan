class_name PowerSocket extends CoopPiece
# A place to plug a suit in. Whoever is plugged in stands still and sends current down the Line to the other end.
# Something lit by it asks powered(): see LiveShutter.

signal plugged(slot: int)
signal pulled

@export var live := true
## Follow a flag instead: live once it is set.
@export var live_flag := &""

## Slot of whoever is in it, or -1.
var user := -1
var _use := Plug.new(self)
var _lamp: StandardMaterial3D
var _needle: Node3D
var _was := -1

## Only whoever is plugged in is offered the way out.
class Plug extends Interactable:
	var socket: PowerSocket
	func _init(of: PowerSocket) -> void:
		socket = of
	func prompt(player: Player) -> String:
		if socket.user < 0:
			verb = "Plug in"
		elif socket.user == Pair.slot_of(player):
			verb = "Unplug"
		else:
			return "Socket in use"
		return super(player)
	func use(player: Player) -> void:
		if socket.user >= 0 and socket.user != Pair.slot_of(player):
			Sfx.play(&"ui_deny", use_point())
		else:
			super(player)

func _ready() -> void:
	super()
	add_to_group(&"power_socket")
	_use.name = "Use"
	_use.position.z = 0.12
	_use.used.connect(_on_used)
	add_child(_use)
	Build.part(self, Build.block(Vector3(0.4, 0.56, 0.22), 0.02), Build.paint("3d4448", 0.7, 0.5), Vector3(0, 0, -0.04))
	Build.part(self, Build.block(Vector3(0.03, 0.08, 0.03)), Build.paint("3d4448", 0.7, 0.5), Vector3(0, 0.29, 0.04))
	Build.part(self, Build.tube(0.09, 0.09, 0.08), Build.paint("171a1c", 0.4, 0.6), Vector3(0, -0.1, 0.08), Vector3(90, 0, 0))
	Build.part(self, Build.block(Vector3(0.28, 0.16, 0.02), 0.005), Build.paint("d9d3c2", 0.0, 0.7), Vector3(0, 0.15, 0.075))
	_needle = Build.joint(self, "Needle", Vector3(0, 0.09, 0.09))
	Build.part(_needle, Build.block(Vector3(0.008, 0.12, 0.008), 0.001), Build.paint("a03224"), Vector3(0, 0.06, 0))
	_lamp = Build.paint("5ab4ff", 0.0, 0.3, 2.5).duplicate()
	Build.part(self, Build.ball(Vector3.ONE * 0.06, 8), _lamp, Vector3(0, 0.33, 0.04))

static func find(tree: SceneTree, wanted: String) -> PowerSocket:
	for s: PowerSocket in tree.get_nodes_in_group(&"power_socket"):
		if s.save_key() == wanted:
			return s
	return null

func is_live() -> bool:
	return bool(Game.flag(live_flag)) if live_flag else live

func state() -> Variant:
	return user

func save_state() -> Variant:
	return null

func take(value: Variant, _now: bool) -> void:
	user = value

func act(action: StringName, slot: int, _arg: Variant) -> void:
	if action == &"plug":
		user = -1 if user == slot else (slot if user < 0 else user)
	elif action == &"pull" and user == slot:
		user = -1

func _on_used(player: Player) -> void:
	ask(&"plug", Pair.slot_of(player))

## The plug pulls out of whoever goes down or is carried off, by a checkpoint for one.
const CORD := 5.0

func run(_delta: float) -> void:
	if user < 0:
		return
	var who := Pair.by_slot(user)
	if not Pair.is_up(who) or who.global_position.distance_to(global_position) > CORD:
		user = -1

## For whoever is plugged in: jump, brace or use again lets go.
func follow(delta: float) -> void:
	var line := CoopLine.current
	if user != _was:
		_seat(_was, false)
		_seat(user, true)
		Sfx.play(&"switch", global_position)
		if user >= 0:
			plugged.emit(user)
		else:
			pulled.emit()
		_was = user
	if user >= 0:
		var who := Pair.by_slot(user)
		if who is Player and Pair.is_local(who) and who.motor.pressed(&"jump"):
			ask(&"pull", user)
	var flowing := user >= 0 and is_instance_valid(line) and line.energised() != ""
	var broken := user >= 0 and is_instance_valid(line) and line.tripped > 0.0
	var glow := 0.0 if not is_live() else (0.25 if broken else (4.0 if flowing else 1.4))
	_lamp.emission_energy_multiplier = glow
	_needle.rotation.z = lerp_angle(_needle.rotation.z, deg_to_rad(-45.0 if flowing else 55.0), 1.0 - exp(-7.0 * delta))

func _seat(slot: int, on: bool) -> void:
	var who := Pair.by_slot(slot) if slot >= 0 else null
	var tool := LineTool.of(who) if who else null
	if tool:
		tool.set_plug(save_key() if on else "")
