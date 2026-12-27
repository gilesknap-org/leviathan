extends "res://levels/l5_engine/test/again_stage.gd"
# See shore.gd.

var wrong := 0

func play() -> void:
	Settings.volatile = true
	SaveFile.path = "user://shore_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	await _enter(FEEDS + ([&"l5_brood_dead", &"l5_pulled", &"l5_answered"] as Array[StringName]), "")
	(level.get_node("Play/ArchesOut") as Checkpoint).activate()
	await _until(func() -> bool: return level.escape.running, 10.0)
	_say("it is time to run", level.escape.running and not Game.flag(&"l5_out"))

	# Up the last draught, and on foot from where it sets them down
	var lift: EngineLift = level.get_node("Play/LastDraught")
	level.player.global_position = lift.global_position + Vector3(0.8, 2.0, 0)
	await _until(func() -> bool: return Game.flag(&"l5_out"), 5.0)
	_say("out in the last draught", Game.flag(&"l5_out"))
	await _until(func() -> bool: return level.player.is_on_floor() and level.player.global_position.y > 150.0, 20.0)
	print("AGAIN  set down at %s, save %s" % [_at(), Game.checkpoint_id])
	await _to_the_rope()
	_say("saved on the way to the rope: %s" % Game.checkpoint_id, _kept())

	level.player.take_hit(Hit.make(900.0, &"fall", null, level.player.global_position + Vector3.UP, Vector3.UP))
	_say("they die there", not level.player.alive)
	await _back(func() -> void: Game.retry())
	_say("after dying: at %s, '%s'" % [_at(), Game.objective], _safe())

	await _back(func() -> void:
		await Game.to_scene(Game.TITLE_SCENE)
		await _wait(1.0)
		Game.flags.clear()
		Game.continue_game())
	_say("after quitting: at %s, '%s'" % [_at(), Game.objective], _safe())

	await _the_end()
	SaveFile.erase()

func _the_end() -> void:
	var scenes: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: scenes.append(id))
	await _to_the_rope()
	(level.get_node("Play/RopeUse") as Interactable).use(level.player)
	# What the scene shows is loaded behind the game, by the clock on the wall, and this runs faster than that
	var from := Time.get_ticks_msec()
	while not scenes and Time.get_ticks_msec() - from < 60000:
		await get_tree().physics_frame
	_say("the scene begins %.1f s by the clock after the rope" % ((Time.get_ticks_msec() - from) * 0.001), scenes == [&"cs_ending"])
	await _until(func() -> bool: return level.finished, 150.0)
	_say("the end comes, once: %s" % [scenes], level.finished and scenes == [&"cs_ending"])

func _kept() -> bool:
	var data := SaveFile.read()
	return data.checkpoint == _key("SunOut") and bool(data.flags.get("l5_out", false))

func _safe() -> bool:
	return Game.flag(&"l5_out") and not level.escape.running and level.player.alive and Game.objective == "Take the rope down to the Nellie" \
			and level.player.global_position.distance_to((level.get_node("Play/SunOut") as Node3D).global_position) < 6.0

## Straight towards the rope with the keys, as anybody would.
func _to_the_rope() -> void:
	var p := level.player
	var rope: Vector3 = (level.get_node("Play/RopeUse") as Node3D).global_position
	for i in 60 * 30:
		var to := (rope - p.global_position).slide(Vector3.UP)
		if to.length() < 2.5:
			break
		p.view.set_facing(atan2(-to.x, -to.z))
		Input.action_press(&"move_forward")
		await get_tree().physics_frame
		if i % 60 == 0:
			print("AGAIN    %s, near the save %s, in combat %s" % [_at(), (level.get_node("Play/SunOut") as Checkpoint).has_player(), Game.in_combat()])
	Input.action_release(&"move_forward")

func _back(how: Callable) -> void:
	var old := level.get_instance_id()
	how.call()
	await _until(func() -> bool: return not is_instance_id_valid(old) and is_instance_valid(Game.level) and not Game.is_busy(), 60.0)
	level = Game.level
	await _wait(4.0)

func _say(what: String, good: bool) -> void:
	super(what, good)
	wrong += int(not good)
