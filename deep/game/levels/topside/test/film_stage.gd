extends Node
# Saves pictures of the staged moments: run.sh render --script res://levels/topside/test/film.gd -- out=<dir> what=wake,rescue,turn,kite,hole,nellie,biscuit,camp,olwen,kit,dobbs,anselm,lamb
# Each is a set-up and the seconds at which to look.

const WHAT := {
	wake = [2.0, 9.0, 13.0, 19.0],
	rescue = [1.0, 5.0, 12.0, 20.0, 27.0],
	turn = [1.0, 5.0, 14.0, 21.0],
	kite = [2.0, 8.0],
	hole = [1.0, 8.0, 15.0],
	nellie = [0.5],
	biscuit = [1.0, 4.0, 8.0],
	olwen = [2.0], kit = [2.0], dobbs = [2.0], anselm = [2.0], lamb = [2.0], camp = [0.5],
}
var level: Level
var player: Player
var out := ""

func _ready() -> void:
	_run()

func _run() -> void:
	await get_tree().process_frame
	var opt := {}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	out = opt.get("out", "")
	Settings.volatile = true
	SaveFile.path = "user://film_topside.json"
	SaveFile.erase()
	Game.level_id = &"topside"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/topside/topside.tscn")
	for i in 20:
		await get_tree().physics_frame
	level = Game.level
	player = level.player
	player.invulnerable = true
	for name_ in str(opt.get("what", "wake")).split(","):
		if name_ != "wake" and Story.in_cutscene:
			Story.stop()
			await wait(0.5)
		var watched: Callable = Callable(self, name_)
		await watched.call()
		var began := Time.get_ticks_msec()
		for i in (WHAT[name_] as Array).size():
			await wait(maxf(0.01, WHAT[name_][i] - (Time.get_ticks_msec() - began) / 1000.0))
			await RenderingServer.frame_post_draw
			var picture := get_window().get_texture().get_image()
			picture.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			picture.save_jpg("%s/%s_%d.jpg" % [out, name_, i], 0.88)
			print("FILM %s %.1f at %s Biscuit %s %s" % [name_, WHAT[name_][i], player.global_position.snapped(Vector3.ONE * 0.1), level.biscuit.global_position.snapped(Vector3.ONE * 0.1) if level.biscuit else Vector3.ZERO, Biscuit.Do.keys()[level.biscuit.doing] if level.biscuit else "nowhere"])
	get_tree().quit()

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

## Stand on whatever is there and look at a point.
func stand(x: float, z: float, at: Vector3, y := INF) -> void:
	player.global_position = Vector3(x, (level._floor(x, z) if y == INF else y) + 0.1, z)
	player.velocity = Vector3.ZERO
	await wait(0.4)
	var to := at - player.view.aim_origin()
	player.view.yaw = atan2(-to.x, -to.z)
	player.view.pitch = atan2(to.y, Vector2(to.x, to.z).length())

func node(title: String) -> Node:
	return level.find_child(title, true, false)

func wake() -> void:
	pass

func rescue() -> void:
	var at: Vector3 = node("Trapped").global_position
	await stand(at.x - 3.0, at.z + 3.2, at + Vector3.UP * 0.4)
	Game.set_flag(&"topside_saddle")
	(node("Lift") as Interactable).use(player)

func turn() -> void:
	await stand(60.0, -91.9, Vector3(79, 25, 20), 41.7)
	Game.set_flag(&"puzzle_lens")

func kite() -> void:
	await stand(41.4, 101.5, Vector3(-5, 78, 18))
	(node("String") as Interactable).use(player)

func hole() -> void:
	for f: StringName in [&"puzzle_lens", &"topside_drill", &"topside_rope", &"topside_biscuit"]:
		Game.set_flag(f)
	await stand(3.6, 23.0, Vector3(-5, 45, 18))

func nellie() -> void:
	await stand(102.5, 20.5, Vector3(112, 0, 27))

func biscuit() -> void:
	Game.set_flag(&"topside_biscuit")
	level.biscuit.trap(false)
	await stand(62.0, 48.0, Vector3(64, 20, 40))
	level.biscuit.global_position = player.global_position + player.view.forward() * Vector3(3, 0, 3)
	level.biscuit.set_following(true)

## Face to face with one of the five, as you would be to talk.
func _meet(who: String) -> void:
	var mark: SurvivorMark = node(who)
	var at := mark.person.to_global(Vector3(0.3, 0, -2.0))
	if mark.pastime == "work":
		at = mark.person.to_global(Vector3(1.4, 0, 1.4))
	await stand(at.x, at.z, mark.global_position + Vector3.UP * 1.3)

func olwen() -> void:
	await _meet("Olwen")

func kit() -> void:
	await _meet("Kit")

func dobbs() -> void:
	await _meet("Dobbs")

func anselm() -> void:
	await _meet("Anselm")

func lamb() -> void:
	await _meet("Lamb")

func camp() -> void:
	await stand(104.5, 3.0, Vector3(98.5, 0.6, -12))
