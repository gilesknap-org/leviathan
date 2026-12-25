extends "res://levels/induction/tests/course.gd"
# Two games that draw, for what can only be judged by eye: the hint that knows somebody is hanging, and the photograph.
#   run.sh render --script res://coop/puzzles/tests/net.gd -- acts=res://levels/induction/tests/look.gd rooms=line+end show=<folder> most=1500

func play(args: PackedStringArray) -> void:
	patience = 500.0
	Settings.volatile = true
	Settings.put(&"fullscreen", false)
	Settings.put(&"quality", 0)
	await super(args)

func _save(what: String) -> void:
	await _wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("PICTURES").path_join("%s_%s.png" % ["host" if hosting else "guest", what]))
	print("      saved ", what)

func _wait(time: float) -> void:
	await get_tree().create_timer(time, true, false, true).timeout

func _coach() -> InductionCoach:
	return course.hud._root.get_children().filter(func(n: Node) -> bool: return n is InductionCoach)[0]

func _play_line() -> bool:
	var room: Node3D = plays.room
	var a := plays.a
	var b := plays.b
	await plays.go(a, [Vector3(-2.6, 0, -2.6)])
	await plays.use(a, room.counter.use)
	if not plays.check(await plays.until(func() -> bool: return course.line != null and LineTool.of(a.player) != null, 2.0), "no Line was handed out"):
		return false
	await plays.ticks(10 + plays.lag)
	await plays.go(a, [Vector3(0, 0, room.LIP + 1.6)])
	await plays.go(b, [Vector3(1.2, 0, room.LIP + 0.8)])
	if not await plays._hang_from_gantry(a, b, 0.4, room.LIP, 3.0):
		return false
	var coach := _coach()
	coach._now = "unclip"
	coach._left = 60.0
	coach._show()
	var told := func() -> String: return " ".join(coach.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	plays.check(coach._with_hanging, "nobody hangs, says the hint")
	print("      hanging: ", told.call())
	await _save("hint_hanging")
	if not plays.check(await plays.haul_in(a, b, Vector3.BACK, 0.0), "not hauled up: %s" % plays.at(b)):
		return false
	await plays.until(func() -> bool: return not coach._hanging(), 3.0)
	coach._left = 60.0
	await _wait(1.0)
	plays.check(not coach._with_hanging, "still says somebody hangs")
	print("      standing: ", told.call())
	await _save("hint_standing")
	coach._left = 0.0
	return true

func _seen() -> void:
	await _wait(3.0)
	await _save("certificate")
	if InductionPhoto.picture:
		InductionPhoto.picture.get_image().save_png(OS.get_environment("PICTURES").path_join("%s_photo.png" % ("host" if hosting else "guest")))
	_say(InductionPhoto.picture != null, "the photograph came out")
