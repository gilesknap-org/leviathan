extends Pilot
# Steers the player of the other process: everything a Pilot is told is sent across and done there.

class Told extends Node:
	var hanging := false
	var braced := false
	var target: Node
	var refused: Node
	var slot := 1
	var note := ""

var rig: Node
var told := Told.new()
var fork := Told.new()
var done_id := 0
var _use_id := 0
var _use_path := ""
var _grip_path := ""

func line_tool() -> Node:
	return told

func fork_tool() -> Node:
	return fork

func _physics_process(_delta: float) -> void:
	if _tap:
		Coop.tell(rig, &"tap", _tap.keys())
		_tap = {}
	if Engine.get_physics_frames() % 2 == 0:
		# INF is not plain data; "nowhere" goes as null.
		Coop.tell(rig, &"steer", [goal if goal != Vector3.INF else null, look if look != Vector3.INF else null, lean, stick, run_to,
			_hold.keys(), _use_id if _use_path else 0, _use_path, _grip_path], true)

func hold(action: StringName, on := true) -> void:
	if on:
		_hold[action] = true
	else:
		_hold.erase(action)

func use(thing: Interactable) -> void:
	used[CoopWorld.path_of(thing)] = used.get(CoopWorld.path_of(thing), 0) + 1
	_use_id += 1
	_use_path = CoopWorld.path_of(thing)
	look = thing.use_point()

func using() -> bool:
	if done_id >= _use_id:
		_use_path = ""
	return _use_path != ""

func grip(handle: Handle) -> void:
	used[CoopWorld.path_of(handle)] = used.get(CoopWorld.path_of(handle), 0) + 1
	look = handle.use_point()
	_grip_path = CoopWorld.path_of(handle)

func let_go() -> void:
	super()
	_grip_path = ""

func rest() -> void:
	super()
	_use_path = ""
	_grip_path = ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		told.free()
		fork.free()
