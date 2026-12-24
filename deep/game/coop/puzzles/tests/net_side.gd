extends SceneTree
# One of the two games started by net.gd: <host|guest> <port> <rooms> <ticks of lag to allow>.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var side: Node = load("res://coop/puzzles/tests/net_acts.gd").new()
	root.add_child(side)
	await side.play(OS.get_cmdline_user_args())
	print("DONE")
	side.queue_free()
	root.get_node(^"Coop").leave()
	await create_timer(0.3).timeout
	await load("res://tests/tidy.gd").up(self)
	quit(0)
