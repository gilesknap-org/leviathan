extends SceneTree

const Session = preload("res://session.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var host := Session.new()
	host.story = true
	var client: Session = main.net
	client.story = true
	client.role = 1
	client.present = 3
	client.predicted = client.positions[1]
	main.view.play()
	for i in Campaign.REGIONS.size():
		host.enter(i)
		client.unpack(host.packet())
		client.positions = host.positions.duplicate()
		client.predicted = client.positions[1]
		await process_frame
		await process_frame
		assert(main.view.visible_region == i)
		assert(main.view.echoes.is_inside_tree())
		assert(client.passage.snapshot() == host.passage.snapshot())
		main.view.echoes.request_hint()
		await process_frame
		if Campaign.REGIONS[i] == "prism":
			var view: Node = main.view
			view.locate_until = Time.get_ticks_msec()+5000
			view.partner.position = view.camera.position + Vector3(16,0,1)
			view._locate(0)
			assert(view.locator.visible and not view.locator.get_rect().intersects(view.echoes.hud_obstacle()))
			var area: Node = view.echoes
			var game = client.passage
			var blocked := Vector2(13.4,-12.0)
			assert(area.prompt(PackedVector2Array([Vector2.ZERO,blocked]),"E").contains("Call"))
			area.attempted(blocked)
			assert(area.caption().contains("reef"))
			game.stage = 1
			game.cell[1] = 2
			game.eggs[1] = 2
			area.update(.1,client.positions)
			area.request_hint()
			assert(area.caption().contains("egg 1"))
			game.stage = 3
			area.update(.1,client.positions)
			assert(not area.chart.visible)
		print(i," scene mounted")
	main.queue_free()
	host.free()
	await create_timer(.4).timeout
	quit()
