extends Node
# Who is held between steep walls is put back where they walked; who pushes at a wall with a way free, or dodges about, is let be.

const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump"]

var bad: Array[String] = []
var me: Player

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	arena.add_child(preload("res://core/level/held_fast.gd").new())
	add_child(arena)
	await ticks(60)
	me = arena.player
	me.invulnerable = true
	var open := me.global_position
	# They have walked here, and stand still
	await _hold([&"move_forward"], 40)
	await _hold([], 20)
	var walked := me.global_position
	if walked.distance_to(open) < 1.0:
		bad.append("the player does not walk in the arena: nothing is proved")
	var room := walked + Vector3(0, 0, 0)
	var walls: Array[Node] = []
	for k in 4:
		walls.append(_wall(room, k))
	await ticks(3)
	await _all_ways(3, false)
	if me.global_position.distance_to(room) > 0.8:
		bad.append("against three walls of four they are put away after a while, to %s" % me.global_position)
	await _all_ways(4, true)
	if me.global_position.distance_to(room) < 0.8:
		bad.append("held on all four sides they stay held")
	for w in walls:
		w.free()
	# Dodging about in the open, all four ways, on the spot
	me.place(Transform3D(Basis.IDENTITY, walked))
	await ticks(5)
	var most := 0.0
	var was := me.global_position
	for i in 60:
		await _hold([KEYS[[0, 1, 2, 3][i % 4]]], 9)
		most = maxf(most, me.global_position.distance_to(was))
		was = me.global_position
	if most > 1.4:
		bad.append("dodging about in the open they are put back, %.1f m at once" % most)
	Game.reached = []
	arena.queue_free()
	return bad

func _hold(keys: Array, count: int) -> void:
	for k in KEYS:
		if k in keys:
			Input.action_press(k)
		else:
			Input.action_release(k)
	await ticks(count)
	for k in KEYS:
		Input.action_release(k)

func _all_ways(ways: int, jumps: bool) -> void:
	for i in 8 * ways:
		await _hold([KEYS[i % ways]] + ([&"jump"] if jumps and i % 3 == 0 else []), 20)

func _wall(at: Vector3, k: int) -> Node:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 8.0, 0.4)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(Basis(Vector3.UP, TAU * k / 4.0), at + Vector3(0, 0, 0.62).rotated(Vector3.UP, TAU * k / 4.0))
	return body
