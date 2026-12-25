class_name EngineLater
# Reads what is not needed yet on another thread while the game goes on, so that the level starts sooner. One after another.

static var _busy := false

## The scene in this file, some moments from now, or null.
static func fetch(path: String) -> PackedScene:
	if ResourceLoader.has_cached(path):
		return load(path)
	var tree := Engine.get_main_loop() as SceneTree
	while _busy:
		await tree.process_frame
	if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path) != OK:
		return null
	_busy = true
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	_busy = false
	return ResourceLoader.load_threaded_get(path)
