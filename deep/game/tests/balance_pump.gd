extends SceneTree
# The pump hall of Station Nine with a bot, from what a player has there. Changes no game file:
#   run.sh headless --fixed-fps 60 --script res://tests/balance_pump.gd -- [runs=20] [from=0] [skill=average,competent,wild]
#       [tune=enemy_damage:1.1,stalker.enemy_damage:1.0] [boxes=1] [without=RivetsPump4,InjectorPump2] [health=100] [kit=12+28] [injectors=1] [name=today] [out=rows.jsonl]
#   With arena=<mix;mix> the fights are those of balance_stage.gd, under the same `tune`.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var opt := {tune = ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1]
	if opt.tune and not _tune(opt.tune):
		quit(1)
		return
	var stage: Node
	if opt.has("arena"):
		stage = load("res://tests/balance_stage.gd").new()
		root.add_child(stage)
		await stage.report(PackedStringArray(OS.get_cmdline_user_args()) + PackedStringArray(["mix=" + opt.arena]))
	else:
		stage = load("res://tests/balance_pump_stage.gd").new()
		root.add_child(stage)
		await stage.report(opt)
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()

## Other numbers for Standard, in memory only.
func _tune(text: String) -> bool:
	var script := load("res://core/tuning.gd") as GDScript
	var blocks := script.source_code.split("\n\t{\n")
	for item in text.split(","):
		var key := item.get_slice(":", 0)
		var number := item.get_slice(":", 1)
		var search := RegEx.new()
		if "." in key:
			search.compile("(\\t%s = \\{.*?\\b%s = \\[[\\d.]+, )[\\d.]+" % [key.get_slice(".", 0), key.get_slice(".", 1)])
			blocks[3] = search.sub(blocks[3], "${1}" + number)
		else:
			search.compile("(\\b%s = )[\\d.]+" % key)
			blocks[2] = search.sub(blocks[2], "${1}" + number)
	script.source_code = "\n\t{\n".join(blocks)
	if script.reload(true) != OK:
		return false
	var tuning: Variant = script
	tuning.difficulty = 1
	for item in text.split(","):
		var key := item.get_slice(":", 0)
		var got: float = tuning.value(StringName(key.get_slice(".", 1)), StringName(key.get_slice(".", 0))) if "." in key else tuning.value(StringName(key))
		if not is_equal_approx(got, float(item.get_slice(":", 1))):
			printerr("%s is %s" % [item, got])
			return false
	return true
