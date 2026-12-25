extends "res://world/build/views.gd"
# views.gd with the clock moved on: ... -- heights <build dir> "pattern tokens=2 suffix=_dusk"

func _run() -> void:
	await process_frame
	var n := 0
	for a in OS.get_cmdline_user_args():
		for word in a.split(" ", false):
			if word.begins_with("tokens="):
				n = int(word.get_slice("=", 1))
	for t: StringName in [&"heights_token_arcade", &"heights_token_golf", &"heights_token_lake"].slice(0, n):
		root.get_node("Game").set_flag(t)
	await super()
