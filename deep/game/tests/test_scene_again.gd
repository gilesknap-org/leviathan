extends Node
# A scene cut short and then played again says every line at its time: the clock of the first showing is not in it.
# The ways out in the middle of a scene: the last checkpoint, dying, and the title screen.

const SCENE := &"cs_power"
const LEVEL := &"l1_station"
# The scene is left after this long: in the pause before its first line, and in the middle of that line.
const LEFT_AFTER: Array[float] = [0.6, 4.0]

# Every line that was begun: [id, when]
var _heard: Array[Array] = []
var _clock := 0.0

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.new_game(Tuning.STANDARD)
	await _settle()
	await _begin()
	Story.line_started.connect(_hear)
	var right := await _showing()
	if right.size() < 3:
		bad.append("the scene said %d lines when nothing disturbed it" % right.size())
	for how: String in ["checkpoint", "death", "title"]:
		for wait in LEFT_AFTER:
			await _begin()
			Game.save()
			Story.cutscene(SCENE)
			await get_tree().create_timer(wait, false).timeout
			if not Story.in_cutscene:
				bad.append("%s: no scene to leave" % how)
			await call("_" + how)
			if Story.in_cutscene:
				bad.append("%s: the scene goes on after it was left" % how)
			_compare(bad, "%s after %.1f s" % [how, wait], right, await _showing())
	Story.line_started.disconnect(_hear)
	# The tests after this one have zones of their own.
	Game.level.queue_free()
	await get_tree().process_frame
	return bad

func _process(delta: float) -> void:
	_clock += delta

func _begin() -> void:
	# Its opening has been seen: it would still run when the scene is asked for.
	Game.openings[String(LEVEL)] = true
	Game.start_level(LEVEL)
	await _settle()

func _checkpoint() -> void:
	var level := Game.level as Level
	level.hud.open_screen("res://ui/pause_menu.gd")
	level.hud._open._reload()
	await _settle()

func _death() -> void:
	var level := Game.level as Level
	level.hud.open_screen("res://ui/death_screen.gd")
	level.hud._open._again()
	await _settle()

func _title() -> void:
	Game.to_title()
	await _settle()
	Game.continue_game()
	await _settle()

## Play the scene to its end: when each line came, counted from its start.
func _showing() -> Array[Array]:
	_heard = []
	_clock = 0.0
	Engine.time_scale = 4.0
	await Story.cutscene(SCENE)
	Engine.time_scale = 1.0
	return _heard

func _hear(id: StringName) -> void:
	if Story.in_cutscene:
		_heard.append([id, _clock])

func _compare(bad: Array[String], how: String, right: Array[Array], now: Array[Array]) -> void:
	var same := now.size() == right.size()
	for i in mini(right.size(), now.size()):
		same = same and now[i][0] == right[i][0] and absf(now[i][1] - right[i][1]) < 0.4
	if not same:
		bad.append("%s: said %s instead of %s" % [how, _told(now), _told(right)])

func _told(lines: Array[Array]) -> String:
	return ", ".join(lines.map(func(l: Array) -> String: return "%s at %.1f" % l))

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame
	while Game.is_busy():
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
