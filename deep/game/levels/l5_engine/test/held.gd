extends SceneTree
# run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/held.gd [-- x,y,z ...] : from the places where a walk was once held up, can one get on by keys alone, and does the walker (test/careful_bot.gd)? Four starts at each, one of them a fall.
# plain=1 asks the shared bot (tests/bot.gd) too. Ends with 1 if hands or the walker are held anywhere.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/held_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit(0 if stage.good else 1)
