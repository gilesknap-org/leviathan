extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/press.gd [-- part of a name] : can everything with a key prompt be worked from a real standing place, by pressing the key?

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/press_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
