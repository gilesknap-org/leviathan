class_name When
# Things that come and go with the story. A node in a group named after a condition is there only while
# the condition holds, collision included: "keep_record", "saved_dobbs", "stage>=2", "stage=1", "measured_marlow", "!keep_record".

static func holds(term: String) -> bool:
	if term.begins_with("!"):
		return not holds(term.substr(1))
	if term.begins_with("stage"):
		var now := int(String(People.stage()).trim_prefix("k"))
		if ">=" in term:
			return now >= int(term.get_slice(">=", 1))
		if "<" in term:
			return now < int(term.get_slice("<", 1))
		return now == int(term.get_slice("=", 1))
	if term.begins_with("saved_"):
		return People.saved(StringName(term.trim_prefix("saved_")))
	return bool(Game.flag(StringName(term)))

static func is_term(group: String) -> bool:
	var bare := group.trim_prefix("!")
	return bare.begins_with("keep_") or bare.begins_with("saved_") or bare.begins_with("measured_") or bare.begins_with("stage")

## Show and hide everything below `top` that carries a condition.
static func apply(top: Node) -> void:
	for node: Node in top.find_children("*", "Node3D", true, false):
		for group in node.get_groups():
			if not is_term(group):
				continue
			var on := holds(group)
			(node as Node3D).visible = on
			node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
			for shape: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
				shape.set_deferred(&"disabled", not on)
