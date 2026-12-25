extends SceneTree
# What appears in a fight must not hold up the picture. Makes each thing once with nothing of its kind about, as it is after a quiet
# minute, then again, and tells how much longer the picture took than an ordinary one. Fails above `most` milliseconds. An enemy of a kind
# that no fight in the level names is read from the disk, half a second: ask for those in a level that has them.
#   run.sh render --disable-vsync --script res://tests/pauses.gd -- [level=l1_station] [only=pool,glob] [rounds=3] [most=25]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/pauses_stage.gd").new()
	root.add_child(stage)
	var bad: int = await stage.play(OS.get_cmdline_user_args())
	print("PAUSES %d bad" % bad)
	quit(1 if bad else 0)
