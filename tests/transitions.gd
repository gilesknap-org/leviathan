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
		print(i," scene mounted")
	main.queue_free()
	host.free()
	await create_timer(.4).timeout
	quit()
