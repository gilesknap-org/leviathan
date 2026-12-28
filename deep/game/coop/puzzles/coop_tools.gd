class_name CoopTools
# Puts the Line, and optionally the forks, into a level for two. Solo levels never call this, so nothing changes there.
#   CoopTools.equip(level)            when both players exist; safe to call again
# Each machine drives only its own player.

## The Line has been handed out in the story: every chapter after that begins with it.
const HAVE_LINE := &"has_line"

## A chapter of the story, for two: what they have been given so far, and somebody to say how it works.
static func carry(level: Level) -> void:
	if not Coop.paired or not Game.LEVELS.any(func(l: Dictionary) -> bool: return l.id == level.level_id):
		return
	if not level.hud._root.has_node(^"Coach"):
		var coach := CoopCoach.new()
		coach.name = "Coach"
		level.hud._root.add_child(coach)
		coach.setup(level)
	# Picked from Chapters, or in a save from before there was one
	if Coop.host and level.level_id != Game.LEVELS[0].id:
		Game.set_flag(HAVE_LINE)
	if Game.flag(HAVE_LINE):
		equip(level)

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
