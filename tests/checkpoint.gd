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
	var previous := ["passage","grove","prism","loom","tide","horizon"]
	for i in previous.size():
		var expected := Campaign.REGIONS.find(previous[i])
		host.peer.close()
		host.free()
		file.set_value("station","chapter",i)
		file.set_value("station","region",previous[i])
		file.set_value("station","passage",Campaign.create(expected).snapshot())
		assert(file.save(path)==OK)
		host = Session.new()
		host.story = true
		root.add_child(host)
		host.serve(path,0,false,"127.0.0.1")
		assert(host.peer != null and host.chapter == expected)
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
	host.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Legacy import and campaign disk checkpoints passed")
	quit()
