extends SceneTree
# Writes down everything the scenes and resources of the game hold, one value a line, for stored.py to compare:
#   godot [--main-pack <pack>] --headless --script stored.gd -- <file to write>
# Columns: file, node, property, value, and the value the node would have without it.

# Known to the renderer only, or made anew by the export
const OPAQUE: Array[String] = ["Mesh", "Texture", "Shader", "NavigationMesh", "AudioStream", "Font", "Shape3D"]

var _to: FileAccess

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	_to = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	var files: PackedStringArray = []
	_find("res://", files)
	files.sort()
	for path in files:
		var res := ResourceLoader.load(path)
		if res is PackedScene:
			_scene(path, (res as PackedScene).get_state())
		elif res:
			_resource(path, res)
		else:
			_line(path, "", "", "CANNOT BE LOADED")
	_line("END", "", "", str(files.size()))
	_to.close()
	quit()

func _find(dir: String, out: PackedStringArray) -> void:
	for f in ResourceLoader.list_directory(dir):
		if f == ".godot/":
			continue
		if f.ends_with("/"):
			_find(dir.path_join(f.trim_suffix("/")), out)
		elif f.get_extension() in ["tscn", "scn", "tres"] or f == "plan.res":
			out.append(dir.path_join(f))

func _line(path: String, node: String, what: String, value: String, without := "") -> void:
	_to.store_line("\t".join([path, node, what, value, without]))

func _scene(path: String, st: SceneState) -> void:
	for i in st.get_node_count():
		var node := String(st.get_node_path(i))
		var made := st.get_node_instance(i)
		var groups := Array(st.get_node_groups(i)).map(func(g: StringName) -> String: return g)
		groups.sort()
		_line(path, node, "(node)", "%s %s" % [made.resource_path if made else String(st.get_node_type(i)), groups])
		var script: Script
		for k in st.get_node_property_count(i):
			if st.get_node_property_name(i, k) == &"script":
				script = st.get_node_property_value(i, k)
		for k in st.get_node_property_count(i):
			var what := st.get_node_property_name(i, k)
			_line(path, node, what, _text(st.get_node_property_value(i, k)), _text(_without(what, made, script, st.get_node_type(i))))
	for i in st.get_connection_count():
		_line(path, String(st.get_connection_source(i)), "(signal %s to %s %s)" % [st.get_connection_signal(i), st.get_connection_target(i), st.get_connection_method(i)], _text(st.get_connection_binds(i)))

## What the property is when the scene doesn't say: from the scene this node is made of, its script, or its class.
func _without(what: StringName, made: PackedScene, script: Script, type: StringName) -> Variant:
	if made:
		var st := made.get_state()
		for k in st.get_node_property_count(0):
			if st.get_node_property_name(0, k) == what:
				return st.get_node_property_value(0, k)
			if st.get_node_property_name(0, k) == &"script" and not script:
				script = st.get_node_property_value(0, k)
	while script:
		var value: Variant = script.get_property_default_value(what)
		if value != null:
			return value
		script = script.get_base_script()
	return ClassDB.class_get_property_default_value(type, what) if type else null

func _resource(path: String, res: Resource) -> void:
	for p in res.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and not p.name in ["resource_path", "resource_scene_unique_id"]:
			var value: Variant = res.get(p.name)
			# What a material leaves unset is filled in by the export; stored.py looks up what the shader says
			var unset := value == null and res is ShaderMaterial
			_line(path, "", p.name, "UNSET " + (res as ShaderMaterial).shader.resource_path if unset else _text(value))

func _text(v: Variant, deep := 0) -> String:
	if v is Object:
		var res := v as Resource
		if not res:
			return "<%s>" % v.get_class()
		if res.resource_path and not "::" in res.resource_path:
			return res.resource_path
		if deep > 4 or OPAQUE.any(func(c: String) -> bool: return res.is_class(c)):
			return "<%s>" % res.get_class()
		var bits: PackedStringArray = []
		for p in res.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and not p.name in ["resource_path", "resource_scene_unique_id"]:
				var value: Variant = res.get(p.name)
				var unset := value == null and res is ShaderMaterial and (res as ShaderMaterial).shader != null
				bits.append("%s=%s" % [p.name, "UNSET " + (res as ShaderMaterial).shader.resource_path if unset else _text(value, deep + 1)])
		return "<%s %s>" % [res.get_class(), "; ".join(bits)]
	if v is Array:
		return "[%s]" % ", ".join(v.map(_text.bind(deep + 1)))
	if v is Dictionary:
		return "{%s}" % ", ".join(v.keys().map(func(k: Variant) -> String: return "%s: %s" % [_text(k, deep + 1), _text(v[k], deep + 1)]))
	if typeof(v) >= TYPE_PACKED_BYTE_ARRAY and v.size() > 200:
		return "%s of %d, %d" % [type_string(typeof(v)), v.size(), hash(v)]
	return var_to_str(v).replace("\n", " ").replace("\t", " ")
