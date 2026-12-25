extends Node
# See look.gd.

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
	level.bore.gone()
	level.words.begin()
	for card: EngineCard in level.words._cards:
		card.ink.albedo_color.a = 0.9
	level.hud.hide()
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.fov = 74.0
	cam.make_current()
	var n := 0
	for v: Array in [[_rig(16.9, 0.0, 18.65), _rig(13.6, 0.0, 18.4)], [_rig(16.7, -3.8, 18.65), _rig(14.9, -4.3, 17.9)], [_rig(19.0, -2.6, 18.65), _rig(13.6, -2.4, 18.0)]]:
		cam.look_at_from_position(v[0], v[1])
		level.words._lamp.light_energy = 1.5
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/look_%d.png" % [out, n])
		n += 1
	print("LOOK done")
