class_name CoopCoach extends PromptLabel
# Says how a control of the Line or the forks works, once, at the moment it first matters to this machine's player. Never
# what to do with it. One in every level played by two: see CoopTools.carry().

const WORDS := {
	door = "Take a handle each. Both hold {interact}.",
	clip = "Look at your partner and tap {grapple} to clip on.",
	brace = "Stand on solid ground and press {crouch} to brace.",
	reel = "Pull back to haul in the Line. Push forward to let it out.",
	hang = "Lean to swing. Hold {grapple} to climb or {crouch} to slide down.",
	ring = "Aim at a ring and tap {grapple} to clip on.",
	unclip = "Look away from rings and your partner. Tap {grapple} to unclip.",
	fork = "Aim at a frill and press {melee} to strike your fork.",
	trade = "Face each other. Both hold {interact} to swap forks.",
}

## Added to `unclip` for as long as somebody hangs from the Line.
const HANGING := "Tap twice if either of you is hanging."

const SHOWN_FOR := 9.0
const GAP := 0.8

## What this player has been told, on this machine, for as long as the game runs.
static var told := {}

var level: Level
var _now := ""
var _left := 0.0
var _gap := 5.0
var _on_line := 0.0
var _with_hanging := false

func setup(of: Level) -> void:
	level = of
	modulate.a = 0.0
	alignment = BoxContainer.ALIGNMENT_CENTER
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = -300
	offset_bottom = -300

func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 else 0.0, delta * 4.0)
	var me := level.player
	if not is_instance_valid(me) or not me.alive or not me.controlled:
		_left = 0.0
		return
	var tool := LineTool.of(me)
	_on_line = _on_line + delta if tool and tool.on_line() else 0.0
	if _left > 0.0:
		_left -= delta
		if _now == "unclip" and _hanging() != _with_hanging:
			_show()
		if _understood(tool):
			_left = minf(_left, 0.6)
		return
	_gap -= delta
	if _gap > 0.0 or Game.is_busy():
		return
	var next := wanted(me, tool)
	if next:
		told[next] = true
		_now = next
		_show()
		_left = SHOWN_FOR
		_gap = GAP

func _show() -> void:
	_with_hanging = _hanging()
	var text: String = WORDS[_now]
	if _now == "unclip" and _with_hanging:
		text += " " + HANGING
	set_text(text, 23)
	offset_left = 0
	offset_right = 0

func _hanging() -> bool:
	return is_instance_valid(CoopLine.current) and (CoopLine.current.hanging("@0") or CoopLine.current.hanging("@1"))

## The first thing that matters here and has not been said.
func wanted(me: Player, tool: LineTool) -> String:
	# What was looked at may have been taken away this very moment.
	if not told.has("door") and is_instance_valid(me.interact.target) and me.interact.target is Handle and me.interact.target.get_parent() is TwoHander:
		return "door"
	if tool:
		if not told.has("hang") and tool.hanging:
			return "hang"
		if not told.has("reel") and tool.braced:
			return "reel"
		if not told.has("ring") and is_instance_valid(tool.target) and tool.target is LineRing and not tool.on_line():
			return "ring"
		if not told.has("clip") and not tool.on_line():
			return "clip"
		if not told.has("brace") and _on_line > 0.6 and me.is_on_floor():
			return "brace"
		if not told.has("unclip") and told.has("reel") and _on_line > 20.0 and not tool.hanging and not tool.braced:
			return "unclip"
	var fork := ForkTool.of(me)
	if fork:
		if not told.has("fork") and is_instance_valid(fork.target):
			return "fork"
		if not told.has("trade") and is_instance_valid(fork.target) and not fork.target.hears(fork.note) and may_trade(me):
			return "trade"
	return ""

## Whether to say yet that forks can be swapped.
func may_trade(_me: Player) -> bool:
	return true

## Doing it is enough.
func _understood(tool: LineTool) -> bool:
	match _now:
		"clip", "ring":
			return tool != null and tool.on_line()
		"brace":
			return tool != null and tool.braced
		"unclip":
			return tool != null and not tool.on_line()
		"fork":
			return Input.is_action_just_pressed(&"melee")
	return false
