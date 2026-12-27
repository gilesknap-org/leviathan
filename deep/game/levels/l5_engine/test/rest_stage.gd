extends Node
# See rest.gd.

var level: Level
var wrong := 0

func play() -> void:
	Settings.volatile = true
	SaveFile.path = "user://rest_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	Game.set_flag(&"l5_seen")
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	await _wait(1.0)
	level = Game.level
	var player := level.player
	player.invulnerable = true
	var crown: EncounterZone = level.get_node("Play/FightCrown")
	var stalker: Enemy = crown.get_children().filter(func(n: Node) -> bool: return n is Enemy)[0]
	var home := stalker.global_position
	# Seen from the crown, then left behind down there
	_put(player, Vector3(8.6, 40.2, -11))
	await _until(func() -> bool: return crown.running, 10.0)
	stalker.alert(player.global_position)
	await _wait(4.0)
	# One who comes in only now would drop down beside the player, and that is a fight
	await _until(func() -> bool: return crown._pending == 0 and not crown._waiting, 20.0)
	for e: Node in crown.get_children():
		if e is Enemy:
			_put(e, Vector3(8, 28.2, 6))
	_put(player, Vector3(0, 24.2, 49))
	await _wait(1.0)
	_say("stranded: fight music %s, a way to the player %s" % [Game.in_combat(), EngineRest.way(stalker, stalker.global_position, player.global_position)], Game.in_combat())
	var t := await _until(func() -> bool: return not Game.in_combat(), 40.0)
	_say("quiet after %.0f s" % t, not Game.in_combat())
	# If the player can see it, it goes home on foot
	await _until(func() -> bool: return stalker.global_position.distance_to(home) < 2.0, 30.0)
	_say("the stalker is %.1f m from its place, state %d" % [stalker.global_position.distance_to(home), stalker.state], stalker.global_position.distance_to(home) < 2.0)
	await _wait(20.0)
	_say("still quiet 20 s later", not Game.in_combat())
	# A shot in the back wakes it, wherever that comes from
	var other: Enemy = stalker
	for e: Node in crown.get_children():
		if e is Enemy and e != stalker and e.alive:
			other = e
	if other != stalker:
		other.take_hit(Hit.make(1.0, &"bullet", player, other.global_position, Vector3.UP))
		await _wait(0.5)
		_say("one of them hurt: it hunts", other.is_hunting())
	_put(player, Vector3(7.5, 40.3, -2))
	await _wait(3.0)
	# A shot a second, as in a fight: one alone may go unheard behind a rib
	t = 0.0
	for i in 8:
		Game.noise_made.emit(player.global_position, 34.0, player)
		t += await _until(func() -> bool: return stalker.state != Enemy.State.IDLE, 1.0)
		if stalker.state != Enemy.State.IDLE:
			break
	_say("the player is back on the crown and fires: the stalker comes after %.1f s, hears %.2f, sees %.0f" % [t, stalker.senses.hearing, stalker.senses.sight], stalker.state != Enemy.State.IDLE and stalker.senses.sight > 1.0)
	SaveFile.erase()

func _put(who: CharacterBody3D, at: Vector3) -> void:
	who.velocity = Vector3.ZERO
	who.global_position = at
	who.reset_physics_interpolation()

func _say(what: String, right: bool) -> void:
	print("REST %s: %s" % [what, "right" if right else "WRONG"])
	wrong += int(not right)

func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame

func _until(done: Callable, limit: float) -> float:
	var n := 0
	while not done.call() and n < limit * 60.0:
		n += 1
		await get_tree().physics_frame
	return n / 60.0
