class_name CoopTools
# Puts the Line, and optionally the forks, into a level for two. Solo levels never call this, so nothing changes there.
#   CoopTools.equip(level)            when both players exist; safe to call again
# Each machine drives only its own player.

static func equip(level: Node, forks := false) -> CoopLine:
	var line := level.get_node_or_null(^"CoopLine") as CoopLine
	if not line:
		line = CoopLine.new()
		line.name = "CoopLine"
		level.add_child(line)
	if forks and not level.has_node(^"ForkBox"):
		var box := ForkBox.new()
		box.name = "ForkBox"
		level.add_child(box)
	for player in Pair.players():
		if not Pair.is_local(player):
			continue
		if not LineTool.of(player):
			var tool := LineTool.new()
			player.add_child(tool)
			tool.setup(player)
		if forks and not ForkTool.of(player):
			var fork := ForkTool.new()
			player.add_child(fork)
			fork.setup(player)
	return line
