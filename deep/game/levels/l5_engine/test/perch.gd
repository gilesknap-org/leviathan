extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/perch.gd -- x,y,z ... : put down there, can one walk or jump off it in any of eight directions, to where a way leads back to the balcony?

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/perch_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
