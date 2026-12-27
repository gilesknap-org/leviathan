extends Node
# Weapons stay down in a quiet room (puzzles/core/quiet_puzzle.gd), but not while something hunts within sight of whoever is in it.

var bad: Array[String] = []
var arena: Level
var spot := Vector3.INF

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = true, revealed = false}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, current = "rivet_gun"})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await _wait(0.1)
	var room := load("res://puzzles/cards/cards.tscn").instantiate() as CardsPuzzle
	room.position = Vector3(100, 0, 0)
	arena.add_child(room)
	arena.solid(Vector3(12, 1, 12), Vector3(100, -0.5, 6.2), StandardMaterial3D.new())
	var player := arena.player
	player.invulnerable = true
	spot = room.to_global(Vector3(0, 0.05, -1.2))
	player.place(Transform3D(Basis.IDENTITY, spot))
	await _wait(1.5)
	_want(room.occupied() and not player.arsenal._ready_to_fire(), "the weapon does not rest")
	var strip := room.strip(&"hello")
	var hung := strip.value
	room.pegs.pick(strip, player)
	await _wait(0.5)
	_want(room.pegs.held == strip, "the strip is not in the hand")
	var friend := await _come(room, &"warden")
	for i in 60:
		# By itself it would soon think better of it
		friend.state = Enemy.State.HUNT
		await _wait(0.02)
	_want(not player.arsenal._ready_to_fire() and room.pegs.held == strip, "a warden at peace wakes the weapon")
	friend.queue_free()
	var foe := await _come(room, &"skitter")
	var up := false
	for i in 120:
		await _wait(0.02)
		foe.senses.stale = 0.0
		up = up or player.arsenal._ready_to_fire()
	_want(up, "the weapon stays down with a hunter at the door")
	_want(room.pegs.held == null and strip.value == hung, "the strip is not back where it hung")
	foe.queue_free()
	await _wait(2.0)
	_want(player.arsenal._ready_to_fire(), "the weapon rests at once")
	await _wait(3.5)
	_want(not player.arsenal._ready_to_fire(), "the weapon does not rest again")
	spot = room.to_global(Vector3(0, 0.05, 3.0))
	player.place(Transform3D(Basis.IDENTITY, spot))
	await _wait(1.5)
	_want(not room.occupied() and player.arsenal._ready_to_fire(), "outside the weapon stays down")
	Game.flags = {}
	Game.reached = []
	arena.queue_free()
	return bad

func _come(room: Node3D, id: StringName) -> Enemy:
	var e: Enemy = arena.spawn(id, room.to_global(Vector3(0, 0.05, 2.5)), false)
	await _wait(0.1)
	e.senses.target = arena.player
	e.alert(arena.player.global_position, false)
	return e

## In the game's own time, which a hit slows down.
func _wait(seconds: float) -> void:
	while seconds > 0.0:
		await get_tree().physics_frame
		seconds -= get_physics_process_delta_time()
		# A leap throws them out of the door
		if spot != Vector3.INF and arena.player.global_position.distance_to(spot) > 0.3:
			arena.player.global_position = spot
			arena.player.velocity = Vector3.ZERO

func _want(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)
