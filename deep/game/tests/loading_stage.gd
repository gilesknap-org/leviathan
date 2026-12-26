extends Node
# See loading.gd.

var opt := {levels = "", still = "0.25"}
var _before := 0
var _gaps: Array[Array] = []
var _part := "fade"
var _watching := false
## Within one picture: what had been reached, and when.
var _marks: Array[Array] = []
var _last_node := 0
var _slow: Array[Array] = []
## Seconds under each child of the level.
var _branches := {}
## The picture in which the level comes in, until it is drawn, and what passed in it after the last node.
var _entering := false
var _tail := 0.0
var _watch := preload("load_watch.gd").new()
## Seconds, and nodes, under each script: the nearest one at or above the node.
var _scripts := {}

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
		ResourceLoader.add_resource_format_loader(_watch, true)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		_marks.append(["scripts", Time.get_ticks_usec()])
		if _entering:
			_tail = (Time.get_ticks_usec() - _last_node) / 1e6
			_entering = false
			_watch.on = false)
	RenderingServer.frame_post_draw.connect(func() -> void: _marks.append(["drawing", Time.get_ticks_usec()]))
	get_tree().physics_frame.connect(func() -> void: _marks.append(["between", Time.get_ticks_usec()]))
	get_tree().process_frame.connect(func() -> void: _marks.append(["physics", Time.get_ticks_usec()]))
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
		var often := _gaps.filter(func(g: Array) -> bool: return g[1] > 0.1).size()
		print("     %d pictures, %d of them over 0.1 s" % [_gaps.size(), often])
		for g in _gaps:
			if g[1] > float(opt.still):
				print("     %.2f s in '%s' at %.1f s: %s" % [g[1], g[0], g[2] - from / 1e6,
					", ".join(g[3].keys().map(func(k: String) -> String: return "%s %.2f" % [k, g[3][k]]))])
		if opt.has("parts"):
			_tell_slow()
	SaveFile.erase()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _watching:
		var spent := {}
		var from := _before
		for m in _marks:
			spent[m[0]] = spent.get(m[0], 0.0) + (m[1] - from) / 1e6
			from = m[1]
		_gaps.append([_part, (now - _before) / 1e6, _before / 1e6, spent])
		if opt.has("shots") and _gaps.size() in [30, 120, 121, 200]:
			get_viewport().get_texture().get_image().save_jpg("%s/loading_%s_%03d.jpg" % [opt.shots, Game.level_id, _gaps.size()])
		if _part == "first frames" and not Game.placing and Game.level and Game.level.hud:
			_part = "warm"
	_marks.clear()
	_before = now

## Coming into the tree and getting ready are one long frame. What passed between one node and the next is put down to the next.
func _on_node(node: Node) -> void:
	if node is Level:
		_entering = true
		_watch.on = true
		_last_node = Time.get_ticks_usec()
	if not _entering:
		return
	_blame(node, "in")
	if not node.is_node_ready():
		node.ready.connect(func() -> void: _blame(node, "ready"), CONNECT_ONE_SHOT)

func _blame(node: Node, what: String) -> void:
	var now := Time.get_ticks_usec()
	if not _entering:
		return
	if Game.level and Game.level.is_ancestor_of(node):
		var branch := str(Game.level.get_path_to(node)).get_slice("/", 0)
		_branches[branch] = _branches.get(branch, 0.0) + (now - _last_node) / 1e6
		var by := node
		while by and not by.get_script():
			by = by.get_parent()
		var script := (by.get_script() as Script).resource_path.trim_prefix("res://") if by else ""
		var sum: Array = _scripts.get(script, [0.0, 0])
		_scripts[script] = [sum[0] + (now - _last_node) / 1e6, sum[1] + 1]
	if now - _last_node > 15000:
		_slow.append([(now - _last_node) / 1e6, "%s %s" % [node.name if not Game.level else str(Game.level.get_path_to(node)) if Game.level.is_ancestor_of(node) else str(node.name), what]])
	_last_node = Time.get_ticks_usec()

