extends Node
# The direct line: quiet window, combat, staleness, once only, one at a time.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func step(seconds: float) -> void:
	Story._process(seconds)

func run() -> Array[String]:
	Story.stop()
	Story.set_process(false)
	Game.flags = {warden_truce = false, revealed = false}
	Game._fighting.clear()
	Game._calm_for = 100.0
	Story.enter_zone()
	Story.direct(&"d1_hub")
	step(10.0)
	check(Story.pending() == &"d1_hub", "spoke inside the quiet window")
	var foe := Node.new()
	add_child(foe)
	Game.enter_combat(foe)
	Game._calm_for = 0.0
	step(20.0)
	check(Story.pending() == &"d1_hub", "spoke in combat")
	Story.direct(&"d1_light")
	check(Story.pending() != &"", "a second request emptied the queue")
	Game.leave_combat(foe)
	Game._calm_for = 100.0
	step(0.1)
	check(Story.pending() == &"", "did not speak when it was finally quiet")
	Story.stop()
	Story.direct(&"d1_thump")
	Game.enter_combat(foe)
	step(60.0)
	Game.leave_combat(foe)
	check(Story.pending() == &"", "a stale line was kept")
	for section: String in ["direct", "recordings"]:
		for id: String in Story.script_data[section]:
			check(not Story.script_data[section][id].get("text", "").is_empty(), "%s has no text" % id)
			check(ResourceLoader.exists("res://audio/voice/%s.ogg" % id), "%s has no voice" % id)
	Story.stop()
	Story.set_process(true)
	foe.queue_free()
	await _skipped()
	return bad

## What a scene moves stands where the end of the scene puts it, also when it is skipped in the middle of the movement.
func _skipped() -> void:
	var lamp := Node3D.new()
	add_child(lamp)
	var camera := Camera3D.new()
	add_child(camera)
	var scene := Staging.new()
	scene.temporary = true
	add_child(scene)
	scene.begin(camera)
	scene.create_tween().tween_property(lamp, "position:x", 100.0, 5.0)
	for i in 5:
		await get_tree().process_frame
	scene.end(camera)
	lamp.position = Vector3.ZERO
	for i in 3:
		await get_tree().process_frame
	check(lamp.position == Vector3.ZERO, "a skipped scene moved something after its end")
	lamp.queue_free()
	camera.queue_free()
