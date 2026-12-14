extends SceneTree

const Session = preload("res://session.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var file := ConfigFile.new()
	var path := "user://legacy-%s.cfg" % OS.get_process_id()
	var host := Session.new()
	host.story = true
	root.add_child(host)
	host.passage.counts[0] = 2
	file.set_value("station","story",true)
	file.set_value("station","passage",host.passage.snapshot().slice(0,12))
	file.set_value("roles","0","a".repeat(32))
	assert(file.save(path)==OK)
	host.serve(path,0,false,"127.0.0.1")
	assert(host.peer != null)
	assert(host.passage.counts[0]==2 and host.keys[0]=="a".repeat(32))
	var upgraded := ConfigFile.new()
	assert(upgraded.load(path) == OK)
	assert(upgraded.get_value("station","checkpoint") == host.passage.save_state())
	assert(not upgraded.has_section_key("station","passage"))
	var alpha := ["passage","grove","loom","tide","horizon"]
	for i in alpha.size():
		var expected := Campaign.REGIONS.find(alpha[i])
		host.peer.close()
		host.free()
		file.set_value("station","chapter",i)
		file.set_value("station","passage",Campaign.create(expected).snapshot())
		assert(file.save(path)==OK)
		host = Session.new()
		host.story = true
		root.add_child(host)
		host.serve(path,0,false,"127.0.0.1")
		assert(host.peer != null and host.chapter == expected)
	var six := ["passage","grove","prism","loom","tide","horizon"]
	var eight := ["passage","grove","prism","aerie","loom","tide","resonance","horizon"]
	var nine := ["passage","grove","prism","aerie","loom","clock","tide","resonance","horizon"]
	var ten := ["passage","grove","prism","aerie","cochlea","loom","clock","tide","resonance","horizon"]
	assert(Campaign.ROUTE.back() == "wake" and not Campaign.ROUTE.has("horizon"))
	var nineteen := ["passage","grove","prism","aerie","wing","silk","whistle","cochlea",
		"loom","clock","eclipse","highstreet","tide","lowstreet","berth","springs","resonance","helm","wake"]
	var current := nineteen.duplicate()
	current.insert(2,"rain")
	assert(Campaign.ROUTE == current)
	for previous in [six,eight,nine,ten,nineteen]:
		for i in previous.size():
			var expected := Campaign.REGIONS.find(previous[i])
			host.peer.close()
			host.free()
			file.set_value("station","chapter",i)
			file.set_value("station","region",previous[i])
			var prior := Campaign.create(expected)
			if previous[i] == "horizon":
				prior.stage = 3
				prior.song = 4
			file.set_value("station","passage",prior.snapshot())
			assert(file.save(path)==OK)
			host = Session.new()
			host.story = true
			root.add_child(host)
			host.serve(path,0,false,"127.0.0.1")
			assert(host.peer != null and host.chapter == expected)
			if previous[i] == "horizon":
				assert(host.final_region() and host.passage.song == 4)
	# The same flight number can be an old third puzzle or the new exit.
	for stage in [1,3]:
		host.close_session()
		host.free()
		var state := PackedInt32Array([stage,2,5 if stage == 1 else 0,0,3,0,4,4])
		file.set_value("station","chapter",4)
		file.set_value("station","region","loom")
		file.set_value("station","passage",state)
		assert(file.save(path) == OK)
		host = Session.new()
		host.story = true
		root.add_child(host)
		host.serve(path,0,false,"127.0.0.1")
		assert(host.peer != null and host.passage.snapshot() == state)
		assert(host.passage.flights == (6 if stage == 1 else 2))

	# A turn in progress settles on disk, while connected peers see it animate.
	host.enter(Campaign.REGIONS.find("clock"))
	var clock = host.passage
	clock.turning[0] = 18
	var wire := host.packet(123)
	var expected_clock: PackedInt32Array = clock.save_state()
	assert(host._save())
	assert(host.packet(123) == wire and clock.turning[0] == 18)
	host.close_session()
	host.free()
	host = Session.new()
	host.story = true
	root.add_child(host)
	host.serve(path,0,false,"127.0.0.1")
	assert(host.peer != null and host.passage.snapshot() == expected_clock)
	var before := host._progress()
	host.passage.refuge[0] = host.passage.HUB
	assert(host._progress() != before)
	for i in Campaign.REGIONS.size():
		host.enter(i)
		assert(host._save())
		host.peer.close()
		host.free()
		host = Session.new()
		host.story = true
		root.add_child(host)
		host.serve(path,0,false,"127.0.0.1")
		assert(host.peer!=null and host.chapter==i and host.keys[0]=="a".repeat(32))
		assert(host.positions==host.passage.checkpoint())
		assert(host.final_region() == (Campaign.REGIONS[i] in ["wake","horizon"]))
		if host.passage.has_method("progress"):
			assert(host._progress() == host.passage.progress())
	host.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Legacy import and campaign disk checkpoints passed")
	quit()
