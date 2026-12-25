extends Node
# An opening is watched once: dying before the first checkpoint, or coming back to the game, does not bring it
# back, choosing the chapter again does. And the button held to skip it does nothing else.

var bad: Array[String] = []
var _begun := 0.0
var _took := -1.0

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
	Story.cutscene_finished.connect(_on_end)
	Game.new_game(Tuning.STANDARD)
	await settled()
	var level := Game.level as Level
	if _took < 0.8:
		bad.append("the opening of a new game took %.2f s" % _took)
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
	for way: String in ["dying", "coming back", "choosing the chapter again"]:
		_took = -1.0
		match way:
			"dying": Game.retry()
			"coming back":
				Game.openings = {}
				Game.continue_game()
			_: Game.replay_level(&"l1_station")
		await settled()
		Input.action_release(&"interact")
		if (_took > 0.8) != (way == "choosing the chapter again"):
			bad.append("%s: the opening took %.2f s" % [way, _took])
	get_tree().node_added.disconnect(_give_it_one)
	Story.cutscene_started.disconnect(_on_start)
	Story.cutscene_finished.disconnect(_on_end)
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
	_begun = Time.get_ticks_msec() / 1000.0

func _on_end(_id: StringName) -> void:
	_took = Time.get_ticks_msec() / 1000.0 - _begun
