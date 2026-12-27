extends SceneTree
# A bot plays the level from arrival to exit and reports. run.sh headless --fixed-fps 60 --script res://levels/l1_station/test/playthrough.gd --
#   from=0 to=99     steps of walk_stage.gd to play (the ones before `from` are granted)
#   calm=1           the player cannot be hurt: tests the route, not the fights
#   falls=1          no walk: put the player over every deep drop instead (falls.gd)
#   rooms=1          no walk: the real puzzle rooms, their doorways and the thaw (rooms.gd)
#   siege=1          no walk: an enemy lost in the rock comes back to the pump hall (siege.gd)
#   post=1           no walk: the first listening post is no part of the gallery (post.gd)
#   wedge=1          no walk: why the walker stops at a place (wedge.gd)
#   pair_falls=1     no walk: 500 falls into the shaft as two have it (pair_falls.gd)
#   skill=average    or competent       seed=1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var which := "walk_stage"
	for other: String in ["falls", "pair_falls", "wedge", "siege", "rooms", "post"]:
		if other + "=1" in args:
			which = other
	var stage: Node = load("res://levels/l1_station/test/%s.gd" % which).new()
	root.add_child(stage)
	await stage.play(args)
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
