class_name CoopBuild
# A short name for exactly this version of the game: a digest of its scripts, and of the names
# and sizes of its levels. Two copies that would disagree about the world get different names.

const CODE: Array[String] = ["res://core", "res://enemies", "res://coop", "res://world", "res://levels"]
static var _id := ""

static func id() -> String:
	if _id.is_empty():
		var hash_ := HashingContext.new()
		hash_.start(HashingContext.HASH_SHA256)
		for dir in CODE:
			_eat(hash_, dir)
		# In a finished game the levels are packed under other names and not read above. release.sh says which build it is.
		if FileAccess.file_exists("res://build.txt"):
			hash_.update(FileAccess.get_file_as_bytes("res://build.txt"))
		_id = hash_.finish().hex_encode().left(8)
	return _id

static func _eat(hash_: HashingContext, dir: String) -> void:
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file)
		if file.get_extension() in ["gd", "gdc", "json", "tres", "tscn"]:
			# A Windows checkout has other line ends.
			var bytes := FileAccess.get_file_as_bytes(path)
			var text := bytes if file.ends_with(".gdc") else bytes.get_string_from_utf8().replace("\r", "").to_utf8_buffer()
			hash_.update((file + ":").to_utf8_buffer())
			if text:
				hash_.update(text)
	for sub in DirAccess.get_directories_at(dir):
		if sub not in ["test", "tests"]:
			_eat(hash_, dir.path_join(sub))
