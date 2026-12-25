extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/peek.gd -- <node name>... : what stands under a node, where, and whether it shows.

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var level: Node = (load("res://levels/l5_engine/l5_engine.tscn") as PackedScene).instantiate()
	level.set("viewing", true)
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	for i in 10:
		await process_frame
	for id in OS.get_cmdline_user_args():
		var top := level.find_child(id, true, false)
		print("PEEK %s -> %s" % [id, top])
		if top:
			for n: Node in [top] + top.find_children("*", "Node3D", true, false).slice(0, 60):
				var at := n as Node3D
				print("PEEK   %s %s at %s shows %s" % [n.name, n.get_class(), at.global_position.snapped(Vector3.ONE * 0.1), at.is_visible_in_tree()])
	quit()
