extends SceneTree
# What the Kettle looks like to whoever comes in: the same places each time, through the player's own eyes, without words on
# the picture. tools/kettle/views.sh runs it.
#   run.sh render --fixed-fps 60 --script res://levels/kettle/test/views.gd -- out=<folder> [visit=1] [only=door,back] [lamp=0]
#   lamp=2 is the other player's headlamp as well, from beside
#   cost=1   no pictures: the graphics card's time for each of them, in milliseconds (without --fixed-fps, at SIZE=3840x2160)

## Where the feet are, and what is looked at.
const VIEWS := {
	door = [Vector3(3.0, 0, 9.6), Vector3(5.0, 1.3, 1.5)],			# the first sight of it, on the threshold
	outside = [Vector3(3.15, 0, 12.7), Vector3(3.3, 1.4, 5.0)],		# cold concrete, and a warm room behind a steel door
	hatch = [Vector3(1.9, 0, 2.2), Vector3(3.9, 1.3, -1.5)],
	kit = [Vector3(11.0, 0.6, 5.9), Vector3(13.1, 1.35, 3.9)],
	chairs = [Vector3(10.2, 0.6, 3.4), Vector3(13.6, 1.3, 7.2)],
	back = [Vector3(4.2, 0, 5.4), Vector3(2.9, 1.3, 10.1)],			# turned round: the inside of the door
	shut = [Vector3(3.3, 0, 7.6), Vector3(2.9, 1.1, 10.1)],			# and with the door shut
	bunks = [Vector3(-2.6, 0, 6.9), Vector3(-6.96, 1.5, 6.6)],		# the way to the cable car, and what its signs say
	car_sign = [Vector3(-5.4, 0, 7.2), Vector3(-6.7, 1.75, 6.0)],
	car = [Vector3(-7.5, 0, 6.9), Vector3(-11.1, 1.2, 6.6)],
	car_back = [Vector3(-8.6, 0, 7.0), Vector3(-6.0, 1.3, 6.6)],
	staff_door = [Vector3(10.8, 0.6, 2.6), Vector3(10.8, 1.9, 0.0)],	# and to the stairs
	stairs = [Vector3(10.8, 0.6, -3.6), Vector3(10.9, 2.2, -8.0)],
	stairs_back = [Vector3(10.8, 0.6, -7.2), Vector3(10.8, 1.9, 0.0)],
	marks = [Vector3(1.0, 0, 7.67), Vector3(0.02, 1.9, 7.67)],		# both players' height marks, with lamp=0, 1 and 2
	# Where one stands to work Kit's charts: every corner of the sheets has to be seen. The third number is the height of the eyes.
	board = [Vector3(12.26, 0.6, 3.1), Vector3(13.4, 1.8, 3.1)],
	board_left = [Vector3(12.26, 0.6, 2.5), Vector3(13.4, 1.8, 3.1)],
	board_right = [Vector3(12.26, 0.6, 3.7), Vector3(13.4, 1.8, 3.1)],
	board_moss = [Vector3(12.26, 0.6, 3.1), Vector3(13.4, 1.8, 3.1), 1.686],
}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/kettle/test/views_stage.gd").new()
	root.add_child(stage)
	await stage.take(OS.get_cmdline_user_args(), VIEWS)
	quit()
