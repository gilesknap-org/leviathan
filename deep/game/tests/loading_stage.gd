extends Node
# See loading.gd.

var opt := {levels = "", still = "0.25"}
var _before := 0
var _gaps: Array[Array] = []
var _part := "fade"
var _watching := false
var _last_node := 0
var _slow: Array[Array] = []

func play(args: PackedStringArray) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	if opt.has("blind"):
		RenderingServer.render_loop_enabled = false
	SaveFile.path = "user://loading_%d.json" % OS.get_process_id()
	if not opt.levels:
		opt.levels = ",".join(Game.LEVELS.filter(func(l: Dictionary) -> bool: return Game.has_level(l.id)).map(func(l: Dictionary) -> String: return l.id))
	Game.level_started.connect(func(_l: Node) -> void: _part = "first frames")
	if opt.has("write"):
		await _write(opt.levels)
		return
	if opt.has("parts"):
		get_tree().node_added.connect(_on_node)
	var list: Array = Array(opt.levels.split(","))
	if opt.has("again"):
		list = list.reduce(func(sum: Array, id: String) -> Array: return sum + [id, id], [])
	for id: String in list:
		_gaps.clear()
		_part = "read"
		_before = Time.get_ticks_usec()
		var from := _before
		_watching = true
		Game.level_states.erase(id)
		Game.checkpoint_id = ""
		await Game.enter_level(StringName(id))
		_watching = false
		var parts := {}
		var worst := 0.0
		for g in _gaps:
			worst = maxf(worst, g[1])
			parts[g[0]] = parts.get(g[0], 0.0) + g[1]
		print("LOAD %-12s %5.1f s in all, longest standstill %.2f s   %s" % [id, (Time.get_ticks_usec() - from) / 1e6, worst,
			"  ".join(parts.keys().map(func(k: String) -> String: return "%s %.1f" % [k, parts[k]]))])
		for g in _gaps:
			if g[1] > float(opt.still):
				print("     %.2f s in '%s' at %.1f s" % [g[1], g[0], g[2] - from / 1e6])
		if opt.has("parts"):
			_tell_slow()
	SaveFile.erase()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _watching:
		_gaps.append([_part, (now - _before) / 1e6, _before / 1e6])
		if _part == "first frames" and Game.level and Game.level.hud:
			_part = "warm"
	_before = now

## Coming into the tree and getting ready are one long frame. What passed between one node and the next is put down to the next.
func _on_node(node: Node) -> void:
	_blame(node, "in")
	if not node.is_node_ready():
		node.ready.connect(func() -> void: _blame(node, "ready"), CONNECT_ONE_SHOT)

func _blame(node: Node, what: String) -> void:
	var now := Time.get_ticks_usec()
	if _last_node and now - _last_node > 30000:
		_slow.append([(now - _last_node) / 1e6, "%s %s" % [node.name if not Game.level else str(Game.level.get_path_to(node)) if Game.level.is_ancestor_of(node) else str(node.name), what]])
	_last_node = Time.get_ticks_usec()

func _tell_slow() -> void:
	_slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for t in _slow.slice(0, 25):
		print("     %.2f s before %s" % [t[0], t[1]])
	_slow.clear()
	_last_node = 0

## What is in memory once the level has begun, and was not named by its own file nor there before.
func _write(id: String) -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Transit.NEEDS)) if FileAccess.file_exists(Transit.NEEDS) else {}
	all.erase(id)
	_store(all)
	var files := _files("res://")
	var before := {}
	for f in files:
		if ResourceLoader.has_cached(f):
			before[f] = true
	_with(Game.level_path(StringName(id)), before)
	var seen := {}
	get_tree().node_added.connect(func(node: Node) -> void:
		if node.scene_file_path:
			seen[node.scene_file_path] = true)
	await Game.enter_level(StringName(id))
	for i in 30:
		await get_tree().physics_frame
	# What is only drawn once beforehand, and without a screen is not
	for kind in Warmup._cast(Game.level):
		for f: String in ["res://enemies/%s.tscn" % kind, "res://models/creatures/%s.glb" % kind]:
			if ResourceLoader.exists(f):
				seen[f] = true
	Fx.warm(Game.level.player.global_position)
	await Game.level.player.arsenal.hands.warm()
	for f in files:
		if ResourceLoader.has_cached(f):
			seen[f] = true
	var needs: Array = seen.keys().filter(func(f: String) -> bool: return not before.has(f) and not f.begins_with("res://tests/"))
	# One that comes with another need not be named
	var brought := {}
	for f: String in needs:
		for other in ResourceLoader.get_dependencies(f):
			_with(_path_of(other), brought)
	needs = needs.filter(func(f: String) -> bool: return not brought.has(f))
	needs.sort()
	all[id] = needs
	_store(all)
	print("NEEDS %s: %d files" % [id, needs.size()])

func _store(all: Dictionary) -> void:
	var file := FileAccess.open(Transit.NEEDS, FileAccess.WRITE)
	file.store_string(JSON.stringify(all, "\t", true) + "\n")
	file.close()

func _path_of(dependency: String) -> String:
	var bits := dependency.split("::")
	return ResourceUID.get_id_path(ResourceUID.text_to_id(bits[0])) if bits[0].begins_with("uid://") and ResourceUID.has_id(ResourceUID.text_to_id(bits[0])) else bits[bits.size() - 1]

func _with(path: String, into: Dictionary) -> void:
	if into.has(path) or not ResourceLoader.exists(path):
		return
	into[path] = true
	for other in ResourceLoader.get_dependencies(path):
		_with(_path_of(other), into)

func _files(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(folder):
		if f.ends_with("/"):
			out.append_array(_files(folder + f))
		elif f.get_extension() not in ["gd", "gdshaderinc"]:
			out.append(folder + f)
	return out
