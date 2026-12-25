extends Node
# See look.gd.

var _cam: Camera3D

const E60 := Vector3(0.866, 0, 0.5)
const S60 := Vector3(0.5, 0, -0.866)

func _rig(r: float, l: float, y: float) -> Vector3:
	return E60 * r + S60 * l + Vector3.UP * y

func play(args: PackedStringArray) -> void:
	var out := "user://"
	for a in args:
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	Settings.volatile = true
	SaveFile.path = "user://look_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	for f: StringName in [&"l5_seen", &"l5_control", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead"]:
		Game.set_flag(f)
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 20:
		await get_tree().physics_frame
	var level := Game.level as Level
	level.hud.hide()
	_cam = Camera3D.new()
	level.add_child(_cam)
	_cam.fov = 74.0
	_cam.make_current()
	await _shot(out, "balcony", Vector3(0, 25.7, 47), Vector3(0, 21, 0))
	await _shot(out, "before", _rig(17.4, -0.5, 18.65), _rig(13.6, 0.0, 18.8))
	level.bore.gone()
	level.words.begin()
	for card: EngineCard in level.words._cards:
		card.ink.albedo_color.a = 0.9
	level.words._lamp.light_energy = 1.5
	await _shot(out, "after", _rig(16.9, 0.0, 18.65), _rig(13.6, 0.0, 18.4))
	await _shot(out, "irons", _rig(16.7, -3.8, 18.65), _rig(14.9, -4.3, 17.9))
	await _shot(out, "both", _rig(19.0, -2.6, 18.65), _rig(13.6, -2.4, 18.0))
	await _shot(out, "shoulder", Vector3(-6.5, 34.7, -13.5), Vector3(2.2, 33.6, -9.0))
	print("LOOK done")

func _shot(out: String, id: String, from: Vector3, to: Vector3) -> void:
	_cam.look_at_from_position(from, to)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/look_%s.png" % [out, id])
