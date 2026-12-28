class_name CoopCoach extends PromptLabel
# Says how a control of the Line or the forks works, once, at the moment it first matters to this machine's player. Never
# what to do with it. One in every level played by two: see CoopTools.carry(). What begins to matter while something else is
# being said waits for its turn, unless they find it out by themselves first; all of it stays in Journal, Hints.

## The first of these that matters goes first.
const ORDER: Array[String] = ["door", "hang", "reel", "ring", "clip", "brace", "unclip", "fork", "trade"]
const SHOWN_FOR := 15.0
const GAP := 0.8

## What this player has been told, on this machine, for as long as the game runs.
static var told := {}

var level: Level
var _now := ""
var _left := 0.0
var _gap := 5.0
var _on_line := 0.0
var _with_hanging := false
var _waiting: Array[String] = []

func setup(of: Level) -> void:
	level = of
	modulate.a = 0.0
	alignment = BoxContainer.ALIGNMENT_CENTER
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Clear of the subtitles, with the row about the journal under it
	offset_top = -345
	offset_bottom = -345
	level.hud.teachers.push_front(self)

func _exit_tree() -> void:
	for id in _waiting:
		told.erase(id)

func _process(delta: float) -> void:
	var me := level.player
	# Put by, not used up: what is left of it is said afterwards.
	var away := not is_instance_valid(me) or not me.alive or not me.controlled or Game.in_combat() or Game.is_busy()
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 and not away else 0.0, delta * 4.0)
	if away:
		return
	var tool := LineTool.of(me)
	_on_line = _on_line + delta if tool and tool.on_line() else 0.0
	_listen(me, tool)
	if _left > 0.0:
		_left -= delta
		# Other words when somebody comes to hang, or picks up a controller
		_show()
		return
	_gap -= delta
	if _gap > 0.0 or not _waiting or not level.hud.may_teach(self):
		return
	var next := _waiting[0]
	for id in _waiting:
		if matters(id, me, tool):
			next = id
			break
	_waiting.erase(next)
	_now = next
	_show()
	_left = SHOWN_FOR
	_gap = GAP

func _listen(me: Player, tool: LineTool) -> void:
	_waiting = _waiting.filter(func(id: String) -> bool: return not _done(id, me, tool))
	for id in ORDER:
		if not told.has(id) and matters(id, me, tool):
			told[id] = true
			_waiting.append(id)

func sign_up() -> Control:
	return self if _left > 0.0 else null

func waits() -> bool:
	return not _waiting.is_empty()

func _show() -> void:
	_with_hanging = _hanging()
	var text := HowTo.text(_now)
	if _now == "unclip" and _with_hanging:
		text += " " + HowTo.text("hanging")
	set_text(text, 23)
	offset_left = 0
	offset_right = 0

func _hanging() -> bool:
	return is_instance_valid(CoopLine.current) and (CoopLine.current.hanging("@0") or CoopLine.current.hanging("@1"))

## Whether this is of use to them here and now.
func matters(id: String, me: Player, tool: LineTool) -> bool:
	match id:
		"door":
			# What was looked at may have been taken away this very moment.
			return is_instance_valid(me.interact.target) and me.interact.target is Handle and me.interact.target.get_parent() is TwoHander
		"hang":
			return tool != null and tool.hanging
		"reel":
			return tool != null and tool.braced
		"ring":
			return tool != null and is_instance_valid(tool.target) and tool.target is LineRing and not tool.on_line()
		"clip":
			return tool != null and not tool.on_line()
		"brace":
			return tool != null and _on_line > 0.6 and me.is_on_floor()
		"unclip":
			return tool != null and told.has("reel") and _on_line > 20.0 and not tool.hanging and not tool.braced
	var fork := ForkTool.of(me)
	if not fork or not is_instance_valid(fork.target):
		return false
	return id == "fork" or not fork.target.hears(fork.note) and may_trade(me)

## Whether to say yet that forks can be swapped.
func may_trade(_me: Player) -> bool:
	return true

## Nobody needs telling what they have found out while it waited for its turn.
func _done(id: String, me: Player, tool: LineTool) -> bool:
	match id:
		"clip", "ring":
			return tool != null and tool.on_line()
		"brace":
			return tool != null and tool.braced
		"reel":
			return tool != null and tool.braced and absf(me.motor.input_vector().y) > 0.25
		"hang":
			return tool != null and tool.hanging and (me.motor.held(&"crouch") or me.motor.held(&"grapple"))
		"unclip":
			return tool != null and not tool.on_line()
		"fork":
			return Input.is_action_just_pressed(&"melee")
	return false
