extends SceneTree
# What the maps of the levels are drawn from, written as JSON for deep/tools/map/plan.py. See deep/tools/map/map.sh.
#   run.sh headless --script res://world/build/plan_dump.gd -- <folder> <level>... | body

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# The scripts of a level know the autoloads by name, and those are there from the first frame on.
	await process_frame
	var reader: Node = load("res://world/build/plan_read.gd").new()
	root.add_child(reader)
	var args := OS.get_cmdline_user_args()
	for id in args.slice(1):
		var data: Dictionary = reader.body() if id == "body" else await reader.level(id)
		var file := FileAccess.open(args[0].path_join(id + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		print("plan: %s read" % id)
	quit()
