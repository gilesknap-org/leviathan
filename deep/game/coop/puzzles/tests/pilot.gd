class_name Pilot extends Node
# Plays one player the way a person would: turns, walks, taps, holds. Runs before everything else in a tick.
# A ScriptedPlayer, one of two on this machine, is given its stick and buttons. Any other player is the real one, and for
# it the real controls are pressed. Either way a thing is used only while the game itself offers it from where they stand.

var player: Player
## Null for a player who listens to the real controls.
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
## An Interactable, or a Ladder, which is used like one.
var _using: Node3D
var _use_time := 0.0
var _gripping: Handle
var _keys := {}
## Ticks spent low with nothing to be low for.
var _idle_low := 0
## KEYS=1 in the environment: a keyboard's four keys, all or nothing, in place of a stick.
static var keyboard := OS.has_environment("KEYS")
## Everything any Pilot has set out to use: path -> how often.
static var used := {}

func setup(who: Player) -> void:
	player = who
	m = who.motor as ScriptedPlayer.Motor
	process_physics_priority = -20
	# A tap goes low, another up again.
	Settings.put(&"toggle_crouch", true)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_stand_up()
	var fresh := _tap
	_tap = {}
	var down := _hold.duplicate()
	down.merge(fresh)
	if run_to:
		down[&"sprint"] = true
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
	var push := (Vector2(local.x, local.z) + stick).limit_length(1.0)
	if keyboard:
		var least := maxf(0.38 * push.length(), 0.1)
		push = Vector2(signf(push.x) if absf(push.x) > least else 0.0, signf(push.y) if absf(push.y) > least else 0.0).limit_length(1.0)
	if is_instance_valid(_gripping) and (_gripping.holder == player or offered(_gripping)):
		down[&"interact"] = true
	if is_instance_valid(_using):
		_work(delta, down)
	if m:
		m.fresh = fresh
		m.down = down
		m.stick = push
		if is_instance_valid(_gripping) and _gripping.holder == null and offered(_gripping):
			_gripping.grab(player)
	else:
		_press(down, fresh, push)

## Nobody stays crouched once there is no bracing to do, whoever let go of the Line.
func _stand_up() -> void:
	var tool := LineTool.of(player)
	var idle := tool != null and player.motor._crouch_held and not tool.braced and not tool.hanging and player.is_on_floor()
	_idle_low = _idle_low + 1 if idle else 0
	if _idle_low > 5:
		_idle_low = 0
		tap(&"crouch")

## Whether the game shows this player the prompt for `thing` and would give it to them now.
func offered(thing: Node3D) -> bool:
	if m:
		return player.interact._look() == thing and "{interact}" in thing.prompt(player)
	return player.interact.target == thing and player.interact.busy()

func _work(delta: float, down: Dictionary) -> void:
	if not offered(_using):
		_use_time = 0.0
		return
	if m:
		_use_time += delta
		if _use_time >= _using.hold_time:
			var what := _using
			_using = null
			player.interact._use(what)
	elif _keys.has(&"interact") and not player.interact._armed:
		# It has been done, and the button is let go.
		_using = null
	else:
		down[&"interact"] = true

## The real controls, as a gamepad's stick and any buttons.
func _press(down: Dictionary, fresh: Dictionary, push: Vector2) -> void:
	# PlayerMotor's dead zone, taken back out.
	var raw := push.normalized() * lerpf(0.18, 1.0, push.length()) if push.length() > 0.01 else Vector2.ZERO
	for one: Array in [[&"move_left", -raw.x], [&"move_right", raw.x], [&"move_forward", -raw.y], [&"move_back", raw.y]]:
		if one[1] > 0.0:
			Input.action_press(one[0], one[1])
		else:
			Input.action_release(one[0])
	for id: StringName in _keys:
		if fresh.has(id) or not down.has(id):
			Input.action_release(id)
	for id: StringName in down:
		if fresh.has(id) or not _keys.has(id):
			Input.action_press(id)
	_keys = down

func _exit_tree() -> void:
	if not m and is_instance_valid(player):
		_press({}, {}, Vector2.ZERO)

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

func use(thing: Node3D) -> void:
	used[CoopWorld.path_of(thing)] = used.get(CoopWorld.path_of(thing), 0) + 1
	_using = thing
	_use_time = 0.0
	look = thing.use_point()

func grip(handle: Handle) -> void:
	used[CoopWorld.path_of(handle)] = used.get(CoopWorld.path_of(handle), 0) + 1
	look = handle.use_point()
	_gripping = handle

func let_go() -> void:
	_gripping = null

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
	if is_instance_valid(_using) or is_instance_valid(_gripping) and _gripping.holder != player:
		var wanted: Node = _using if is_instance_valid(_using) else _gripping
		if wanted.can_use(player):
			var seen := player.interact._look()
			print("      %s was not offered %s, but %s" % [player.name, wanted.get_path(), seen.get_path() if seen else "nothing"])
	_gripping = null
	_using = null
