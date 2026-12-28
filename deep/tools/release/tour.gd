extends Node
# Visits every level once in the finished program, for warm.sh: how long the screen is black, how smooth it is
# afterwards, a picture of each, and whether that picture has a fault that no healthy one has (faults.gd).
const Faults := preload("faults.gd")
var worst := 0.0
var last := 0
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if last: worst = maxf(worst, (now - last) / 1000.0)
	last = now
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var game := get_node("/root/Game")
	# No window manager here to make a full screen of it
	var window := get_window()
	window.mode = Window.MODE_WINDOWED
	window.borderless = true
	window.size = DisplayServer.screen_get_size()
	window.position = Vector2i.ZERO
	await get_tree().create_timer(4.0).timeout
	var set_to: Dictionary = get_node("/root/Settings").values
	print("TOUR picture %s, quality %s, resolution %s" % [get_viewport().get_texture().get_size(), set_to.quality, set_to.resolution])
	# TOUR_ONLY=l2_workings,... for a build in which only those are new
	var only := OS.get_environment("TOUR_ONLY").split(",", false)
	var seen: Array = []
	var places: Array = game.LEVELS.duplicate()
	# The two-player course, in the builds that have one.
	places.append(game.get_script().get_script_constant_map().get("COURSE", places[0]))
	for i: int in places.size():
		var id: StringName = places[i].id
		if id in seen or only and String(id) not in only: continue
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
		var still := worst
		var fps := Engine.get_frames_per_second()
		await _look(id)
		print("TOUR %s black %.1f s, longest still %.1f s, then worst frame %.0f ms, fps %d, video memory %d MB" % [id, black, frozen, still, fps, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	game.to_title()
	await get_tree().create_timer(4.0).timeout
	print("TOUR DONE")
	get_tree().quit()

## The dearest settings at full size, where colours that are not numbers show first: the edges are smoothed by MSAA only there.
func _look(id: StringName) -> void:
	var settings := get_node("/root/Settings")
	var before: Dictionary = settings.values.duplicate()
	var dearest: Dictionary = settings.PRESETS[3]
	settings.values.merge(dearest, true)
	settings.values.resolution = 1.0
	for key: StringName in [&"quality", &"antialiasing"]: settings._apply(key)
	var layers := get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l: CanvasLayer) -> bool: return l.visible)
	for l: CanvasLayer in layers: l.visible = false
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture.save_png("%s/%s_ultra.png" % [OS.get_environment("TOUR_SHOTS"), id])
	var said: String = Faults.of(picture)
	print("TOUR %s picture %s" % [id, "FAULTY: " + said if said else "fine"])
	for l: Variant in layers:
		if is_instance_valid(l): l.visible = true
	settings.values = before
	for key: StringName in [&"quality", &"antialiasing"]: settings._apply(key)
