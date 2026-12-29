extends SceneTree
# Run from deep using tools/gear/held.sh. Load the stage after the game autoloads.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var path := (get_script() as Script).resource_path.get_base_dir()
	var script: GDScript = load(path.path_join("held_stage.gd"))
	if not script or not script.can_instantiate():
		quit(1)
		return
	var stage: Node = script.new()
	root.add_child(stage)
	var ok: bool = await stage.capture(OS.get_cmdline_user_args())
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit(0 if ok else 1)
