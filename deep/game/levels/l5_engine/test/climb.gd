extends SceneTree
# run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/climb.gd -- x,y,z x,y,z : a player with no enemies about walks the way there. Prints where they are held up and what is in front.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/climb_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
