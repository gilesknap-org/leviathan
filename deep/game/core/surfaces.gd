class_name Surfaces
# What a collider is made of. Set `surface` metadata on the collider (or a parent),
# or put it in a group named "surface_<name>". Default is metal.

const NAMES: Array[StringName] = [&"metal", &"stone", &"wood", &"water", &"flesh", &"grate", &"dirt", &"glass", &"grass", &"sand"]

const SAME := {rock = &"stone", concrete = &"stone", grating = &"grate", tile = &"stone", timber = &"wood"}

static func of(collider: Object) -> StringName:
	var named := _named(collider as Node)
	return SAME.get(String(named), named)

static func _named(node: Node) -> StringName:
	for i in 4:
		if not node:
			break
		if node.has_meta(&"surface"):
			return StringName(node.get_meta(&"surface"))
		for g in node.get_groups():
			if g.begins_with("surface_"):
				return StringName(g.trim_prefix("surface_"))
		node = node.get_parent()
	return &"metal"
