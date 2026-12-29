extends SceneTree
# What a flare is worth against skitters, measured: whoever stands close to it is not attacked while it burns, though they do
# come into its light, on walls above all. How near they come, how long they are inside, and what it costs whoever stands in it, while it
# burns and in the 12 s after.
#   run.sh headless --fixed-fps 60 --script res://tests/flare_light.gd -- [hard=1] [stand=0+4+8] [seed=1] [count=5]
# stand: metres between the player and the flare, one after the other

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/flare_light_stage.gd").new()
	root.add_child(stage)
	var o := {hard = "1", stand = "0", seed = "1", count = "5"}
	for arg in OS.get_cmdline_user_args():
		o[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	for stand: String in o.stand.split("+"):
		await stage.measure(int(o.hard), float(stand), int(o.seed), int(o.count))
	quit()
