extends SceneTree

func _init() -> void:
	_play.call_deferred()

func _play() -> void:
	await process_frame
	var file := OS.get_cmdline_user_args()[0]
	var stage: Node = load(file).new()
	root.add_child(stage)
	await stage.run()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
