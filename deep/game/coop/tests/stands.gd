extends SceneTree
# After every scene both stand on their feet and not in each other: each scene is begun and ended at once, once with Marlow's
# eyes and once with Moss's, and the two places are compared. Not cs_landing, which leaves each at the start of their own.
# run.sh headless --script res://coop/tests/stands.gd -- [level ...]

const SCENES := {
	l1_station = [&"cs_power", &"cs_descent"], l2_workings = [&"cs_pump_four", &"cs_foreman"], l3_cisterns = [&"cs_lab", &"cs_eye"],
	kettle = [&"cs_kettle"], heights = [&"cs_heights"], topside = [&"cs_topside", &"cs_biscuit"], l4_fever = [&"cs_warden"],
	garden = [&"cs_garden"], l5_engine = [&"cs_heart", &"cs_bore"],
}
const APART := 0.75

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	var story := root.get_node("Story")
	var staging := load("res://core/level/staging.gd") as GDScript
	var asked := OS.get_cmdline_user_args()
	var bad := 0
	for id: String in SCENES:
		if asked and id not in asked:
			continue
		for scene: StringName in SCENES[id]:
			var at: Array[Vector3] = []
			for who in 2:
				# As it is when nobody has been there yet: a scene may leave the level changed
				game.level_id = StringName(id)
				change_scene_to_file("res://levels/%s/%s.tscn" % [id, id])
				for i in 90:
					await physics_frame
				if story.in_cutscene:
					story.end_cutscene()
				while story.in_cutscene:
					await process_frame
				staging.stand_in = 1 - who
				story.cutscene(scene)
				for i in 20:
					await process_frame
				story.end_cutscene()
				while story.in_cutscene:
					await process_frame
				staging.stand_in = -1
				at.append(game.level.player.global_position)
			var apart := at[0].distance_to(at[1])
			var ok := apart > APART and absf(at[0].y - at[1].y) < 0.7
			bad += int(not ok)
			print("%s  %s in %s: %.2f m apart, %.2f of it in height, at %s" % ["ok " if ok else "BAD", scene, id, apart, at[1].y - at[0].y, at[0].snapped(Vector3.ONE * 0.1)])
	print("STANDS %d bad" % bad)
	quit(1 if bad else 0)
