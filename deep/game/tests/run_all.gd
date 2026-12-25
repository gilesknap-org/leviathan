extends SceneTree
# Runs every res://tests/test_*.gd and campaign.gd (or the names given). Each extends Node, does its
# work in `func run() -> Array[String]` (may await) and returns failure messages.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var names := OS.get_cmdline_user_args()
	var failed := 0
	for title in names:
		if title != "campaign" and not FileAccess.file_exists("res://tests/test_%s.gd" % title):
			print("FAIL ", title, ": no such test")
			failed += 1
	for file in DirAccess.get_files_at("res://tests"):
		if not file.ends_with(".gd") or not (file.begins_with("test_") or file == "campaign.gd"):
			continue
		var title := file.trim_prefix("test_").trim_suffix(".gd")
		if names and title not in names:
			continue
		var script: GDScript = load("res://tests/" + file)
		if not script or not script.can_instantiate():
			print("FAIL ", title, ": does not compile")
			failed += 1
			continue
		var node: Node = script.new()
		root.add_child(node)
		var problems: Array = await node.run()
		node.queue_free()
		# A level that a suite went to would lie on top of the next suite's own
		if current_scene:
			unload_current_scene()
		await process_frame
		if problems:
			failed += 1
			for p in problems:
				print("FAIL ", title, ": ", p)
		else:
			print("ok   ", title)
	print("FAILED %d" % failed if failed else "ALL PASSED")
	await load("res://tests/tidy.gd").up(self)
	quit(1 if failed else 0)
