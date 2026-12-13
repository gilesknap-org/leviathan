extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.view.choices[0].pressed.emit()
	var deadline := Time.get_ticks_msec()+5000
	while not main.view.active:
		if Time.get_ticks_msec() > deadline:
			quit(1)
			return
		await process_frame
	await create_timer(1.4).timeout
	if main.args.has("--direct"):
		await process_frame
		# Close while delayed mouse capture is still pending.
		root.focus_entered.emit()
		root.close_requested.emit()
	else:
		main.view._open_settings()
		main.view.leave.pressed.emit()
		await process_frame
		if main.net.peer != null or main.view.active:
			quit(1)
			return
		main.view.leave.pressed.emit()
