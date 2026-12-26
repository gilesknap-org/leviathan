extends Node
# A friendly warden holds nobody in a corner and does not stand inside anybody; without the truce it is as solid as ever.

var bad: Array[String] = []
var arena: Level
const CORNER := Vector3(-19.6, 0.05, 19.6)
const INTO := Vector3(0.707, 0, -0.707)

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

## How far out of the corner one gets in a second, straight at the warden that stands before it.
func _leave(w: Enemy) -> float:
	var player := arena.player
	w.global_position = CORNER + INTO * 1.2
	w.velocity = Vector3.ZERO
	player.place(Transform3D(Basis.IDENTITY, CORNER))
	player.view.set_facing(atan2(-INTO.x, -INTO.z))
	await ticks(4)
	Input.action_press(&"move_forward")
	await ticks(60)
	Input.action_release(&"move_forward")
	await ticks(10)
	return ((player.global_position - CORNER) * Vector3(1, 0, 1)).length()

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)
	var player := arena.player
	player.invulnerable = true
	var w: Enemy = arena.spawn(&"warden", CORNER + INTO * 1.2, false)
	w.set_physics_process(false)
	await ticks(3)
	check(w.collision_layer == Layers.ENEMY and w.collision_mask & Layers.PLAYER, "a hostile warden is not solid")
	var far := await _leave(w)
	check(far < 0.6, "one walks %.1f m through a hostile warden" % far)
	Game.set_flag(&"warden_truce")
	far = await _leave(w)
	check(far > 3.0, "a friendly warden holds one in a corner: %.1f m" % far)
	check(w.collision_layer & Layers.BODIES, "a friendly warden has no body for fire, acid and water")
	# With its own will: out of one's face, whichever side is open, and it stays near
	w.set_physics_process(true)
	for place: Array in [[Vector3(-8, 0.05, 16), Vector3(0.6, 0, 0)], [CORNER, INTO * 0.7], [CORNER + INTO * 2.0, -INTO * 1.0]]:
		player.place(Transform3D(Basis.IDENTITY, place[0]))
		w.global_position = place[0] + place[1]
		w.velocity = Vector3.ZERO
		w._to(Enemy.State.IDLE)
		await ticks(150)
		var gap := w.flat_distance(player.global_position)
		check(gap > 1.4 and gap < 6.5, "pushed up against %s it ends %.1f m away" % [place[0], gap])
		var at := w.global_position
		await ticks(90)
		check(at.distance_to(w.global_position) < 0.3, "it goes on shuffling beside somebody who stands still: %.1f m" % at.distance_to(w.global_position))
	# Looking about after a noise it does the same
	w.global_position = player.global_position + INTO * 0.5
	w.senses.last_known = w.global_position
	w._to(Enemy.State.SEARCH)
	await ticks(45)
	check(w.flat_distance(player.global_position) > 1.4, "looking about it stands %.1f m from somebody" % w.flat_distance(player.global_position))
	# A friend's footsteps are no noise to go and stand on
	w.global_position = player.global_position + INTO * 3.0
	w.velocity = Vector3.ZERO
	w.senses.last_known = player.global_position
	w._to(Enemy.State.SEARCH)
	var nearest := INF
	for i in 120:
		await ticks(1)
		nearest = minf(nearest, w.flat_distance(player.global_position))
	check(nearest > 1.4, "it goes looking for a friend it heard and comes to %.1f m" % nearest)
	# Somebody who walks out of the corner straight at it: it gets out of their path, not along it
	player.place(Transform3D(Basis.IDENTITY, CORNER))
	player.view.set_facing(atan2(-INTO.x, -INTO.z))
	w.global_position = CORNER + INTO * 1.1
	w.velocity = Vector3.ZERO
	w._to(Enemy.State.IDLE)
	Input.action_press(&"move_forward")
	var inside := 0
	for i in 90:
		await ticks(1)
		if w.flat_distance(player.global_position) < 0.7:
			inside += 1
	Input.action_release(&"move_forward")
	check(inside < 30, "one who walks on is inside it for %d ticks" % inside)
	await ticks(10)
	Game.set_flag(&"warden_truce", false)
	w.set_physics_process(false)
	check(w.collision_layer == Layers.ENEMY and w.collision_mask & Layers.PLAYER, "a warden stays a ghost when the truce ends")
	far = await _leave(w)
	check(far < 0.6, "after the truce one walks %.1f m through it" % far)
	Game.set_flag(&"warden_truce")
	w.take_hit(Hit.make(99999.0, &"fall", null, w.global_position, Vector3.UP))
	Game.set_flag(&"warden_truce", false)
	check(not w.alive and w.collision_layer == 0, "a dead warden gets its body back")
	Game.reached = []
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await ticks(2)
	return bad
