extends SceneTree
# Goes into levels as the game does and says how long the picture stood still, and in which part of the way in.
#   run.sh render --disable-vsync --script res://tests/loading.gd -- [levels=l1_station,kettle] [still=0.25] [parts=1]
#   run.sh headless --script res://tests/loading.gd -- levels=kettle write=1      writes down in core/needs.json what this level's scripts ask for; one level at a time, after building it
# blind=1 draws nothing: where there is no graphics card, for what is not its doing.
# again=1 goes in twice, as after a death.
# still: only gaps longer than this many seconds are told one by one. parts=1 also names the nodes whose coming in or getting ready took long.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/loading_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	await load("res://tests/tidy.gd").up(self)
	quit()
