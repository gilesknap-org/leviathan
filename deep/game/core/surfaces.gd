class_name Surfaces
# What a collider is made of. Set `surface` metadata on the collider (or a parent),
# or put it in a group named "surface_<name>". Default is metal.

const NAMES: Array[StringName] = [&"metal", &"stone", &"wood", &"water", &"flesh", &"grate", &"dirt", &"glass"]

static func of(collider: Object) -> StringName:
	var node := collider as Node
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