func _tell_slow() -> void:
	_slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for t in _slow.slice(0, 30):
		print("     %.2f s before %s" % [t[0], t[1]])
	var names := _branches.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _branches[a] > _branches[b])
	print("     in all under  %s" % "  ".join(names.slice(0, 16).map(func(b: String) -> String: return "%s %.2f" % [b, _branches[b]])))
	var by := _scripts.keys()
	by.sort_custom(func(a: String, b: String) -> bool: return _scripts[a][0] > _scripts[b][0])
	for s: String in by.slice(0, 22):
		print("     %.2f s in %d nodes of %s" % [_scripts[s][0], _scripts[s][1], s])
	print("     %.2f s after the last node" % _tail)
	print("     read only then: %s" % ", ".join(_watch.heard))
	_watch.heard.clear()
	_scripts.clear()
	_branches.clear()
	_slow.clear()
	_last_node = 0

## What is in memory once the level has begun, and was not named by its own file. And one of each kind of paint its scripts have made.
func _write(id: String) -> void:
	var files := _files("res://")
	var before := {}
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
	# The finished game goes without the artist's own files where the kit has the thing
	for i in needs.size():
		var name_ := String(needs[i]).get_file().get_basename()
		if String(needs[i]).begins_with("res://models/props/") or String(needs[i]).begins_with("res://models/kit/"):
			needs[i] = "res://world/kit/%s.res" % name_
	needs = needs.filter(func(f: String) -> bool: return ResourceLoader.exists(f))
	needs.sort()
	var kinds := _kinds()
	if kinds:
		var path := "res://core/paints/%s.res" % id
		var names := kinds.keys().map(func(k: Array) -> String: return str(k))
		names.sort()
		# A file saved anew is never the same, so it is left as it is where the kinds are
		if not ResourceLoader.exists(path) or load(path).get_meta(&"kinds", 0) != names.hash():
			var held := Resource.new()
			held.set_meta(&"paints", kinds.values())
			held.set_meta(&"kinds", names.hash())
			ResourceSaver.save(held, "%s/%s.res" % [opt.write, id])
		needs.append(path)
	var file := FileAccess.open("%s/%s.json" % [opt.write, id], FileAccess.WRITE)
	file.store_string(JSON.stringify(needs))
	file.close()
	print("NEEDS %s: %d files, %d kinds of paint" % [id, needs.size(), kinds.size()])

## The engine makes a shader for each set of switches a paint has, whatever its colours and pictures.
func _kinds() -> Dictionary:
	var out := {}
	var had := {}
	for node: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var paints: Array[Material] = [node.material_override, node.material_overlay]
		var meshes: Array[Mesh] = []
		if node is MeshInstance3D and node.mesh:
			meshes.append(node.mesh)
			for i in (node as MeshInstance3D).get_surface_override_material_count():
				paints.append((node as MeshInstance3D).get_surface_override_material(i))
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			meshes.append(node.multimesh.mesh)
		elif node is GPUParticles3D:
			paints.append(node.process_material)
			for i in node.draw_passes:
				if node.get_draw_pass_mesh(i):
					meshes.append(node.get_draw_pass_mesh(i))
		for mesh in meshes:
			for i in mesh.get_surface_count():
				paints.append(mesh.surface_get_material(i))
		for paint in paints:
			while paint and not had.has(paint):
				had[paint] = true
				if not paint.resource_path and (paint is BaseMaterial3D or paint is ParticleProcessMaterial):
					var plain: Material = paint.duplicate()
					plain.next_pass = null
					var key := [paint.get_class()]
					for part in plain.get_property_list():
						var value: Variant = plain.get(part.name)
						if part.usage & PROPERTY_USAGE_STORAGE and (value is bool or value is int or part.type == TYPE_OBJECT):
							key.append(value if value is bool or value is int else value != null)
							if value is Texture2D and paint is BaseMaterial3D:
								plain.set(part.name, null)
								key[-1] = false
					out[key] = plain
				paint = paint.next_pass
	return out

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
