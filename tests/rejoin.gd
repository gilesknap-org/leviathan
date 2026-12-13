extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var net: Node = main.net
	var view: Node = main.view
	net.story = true
	net.present = 3
	net.role = 1
	net.enter(net.Campaign.REGIONS.find("tide"))
	var state = net.passage
	state.stage = 2
	state.equipment = 3
	state.running = true
	state.elapsed = 1700
	state.water = int(state.CAPACITY * .90)
	net.positions = PackedVector2Array([Vector2(-6,-98),Vector2(1.5,-98)])
	net.predicted = net.positions[1]
	view.play()
	await process_frame
	var area = view.echoes
	assert(area.caption().begins_with("Silence"))
	assert(area.pumps[1].visible and area.pumps[1].no_depth_test)
	for i in 6:
		await process_frame
		assert(view.camera.position.y > area.flood.position.y + .09)
	if OS.get_environment("FLOOD_CAPTURE") != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("FLOOD_CAPTURE"))
	state.running = false
	state.water = 0
	for i in 12:
		await process_frame
		assert(view.camera.position.y > area.flood.position.y + .09)
	state.stage = 3
	state.records = 1
	view._note(1)
	view._enter_region()
	await process_frame
	assert(view.echoes.caption().begins_with("The city"))
	net.enter(net.Campaign.REGIONS.find("horizon"))
	net.passage.stage = 2
	net.passage.cycle = 3
	net.passage.shield = 2
	net.predicted = net.positions[1]
	await process_frame
	await process_frame
	assert(view.echoes.caption().begins_with("The warden"))
	net.passage.stage = 3
	net.passage.song = 2
	view._note(0)
	assert(view.instruments.sounders[0].pitch_scale > 1.2)
	await process_frame
	view.echoes.request_hint()
	net.passage.song = 6
	net.passage.home = 1
	await process_frame
	await process_frame
	view.echoes.request_hint()
	assert(view.echoes.caption() == "Listen.")
	net.enter(net.Campaign.REGIONS.find("loom"))
	await process_frame
	await process_frame
	for i in 3:
		view.echoes.request_hint()
	net.passage.pressed ^= 1
	await process_frame
	await process_frame
	assert(view.echoes.caption().is_empty() and view.echoes.hint == 2)
	net.enter(net.Campaign.REGIONS.find("aerie"))
	await process_frame
	await process_frame
	# The last unreliable snapshot still shows Mid when High arrives.
	net.positions[0] = net.passage.string_at(0,0,1)
	net._chime(0,2)
	assert(is_equal_approx(view.instruments.sounders[0].pitch_scale,pow(2.,7./12.)))
	main.queue_free()
	await create_timer(.3).timeout
	print("Flood camera and rejoin checks passed")
	quit()
