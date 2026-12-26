extends SceneTree
# Goes into levels as the game does and says how long the picture stood still, and in which part of the way in.
#   run.sh render --disable-vsync --script res://tests/loading.gd -- [levels=l1_station,kettle] [still=0.25] [parts=1]
# write=<folder> writes down what one level asks for; tools/needs.sh does that for all.
# blind=1 draws nothing: where there is no graphics card. Without a screen nothing is read ahead, so the time is mostly that of reading files.
# shots=<folder> saves a few pictures of the loading screen.
# again=1 goes in twice, as after a death.
# still: only gaps longer than this many seconds are told one by one. parts=1 also names the nodes and scripts that took long
# in the picture in which the level comes in, and the files that were only read then.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/loading_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	await load("res://tests/tidy.gd").up(self)
	quit()
