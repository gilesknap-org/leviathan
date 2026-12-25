extends Node
# The opening of Station Nine leaves the same behind whether it is watched to the end or skipped, at whatever moment.

const HEAD := LandingOutside.HEAD
const MOMENTS: Array[float] = [0.0, HEAD * 0.4, HEAD - 0.2, HEAD + 12.0, HEAD + 25.0, HEAD + 37.6, HEAD + 47.4, HEAD + 51.0, HEAD + 56.9, HEAD + 59.4, HEAD + 60.5, HEAD + 67.0]

var bad: Array[String] = []

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_landing.json"
	SaveFile.erase()
	var level := (load("res://levels/l1_station/l1_station.tscn") as PackedScene).instantiate() as Level
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	await ticks(40)
	var before := _state(level)
	await _watch(level, INF)
	var watched := _state(level)
	_compare("watching it changed", before, watched)
	for moment in MOMENTS:
		await _watch(level, moment)
		_compare("skipping at %.1f s left another" % moment, watched, _state(level))
	await Story.cutscene(&"cs_landing", true)
	await ticks(3)
	_compare("an opening already seen left another", watched, _state(level))
	level.queue_free()
	await ticks(3)
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _compare(what: String, one: Dictionary, two: Dictionary) -> void:
	for key: String in one:
		var a: Variant = one[key]
		var b: Variant = two[key]
		var same: bool = a.is_equal_approx(b) if a is Vector3 or a is Transform3D else (is_equal_approx(a, b) if a is float else a == b)
		if not same:
			bad.append("%s %s: %s, then %s" % [what, key, a, b])

## Run the scene through quickly, and leave it at a moment; INF sees it to its own end.
func _watch(level: Level, until: float) -> void:
	Story.cutscene(&"cs_landing")
	await get_tree().process_frame
	var scene: Staging
	for node: Node in level.get_children():
		if node is Staging:
			scene = node
	if not scene:
		bad.append("the scene did not begin")
		return
	var time := 0.0
	var heard := false
	while Story.in_cutscene and time < minf(until, 200.0):
		time = minf(time + 0.4, until)
		scene._time = maxf(scene._time, time)
		await get_tree().process_frame
		if Story.in_cutscene and (WorldFx.current.beating or (scene._now() < scene._beats.black and Music._ambience_name)):
			heard = true
	if heard:
		bad.append("the level was heard behind the scene")
	if until == INF and Story.in_cutscene:
		bad.append("the scene did not come to an end")
	Story.end_cutscene()
	await ticks(4)
	if Story.in_cutscene:
		bad.append("the scene went on after it was ended")

func _state(level: Level) -> Dictionary:
	var player := level.player
	var view := player.view
	# A hint comes by the clock, and on a busy machine between two of the scenes
	var flags := Game.flags.duplicate()
	for flag: String in Game.flags:
		if flag.begins_with("hint_"):
			flags.erase(flag)
	var effects := 0
	for bus in AudioServer.bus_count:
		effects += AudioServer.get_bus_effect_count(bus)
	# What has been explained by then depends on what is in the hands and on the clock, not on the scene
	var flags := {}
	for flag: Variant in Game.flags:
		if not String(flag).begins_with("hint_"):
			flags[flag] = Game.flags[flag]
	return {
		"place": player.global_position, "yaw": view.yaw, "pitch": view.pitch, "field of view": view.camera.fov, "eye": view.camera.global_transform.origin,
		"camera in use": view.camera.current, "control": player.controlled, "health": player.health, "lamp": view.lamp.visible, "hands": view.hands.visible,
		"weapon": Game.loadout.current, "flags": flags, "objective": Game.objective, "things in the level": level.get_child_count(),
		"sound effects on the buses": effects, "loudness": AudioServer.get_bus_volume_db(0), "speed of time": Engine.time_scale,
		"the knock": WorldFx.current.beating, "the weather": Music._ambience_name,
		"environment": get_viewport().get_camera_3d().environment, "nodes of the Nellie": level.find_child("Nellie", true, false).find_children("*", "", true, false).size(),
	}
