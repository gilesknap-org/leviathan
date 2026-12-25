class_name Transit extends CanvasLayer
# Fade to black between scenes, with a quiet loading mark.

var _cover := ColorRect.new()
var _mark := ColorRect.new()

func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover.color = Color.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.modulate.a = 0.0
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	_mark.color = Color("d8923a")
	_mark.size = Vector2(0, 2)
	_mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_mark.position = Vector2(96, -96)
	_cover.add_child(_mark)

func close(time: float) -> void:
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	await create_tween().tween_property(_cover, "modulate:a", 1.0, time).finished

func open(time: float) -> void:
	_mark.size.x = 0.0
	await create_tween().tween_property(_cover, "modulate:a", 0.0, time).finished
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE

func load_scene(path: String) -> PackedScene:
	# One loading thread, not several: with several, two of them could load the same rock at once, and Godot crashed.
	# Without a screen there is nothing to keep moving, so it loads in one go.
	if DisplayServer.get_name() == "headless" or ResourceLoader.load_threaded_request(path) != OK:
		return load(path)
	var progress := []
	while ResourceLoader.load_threaded_get_status(path, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_mark.size.x = lerpf(_mark.size.x, 240.0 * progress[0], 0.2)
		await get_tree().process_frame
	return ResourceLoader.load_threaded_get(path)
