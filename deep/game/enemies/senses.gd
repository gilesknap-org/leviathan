class_name Senses extends RefCounted
# What one enemy knows: who it can see, what it heard, where it last thought they were.

const THINK := 0.11

var body: Enemy
## Null as soon as they are gone from the world, not only at the next thought.
var target: Node3D:
	get:
		return target if is_instance_valid(target) else null
var visible := false
var last_known := Vector3.ZERO
## Seconds since the target was seen or placed by sound.
var stale := 100.0
## 0 unaware .. 1 certain. Rises faster close, lit and moving.
var awareness := 0.0
var sight := 24.0
var angle := 130.0
var hearing := 1.0
var eyeless := false
## An eyeless thing still notices what is this close, less if it creeps or stands still.
var feel := 2.5
var memory := 7.0

## Somebody it would rather have than whoever is nearest. Only fights for two set this.
var grudge: Node3D

var _clock := randf() * THINK

func setup(owner_body: Enemy) -> void:
	body = owner_body
	# Asked again by levels that wake a sleeper; and what the guest has only shows what the host's does.
	if not Coop.guest and not Game.noise_made.is_connected(_on_noise):
		Game.noise_made.connect(_on_noise)

func close() -> void:
	if Game.noise_made.is_connected(_on_noise):
		Game.noise_made.disconnect(_on_noise)

func tick(delta: float) -> void:
	stale += delta
	_clock -= delta
	if _clock > 0.0:
		return
	_clock += THINK
	if not _valid(target):
		target = null
		visible = false
	var best := _choose()
	if best != target:
		target = best
		visible = false
	if not target:
		awareness = maxf(awareness - THINK * 0.3, 0.0)
		return
	visible = can_see(target)
	if visible:
		awareness = minf(awareness + THINK / _notice_time(target), 1.0)
		if awareness >= 1.0 or body.is_hunting():
			last_known = target.global_position
			stale = 0.0
	elif not body.is_hunting():
		awareness = maxf(awareness - THINK * 0.15, 0.0)

func _valid(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.targetable() and body.hostile_to(node)

## Nearest enemy of ours, with loyalty to the current target and a dislike of the unseen.
func _choose() -> Node3D:
	var best: Node3D
	var least := INF
	for node: Node3D in body.get_tree().get_nodes_in_group(&"combatant"):
		if node == body or not _valid(node):
			continue
		var d := body.global_position.distance_to(node.global_position)
		if node == target:
			d *= 0.65
		elif not body.is_hunting() and d > sight:
			continue
		if node == grudge:
			d *= 0.25
		if d < least:
			least = d
			best = node
	return best

func can_see(node: Node3D) -> bool:
	if eyeless:
		var near := feel
		var player := node as Player
		if player and (player.motor.crouched or player.velocity.length() < 0.6):
			near *= 0.55
		return body.global_position.distance_to(node.global_position) < near + node.aim_radius() and clear_to(node)
	var eye := body.eye_position()
	var to := node.global_position + Vector3.UP - eye
	var distance := to.length()
	if distance > sight * Tuning.value(&"sight") * (1.6 if body.is_hunting() else 1.0):
		return false
	if not body.is_hunting() and distance > 2.2:
		var flat := Vector3(to.x, 0, to.z).normalized()
		if body.forward().dot(flat) < cos(deg_to_rad(angle * 0.5)):
			return false
	return clear_to(node)

func clear_to(node: Node3D) -> bool:
	var space := body.get_world_3d().direct_space_state
	for point: Vector3 in [node.eye_position(), node.aim_point()]:
		var ray := PhysicsRayQueryParameters3D.create(body.eye_position(), point, Layers.WORLD)
		if space.intersect_ray(ray).is_empty():
			return true
	return false

func _notice_time(node: Node3D) -> float:
	var distance := body.global_position.distance_to(node.global_position)
	var time := lerpf(0.12, 1.5, clampf(distance / sight, 0.0, 1.0)) + Tuning.value(&"reaction") * 0.5
	var player := node as Player
	if player:
		if player.motor.crouched:
			time *= 1.8
		if player.view.lamp_on:
			time *= 0.65
	return time

func _on_noise(at: Vector3, radius: float, source: Node) -> void:
	if not body.alive or not body.is_inside_tree():
		return
	# Our own side's noise is only news if it is a fight.
	if source is Enemy and not body.hostile_to(source):
		return
	var distance := body.global_position.distance_to(at)
	# The other player's machine has already counted the wind that they stand in
	var range_ := radius * hearing * (1.0 if source is CoopPartner else Game.hearing_scale)
	if distance > range_:
		return
	var space := body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(body.eye_position(), at + Vector3.UP * 0.5, Layers.WORLD)
	if not space.intersect_ray(ray).is_empty():
		range_ *= 0.6
		if distance > range_:
			return
	# Quiet, distant sounds are placed badly.
	var error := clampf(distance / range_, 0.0, 1.0) * 2.5
	var guess := at + Vector3(randf_range(-error, error), 0, randf_range(-error, error))
	body.heard(guess, source, 1.0 - distance / range_)

func place(at: Vector3) -> void:
	last_known = at
	stale = 0.0
