extends Node
# Visits every level once in the finished program, for warm.sh: how long the screen is black, how smooth it is
# afterwards, and a picture of each.
var worst := 0.0
var last := 0
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if last: worst = maxf(worst, (now - last) / 1000.0)
	last = now
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var game := get_node("/root/Game")
	await get_tree().create_timer(4.0).timeout
	var seen: Array = []
	var places: Array = game.LEVELS.duplicate()
	# The two-player course, in the builds that have one.
	places.append(game.get_script().get_script_constant_map().get("COURSE", places[0]))
	for i: int in places.size():
		var id: StringName = places[i].id
		if id in seen: continue
		seen.append(id)
		worst = 0.0
		var from := Time.get_ticks_msec()
		game.start_level(id, i)
		while game._busy: await get_tree().process_frame
		var black := (Time.get_ticks_msec() - from) / 1000.0
		var frozen := worst / 1000.0
		await get_tree().create_timer(6.0).timeout
		get_node("/root/Story").stop()
		worst = 0.0
		await get_tree().create_timer(5.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("TOUR_SHOTS"), id])
		print("TOUR %s black %.1f s, longest still %.1f s, then worst frame %.0f ms, fps %d, video memory %d MB" % [id, black, frozen, worst, Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	game.to_title()
	await get_tree().create_timer(4.0).timeout
	print("TOUR DONE")
	get_tree().quit()
