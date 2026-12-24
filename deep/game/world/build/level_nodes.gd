# Turns the gameplay entries of a layout into nodes from core/level, by class name.
#   type      a global class (Zone, EncounterZone, Door, Pickup...), a built-in node, or "PlayerStart"
#   name      node name; saves key on it, so keep it stable
#   panel     kit piece used as a Door's moving part; box: its collision size
#   mesh      kit piece shown as a child      children   nested entries, positioned relative to the parent
#   anything else is a property. "@Name" refers to another node by name; lists of three numbers become vectors.

static var _classes := {}
static var _later: Array = []

static func _script(type: String) -> Script:
	if _classes.is_empty():
		for c: Dictionary in ProjectSettings.get_global_class_list():
			_classes[String(c["class"])] = c.path
	return load(_classes[type]) if _classes.has(type) else null

static func make(n: Dictionary, holder: Node, top: Node) -> Node:
	var type: String = n.type
	var node: Node
	if type == "PlayerStart":
		node = Marker3D.new()
		node.name = "PlayerStart"
	elif type == "Resident":
		var scene := "res://enemies/%s.tscn" % n.enemy
		if not ResourceLoader.exists(scene):
			push_warning("layout: no enemy called %s yet" % n.enemy)
			node = Marker3D.new()
		else:
			node = (load(scene) as PackedScene).instantiate()
		node.name = n.name
	else:
		var script := _script(type)
		if script and script.can_instantiate():
			node = script.new()
		elif ClassDB.class_exists(type):
			node = ClassDB.instantiate(type)
		else:
			push_error("layout: no usable class %s" % type)
			node = Marker3D.new()
		node.name = n.get("name", type)
	if node is Node3D:
		node.position = Vector3(n.pos[0], n.pos[1], n.pos[2])
		node.rotation_degrees = Vector3(n.get("pitch", 0.0), n.yaw, n.get("roll", 0.0))
	if n.has("panel"):
		node.add_child(_panel(n.panel))
	if n.has("leaves"):
		_leaves(node, n)
	if n.has("mesh"):
		var m := MeshInstance3D.new()
		m.name = "Model"
		m.mesh = _kit(n.mesh)
		if n.has("mesh_at"):
			m.position = Vector3(n.mesh_at[0], n.mesh_at[1], n.mesh_at[2])
		if n.has("mesh_yaw"):
			m.rotation_degrees.y = n.mesh_yaw
		node.add_child(m)
	for key: String in n:
		if key in ["type", "name", "pos", "yaw", "pitch", "roll", "panel", "box", "mesh", "mesh_at", "mesh_yaw", "children", "groups", "meta", "enemy", "leaves", "hinge"]:
			continue
		_put(node, key, n[key])
	for g: String in n.get("groups", []):
		node.add_to_group(g, true)
	for key: String in n.get("meta", {}):
		node.set_meta(key, n.meta[key])
	holder.add_child(node, true)
	for c: Dictionary in n.get("children", []):
		make(c, node, top)
	return node

static func _kit(piece: String) -> Mesh:
	return load("res://world/kit/%s.res" % piece.replace("@", "-"))

static func _panel(piece: String) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = "Panel"
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"surface", &"metal")
	var m := MeshInstance3D.new()
	m.name = "Model"
	m.mesh = _kit(piece)
	body.add_child(m)
	var box := BoxShape3D.new()
	var bounds := m.mesh.get_aabb()
	box.size = bounds.size
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)
	return body

## A pair of leaves: Door moves the left one, TwinLeaf copies it to the right and runs the lamps.
static func _leaves(door: Node3D, n: Dictionary) -> void:
	var left := _panel(n.leaves + "_l")
	left.position = Vector3(n.hinge[0], n.hinge[1], n.hinge[2])
	door.add_child(left)
	var right := _panel(n.leaves + "_r")
	right.name = "Twin"
	right.position = left.position * Vector3(-1, 1, 1)
	right.set_script(load("res://world/twin_leaf.gd"))
	door.add_child(right)
	for lamp: String in ["red", "green"]:
		if ResourceLoader.exists("res://world/kit/%s_%s.res" % [n.leaves, lamp]):
			var m := MeshInstance3D.new()
			m.name = "Lamp_" + lamp
			m.mesh = _kit(n.leaves + "_" + lamp)
			door.add_child(m)

static func _put(node: Node, key: String, value: Variant) -> void:
	if value is String and value.begins_with("@") or value is Array and value.size() > 0 and value[0] is String and value[0].begins_with("@"):
		_later.append([node, key, value])
		return
	var now: Variant = node.get(key)
	var found := node.get_property_list().any(func(p: Dictionary) -> bool: return p.name == key)
	if not found:
		push_error("layout: %s has no property %s" % [node.name, key])
		return
	node.set(key, _convert(value, now))

static func _convert(value: Variant, now: Variant) -> Variant:
	if now is Vector3:
		return Vector3(value[0], value[1], value[2])
	if now is Color:
		return Color(value)
	if now is StringName:
		return StringName(value)
	if now is int:
		return int(value)
	if now is PackedStringArray:
		return PackedStringArray(value)
	return value

## Call once every node exists: fills in "@Name" references.
static func connect_names(top: Node) -> void:
	for row: Array in _later:
		var node: Node = row[0]
		if row[2] is String:
			node.set(row[1], _named(top, row[2]))
		else:
			var list: Array = node.get(row[1])
			for id: String in row[2]:
				list.append(_named(top, id))
			node.set(row[1], list)
	_later.clear()

static func _named(top: Node, id: String) -> Node:
	var found := top.find_child(id.trim_prefix("@"), true, false)
	if not found:
		push_error("layout: nothing is called " + id)
	return found
