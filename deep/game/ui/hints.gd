class_name Hints extends PromptLabel
# Says once per game how a shared button works, when it first matters and nothing is going on.

const SHOWN_FOR := 7.0
const WALKED := 4.0

var player: Player

## Flags are the host's. What a second player has been told is remembered here.
static var _told := {}

var _left := 0.0
# The name of the chapter goes first.
var _gap := 7.0
var _walked := 0.0
var _about: Array[StringName] = []

func setup(owner_player: Player) -> void:
	player = owner_player
	modulate.a = 0.0
	alignment = BoxContainer.ALIGNMENT_CENTER
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = -400
	offset_bottom = -400

func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 else 0.0, delta * 4.0)
	if _left > 0.0:
		_left -= delta
		# Done once is understood.
		if _about.any(func(a: StringName) -> bool: return Input.is_action_just_pressed(a)):
			_left = minf(_left, 1.5)
		return
	_gap -= delta
	if _gap > 0.0 or not player.alive or not player.controlled or Story.in_cutscene or Game.in_combat():
		return
	_walked += Vector2(player.velocity.x, player.velocity.z).length() * delta
	if _walked > WALKED and not _knows(&"hint_sprint"):
		_say(&"hint_sprint", sprint_text(), [&"sprint", &"dash"])
	elif player.arsenal.owned().size() > 1 and not _knows(&"hint_wheel"):
		_say(&"hint_wheel", "Tap {weapon_wheel} to switch weapons. Hold to choose.", [&"weapon_wheel"])

static func _knows(flag: StringName) -> bool:
	return _told.has(flag) if Coop.guest else bool(Game.flag(flag))

static func sprint_text() -> String:
	if Controls.pad_active and Controls.same_button(&"sprint", &"dash"):
		return "Move forwards and press {sprint} to sprint. Press again to dash."
	var latched := Controls.pad_active or Settings.on(&"toggle_sprint")
	return "%s {sprint} to sprint. Press {dash} to dash." % ("Press" if latched else "Hold")

func _say(flag: StringName, text: String, about: Array[StringName]) -> void:
	Game.set_flag(flag)
	if Coop.guest:
		_told[flag] = true
	set_text(text, 23)
	# Zero width about the middle: it grows both ways from there.
	offset_left = 0
	offset_right = 0
	_about = about
	_left = SHOWN_FOR
	_gap = 4.0
