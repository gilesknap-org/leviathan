extends SceneTree
# Whoever gets lost in the arcade's fight: run.sh headless --fixed-fps 60 --script res://levels/heights/test/strays.gd [-- in skitter host]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/heights/test/strays_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit(1 if stage.bad else 0)
