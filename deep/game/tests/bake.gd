extends SceneTree
# Bake a level's navigation once and save it beside the scene: run.sh bake res://levels/x/x.tscn

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var tool: Node = load("res://tests/bake_stage.gd").new()
	root.add_child(tool)
	quit(await tool.bake(OS.get_cmdline_user_args()[0]))
