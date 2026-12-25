class_name Pilot extends Node
# Plays one ScriptedPlayer the way a person would: turns, walks, taps, holds. Runs before everything else in a tick.

var player: Player
var m: ScriptedPlayer.Motor
var goal := Vector3.INF
var near := 0.25
var look := Vector3.INF
var run_to := false
## Direction to push the stick, in the world. Used when there is no goal.
var lean := Vector3.ZERO
var stick := Vector2.ZERO
var _tap := {}
var _hold := {}
var _using: Interactable
var _use_time := 0.0

func setup(who: Player) -> void:
	player = who
	m = who.motor
	process_physics_priority = -20

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	m.fresh = _tap
	_tap = {}
	m.down = _hold.duplicate()
	m.down.merge(m.fresh)
	if run_to:
		m.down[&"sprint"] = true
	var to := goal - player.global_position if goal != Vector3.INF else Vector3.ZERO
	to.y = 0
	var wish := lean
	if goal != Vector3.INF:
		wish = to.limit_length(1.0) if to.length() > near else Vector3.ZERO
		if to.length() > 0.8:
			wish = to.normalized()
	if look != Vector3.INF:
		var d: Vector3 = look - player.view.aim_origin()
		player.view.set_facing(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	elif wish.length() > 0.2:
		player.view.set_facing(atan2(-wish.x, -wish.z))
	var local := Basis(Vector3.UP, player.view.yaw).inverse() * wish
	m.stick = (Vector2(local.x, local.z) + stick).limit_length(1.0)
	if is_instance_valid(_using):
		_use_time += delta
		var close: bool = player.view.aim_origin().distance_to(_using.use_point()) < PlayerInteract.REACH + _using.extra_reach
		if not close or not _using.can_use(player):
			_use_time = 0.0
		elif _use_time >= _using.hold_time:
			var what := _using
			_using = null
			player.interact._use(what)

## What this player's hands are doing: a LineTool and a ForkTool, or what the other process says of them.
func line_tool() -> Node:
	return player.get_node(^"LineTool")

func fork_tool() -> Node:
	return player.get_node(^"ForkTool")

func tap(action: StringName) -> void:
	_tap[action] = true

func hold(action: StringName, on := true) -> void:
	if on:
		if not _hold.has(action):
			_tap[action] = true
		_hold[action] = true
	else:
		_hold.erase(action)

func use(thing: Interactable) -> void:
	_using = thing
	_use_time = 0.0
	look = thing.use_point()

func grip(handle: Handle) -> void:
	look = handle.use_point()
	hold(&"interact")
	m.down[&"interact"] = true
	handle.grab(player)

func let_go() -> void:
	hold(&"interact", false)

func using() -> bool:
	return is_instance_valid(_using)

func there() -> bool:
	return goal != Vector3.INF and Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length() <= near + 0.1

func rest() -> void:
	goal = Vector3.INF
	look = Vector3.INF
	lean = Vector3.ZERO
	stick = Vector2.ZERO
	run_to = false
	_hold.clear()
	_using = null
