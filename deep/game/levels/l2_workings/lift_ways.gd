class_name LiftWays extends Node3D
# The gantry lift's way back up: an Up control on board, across the deck from the lever that takes it down, and a call at the yard
# and on the lift floor. Two ride together; a call brings the lift as it is, so nobody is ever left at the wrong end. Nothing here
# answers while the lift runs or the Foreman is fought.

const UP := "Take the lift up"
const CALL := "Call the lift"
## Where somebody stands who has just left the lift, at either stop.
const LANDING := Vector3(0, 0, 4.6)

var up: Interactable
## At the yard, and at the lift floor.
var calls: Array[Interactable] = []

var _lift: WorkingsLift
var _fight: EncounterZone
var _aboard: Callable
## Called from outside: it may leave without anybody.
var _called := false
var _came_up := false

func setup(lift: WorkingsLift, fight: EncounterZone, aboard: Callable) -> void:
	name = "LiftWays"
	_lift = lift
	_fight = fight
	_aboard = aboard
	up = _control(lift, "LiftUp", UP, Vector3(-2.4, 1.0, 0.5))
	up.used.connect(_on_up)
	var grey: Material = load("res://world/materials/paint_grey.tres")
	# Its stand is the twin of the lever's, and each has an arrow on the side towards the middle
	Build.part(lift, Build.block(Vector3(0.4, 1.15, 0.5), 0.03), grey, Vector3(-2.4, 0.575, 0.95))
	_arrow(lift, Vector3(-2.19, 0.85, 0.95), 0.0)
	_arrow(lift, Vector3(2.19, 0.85, 0.95), 180.0)
	# On the bridge's rail in the yard, and on a leg of the gantry below
	for i in 2:
		var at := Vector3(1.16, 1.12, 4.4) if i == 0 else Vector3(3.3, WorkingsLift.STOPS[1] + 1.25, 3.55)
		var post := _control(self, "LiftCall%d" % i, CALL, at)
		var turn := -90.0 if i == 0 else 0.0
		var box := Build.joint(post, "Box", Vector3.ZERO, Vector3(0, turn, 0))
		Build.part(box, Build.block(Vector3(0.24, 0.34, 0.12), 0.015), Build.paint("b98a25", 0.3, 0.6))
		Build.part(box, Build.block(Vector3(0.1, 0.26, 0.15), 0.01), grey, Vector3(0, 0, -0.125))        # its bracket
		Build.part(box, Build.tube(0.055, 0.055, 0.05), Build.paint("a03224", 0.2, 0.5, 0.5), Vector3(0, -0.04, 0.075), Vector3(90, 0, 0))
		post.used.connect(_on_call.bind(i))
		calls.append(post)
	lift.arrived.connect(func(_stop: int) -> void: _called = false)

func _control(parent: Node3D, id: String, verb: String, at: Vector3) -> Interactable:
	var out := Interactable.new()
	out.name = id
	out.verb = verb
	out.extra_reach = 0.4
	out.enabled = false
	out.position = at
	parent.add_child(out)
	return out

func _arrow(on: Node3D, at: Vector3, turn: float) -> void:
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.24, 0.24, 0.02)
	Build.part(on, mesh, Build.paint("f0c040", 0.0, 0.6, 0.6), at, Vector3(0, 90, turn))

func _physics_process(_delta: float) -> void:
	if not _lift:
		return
	up.verb = UP if _aboard.call() else Coop.wait_for_them()
	# The guest is told by the host which of them answer
	if Coop.guest:
		return
	var free := not _lift.moving and not _fight.running and not Story.in_cutscene
	up.enabled = free and _lift.stop == 1
	calls[0].enabled = up.enabled
	calls[1].enabled = free and _lift.stop == 0
	if _lift.moving and not _called:
		_turn_back()

## Somebody stepped off as it left.
func _turn_back() -> void:
	var y := _lift.position.y
	var floor_y := WorkingsLift.STOPS[1]
	if _lift.stop == 1 and y > -3.0 and _left_out(func(at: float) -> bool: return at > -1.0):
		_lift.recall(0)
	elif _lift.stop == 0 and y < floor_y + 3.0 and _left_out(func(at: float) -> bool: return at < floor_y + 2.0):
		_lift.recall(1)

func _left_out(near: Callable) -> bool:
	return Coop.players().any(func(p: Player) -> bool: return near.call(p.global_position.y) and not _lift.carries(p))

func _on_up(_player: Player) -> void:
	if not _aboard.call():
		Sfx.play(&"ui_deny", up.use_point())
		return
	_go(0)

func _on_call(_player: Player, stop: int) -> void:
	Sfx.play(&"switch", calls[stop].global_position)
	_called = true
	_go(stop)

func _go(stop: int) -> void:
	_came_up = stop == 0
	_lift.go(stop)

## Whether it has come up from below, and not back to somebody who missed it. Asked once.
func came_up() -> bool:
	var was := _came_up
	_came_up = false
	return was
