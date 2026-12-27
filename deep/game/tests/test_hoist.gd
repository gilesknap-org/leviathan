extends Node
# The food hoist for real: from the Workings' yard up to the Kettle and back, with nothing lost.
# Skips itself when either level has not been built.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func settle() -> void:
	for i in 1200:
		await get_tree().create_timer(0.05, true, false, true).timeout
		if not Game._busy and is_instance_valid(Game.level):
			break
	await get_tree().create_timer(1.0, true, false, true).timeout

func run() -> Array[String]:
	if not Game.has_level(&"l2_workings") or not Game.has_level(&"kettle"):
		return bad
	var old := SaveFile.path
	SaveFile.path = "user://test_hoist.json"
	Game.new_game(Tuning.STANDARD)
	await settle()
	Game.loadout.give_weapon(&"rivet_gun")
	Game.start_level(&"l2_workings")
	await settle()
	var level := Game.level as Level
	var hoist := level.find_child("KettleHoist", true, false) as Interactable
	check(hoist != null and hoist.ready_to_use(), "the hoist in the Workings is still out of order")
	if hoist and hoist.ready_to_use():
		level.player.invulnerable = true
		Game.set_flag(&"l2_fuse_east", true)
		Game.set_objective("Something half done")
		var ammo := JSON.stringify(Game.loadout.reserve)
		hoist.use(level.player)
		await settle()
		var room := Game.level as Kettle
		check(room != null and room.visit == 3, "the hoist does not lead to the third visit")
		if room:
			(room.find_child("Hoist", true, false) as FoodHoist).use(room.player)
			await settle()
		var back := Game.level as Level
		check(back != null and back.level_id == &"l2_workings" and Game.looking.is_empty(), "the hoist does not go back to the Workings")
		if back and back.level_id == &"l2_workings":
			var gap := back.player.global_position.distance_to((back.find_child("KettleHoist", true, false) as Node3D).global_position)
			check(gap < 14.0, "put down %.0f m from the hoist" % gap)
			check(Game.objective == "Something half done" and bool(Game.flag(&"l2_fuse_east")), "the Workings forgot what had been done")
			check(JSON.stringify(Game.loadout.reserve) == ammo, "ammunition changed on the way")
	Game.looking = {}
	Game.step = 0
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	SaveFile.erase()
	SaveFile.path = old
	return bad
