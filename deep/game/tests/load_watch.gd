extends ResourceFormatLoader
# Put in front of the engine's own loaders, it hears of every file that is read and not in memory yet. It reads none itself.

var heard: Array[String] = []
var on := false

func _get_recognized_extensions() -> PackedStringArray:
	return ResourceLoader.get_recognized_extensions_for_type("")

func _recognize_path(path: String, _type: StringName) -> bool:
	if on and OS.get_thread_caller_id() == OS.get_main_thread_id() and path not in heard:
		heard.append(path)
	return false
