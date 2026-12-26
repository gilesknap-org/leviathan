extends SceneTree
# One of the two games started by net.gd: <host|guest> <port> <rooms> <ticks of lag to allow> <acts>.

func _init() -> void:
	# Godot 4.7 frees what the sound thread may still be reading two frames after a sound has changed, and now and then falls over
	# it. Without a picture frames are short; this makes that rarer.
	Engine.max_fps = 60
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var side: Node = load(OS.get_cmdline_user_args()[4]).new()
	root.add_child(side)
	await side.play(OS.get_cmdline_user_args())
	print("DONE")
	side.queue_free()
	root.get_node(^"Coop").leave()
	await create_timer(0.3).timeout
	await load("res://tests/tidy.gd").up(self)
	quit(0)
