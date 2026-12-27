extends Node
# An opening is watched once: dying before the first checkpoint, or coming back to the game, does not bring it
# back, choosing the chapter again does. And the button held to skip it does nothing else.

var bad: Array[String] = []
var _shown := false

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func settled() -> void:
	while Game._busy or Story.in_cutscene:
		if Story.in_cutscene and not Input.is_action_pressed(&"interact"):
			Input.action_press(&"interact")
		await get_tree().process_frame
	await ticks(4)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_openings.json"
	SaveFile.erase()
	Game.level_paths = {&"l1_station": "res://tests/example_level.tscn"}
	get_tree().node_added.connect(_give_it_one)
	Story.cutscene_started.connect(_on_start)
	Game.new_game(Tuning.STANDARD)
	await settled()
	var level := Game.level as Level
	if not _shown:
		bad.append("a new game did not show its opening")
	# Interact is still down from skipping.
	var used := [0]
	var thing := Interactable.new()
	thing.used.connect(func(_p: Player) -> void: used[0] += 1)
	level.player.add_child(thing)
	thing.global_position = level.player.view.aim_origin() + level.player.view.forward() * 1.0
	await ticks(12)
	if used[0]:
		bad.append("holding the button to skip a scene also used what was in view")
	Input.action_release(&"interact")
	await ticks(3)
	thing.global_position = level.player.view.aim_origin() + level.player.view.forward() * 1.0
	Input.action_press(&"interact")
	await ticks(6)
	Input.action_release(&"interact")
	if used[0] != 1:
		bad.append("after skipping, a fresh press used the thing in view %d times" % used[0])
	for way: String in ["dying", "coming back", "choosing the chapter again", "coming to a game that has not seen it"]:
		_shown = false
		match way:
			"dying": Game.retry()
			"coming back":
				Game.openings = {}
				Game.continue_game()
			"coming to a game that has not seen it":
				var save := SaveFile.read()
				save.openings = {}
				SaveFile.write(save)
				Game.continue_game()
			_: Game.replay_level(&"l1_station")
		await settled()
		Input.action_release(&"interact")
		if _shown != (way.begins_with("choosing") or way.begins_with("coming to")):
			bad.append("%s: the opening was%s shown" % [way, "" if _shown else " not"])
	get_tree().node_added.disconnect(_give_it_one)
	Story.cutscene_started.disconnect(_on_start)
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.reached = []
	Game.level.queue_free()
	return bad

func _give_it_one(node: Node) -> void:
	if node is Level:
		(node as Level).level_id = &"l1_station"
		(node as Level).intro_cutscene = &"cs_power"

func _on_start(_id: StringName) -> void:
	# The player sets this as it begins: false when the scene is put straight in its last state.
	(func() -> void: _shown = Story._player._running).call_deferred()
