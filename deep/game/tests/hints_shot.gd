extends SceneTree
# Pictures of what tells a player how things are done: SIZE=1920x1080 run.sh render --script res://tests/hints_shot.gd -- out=<folder> [pad=1]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/hints_shot_stage.gd").new()
	root.add_child(stage)
	var opt := {}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	await stage.shoot(opt)
	quit()
