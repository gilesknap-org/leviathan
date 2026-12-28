class_name PlayerInteract extends Node
# Finds what the player is looking at and presses or holds it.
# Anything usable is in group "interactable" and has:
#   can_use(player) -> bool, prompt(player) -> String, use(player), hold_time: float, use_point() -> Vector3

signal focus_changed(target: Node, text: String)

const REACH := 2.6

var player: Player
var target: Node
var progress := 0.0
var _text := ""
var _scan := 0.0
var _armed := true

func setup(owner_player: Player) -> void:
	player = owner_player

func tick(delta: float) -> void:
	var down := Input.is_action_pressed(&"interact")
	if not down:
		_armed = true
	elif not player.controlled:
		# Held to skip a scene: that is all it was for.
		_armed = false
	_scan -= delta
	if _scan <= 0.0 or not is_instance_valid(target):
		look_again()
	if not target or not player.controlled:
		progress = 0.0
		return
	if not down:
		progress = 0.0
		return
	if not _armed:
		return
	var need: float = target.hold_time
	progress += delta
	if progress >= need:
		progress = 0.0
		_armed = false
		var used := target
		_use(used)
		_scan = 0.0

## What is held down now has done its work. The next thing needs a press of its own.
func spend() -> void:
	progress = 0.0
	_armed = false

## See now what is in view, without waiting for the next look round.
func look_again() -> void:
	_scan = 0.05
	_set_target(_look() if player.controlled and player.motor.mode != PlayerMotor.Mode.LADDER else null)

func _use(thing: Node) -> void:
	thing.use(player)

## True when the interact button belongs to the thing in view rather than to reloading.
func busy() -> bool:
	return is_instance_valid(target) and "{interact}" in _text

func _set_target(next: Node) -> void:
	var text: String = next.prompt(player) if next else ""
	if next == target and text == _text:
		return
	target = next
	_text = text
	progress = 0.0
	focus_changed.emit(target, text)

func _look() -> Node:
	var eye := player.view.aim_origin()
	var ahead := player.view.forward()
	var space := player.get_world_3d().direct_space_state
	var best: Node
	var score := 0.0
	for node: Node3D in player.get_tree().get_nodes_in_group(&"interactable"):
		var point: Vector3 = node.use_point()
		var to := point - eye
		var distance := to.length()
		var reach: float = REACH + node.get("extra_reach") if node.get("extra_reach") else REACH
		if distance > reach or not node.can_use(player):
			continue
		# Forgiving up close, strict at arm's length.
		var facing := ahead.dot(to / maxf(distance, 0.01))
		var need := lerpf(0.72, 0.93, clampf(distance / reach, 0.0, 1.0))
		if facing < need:
			continue
		var value := facing + (1.0 - distance / reach) * 0.25
		# A ladder is looked at wherever one looks along it; anything else in view was meant.
		if node is Ladder:
			value -= 0.35
		if value <= score:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, point, Layers.WORLD)
		var hit := space.intersect_ray(ray)
		if hit and hit.position.distance_to(point) > 0.35 and not (node.is_ancestor_of(hit.collider) or hit.collider == node):
			continue
		best = node
		score = value
	return best
