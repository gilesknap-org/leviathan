extends SceneTree
# Puts what deep/tools/map/plan.py drew into res://levels/<id>/plan.res.
#   run.sh headless --script res://world/build/plan_pack.gd -- <folder> <level>...

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	for id in args.slice(1):
		if id == "body":
			continue
		var data: Dictionary = whole(JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join(id + ".plan.json"))))
		var plan := LevelPlan.new()
		plan.id = id
		plan.title = data.title
		plan.printed = data.paper == "plan"
		plan.cell = data.cell
		plan.start = data.start
		for part: String in ["storeys", "patches", "ways", "doors", "zones", "secrets", "rooms"]:
			plan.set(part, data[part])
		for run: Array in data.runs:
			plan.runs.append_array(run)
		plan.pictures = FileAccess.get_file_as_bytes(args[0].path_join(id + ".plan.bin"))
		var path := "res://levels/%s/plan.res" % id
		var err := ResourceSaver.save(plan, path, ResourceSaver.FLAG_COMPRESS)
		print("plan: %s %s, %d kB" % [path, error_string(err), FileAccess.get_file_as_bytes(path).size() / 1024])
	quit()

## JSON knows no whole numbers.
static func whole(value: Variant) -> Variant:
	if value is Dictionary:
		for key: String in value:
			value[key] = whole(value[key])
	elif value is Array:
		for i in value.size():
			value[i] = whole(value[i])
	elif value is float and value == floorf(value):
		return int(value)
	return value
