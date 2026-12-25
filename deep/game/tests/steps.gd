extends SceneTree
# Changes the resolution of the world while the picture is on, as "Automatic" does in the middle of a game, and fails if a picture is
# much brighter than its neighbours, or if the mist is thinner after the change than before it.
#   SIZE=3840x2160 run.sh render --fixed-fps 60 --disable-vsync --script res://tests/steps.gd -- [levels=l1_station,l5_engine] [out=<folder for pictures>]
#   prove=1   first shows the fault: the same changes with the grid of the mist as it was, see world/quality.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/steps_stage.gd").new()
	root.add_child(stage)
	var bad: int = await stage.play(OS.get_cmdline_user_args())
	print("STEPS %d bad" % bad)
	quit(1 if bad else 0)
