class_name Interactable extends Node3D
# Something the player can look at and use. Connect `used`, or extend and override `_use`.
# The point looked for is a child named "UsePoint", or this node.

signal used(player: Player)

## Shown after the button glyph.
@export var verb := "Use"
## Seconds to hold the button. 0 is a press.
@export var hold_time := 0.0
@export var enabled := true
@export var once := false
## Metres added to normal arm's reach.
@export var extra_reach := 0.0
@export var needs_flag := &""
## A way out: of two, both must be here and on their feet before it can be used.
@export var takes_all := false
## Not during a fight.
@export var in_peace := false
## Shown instead of the verb while the flag is missing, or a fight is on. Empty hides the prompt.
@export var locked_text := ""

var spent := false
var _point: Node3D

func _ready() -> void:
	add_to_group(&"interactable")
	_point = get_node_or_null("UsePoint")

func use_point() -> Vector3:
	return _point.global_position if _point else global_position

func ready_to_use() -> bool:
	return (not needs_flag or bool(Game.flag(needs_flag))) and not (in_peace and Game.in_combat())

func can_use(_player: Player) -> bool:
	return enabled and not (once and spent) and is_visible_in_tree() and (ready_to_use() or locked_text != "")

func prompt(_player: Player) -> String:
	if not ready_to_use():
		return locked_text
	if not everyone_here():
		return Coop.wait_for_them()
	return ("Hold {interact} " if hold_time > 0.0 else "{interact} ") + verb

func everyone_here() -> bool:
	return not takes_all or Coop.gathered(use_point())

func use(player: Player) -> void:
	if not ready_to_use() or not everyone_here():
		Sfx.play(&"ui_deny", use_point())
		return
	spent = true
	used.emit(player)
	_use(player)

func _use(_player: Player) -> void:
	pass
