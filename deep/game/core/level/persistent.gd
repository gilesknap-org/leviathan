class_name Persistent
# Shared bits for nodes whose state is saved.

## A stable key: the node's path below its Level.
static func key(node: Node) -> String:
	var root: Node = node
	while root and not root is Level:
		root = root.get_parent()
	return String(root.get_path_to(node)) if root else String(node.name)

static func remember(node: Node, state: Variant) -> void:
	var level := Game.level as Level
	if level:
		level.keep(node.save_key(), state)
