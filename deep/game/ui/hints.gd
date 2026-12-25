class_name Hints extends PromptLabel
# Says once per game what a button does, when it first matters and nothing is going on. Only the way
# to heal is worth saying in a fight.

const SHOWN_FOR := 7.0
const WALKED := 4.0
const HURT := 45.0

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
	Settings.device_changed.connect(_on_device)

func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 else 0.0, delta * 4.0)
	if _left > 0.0:
		_left -= delta
		# Done once is understood.
		if _about.any(func(a: StringName) -> bool: return Input.is_action_just_pressed(a)):
			_left = minf(_left, 1.5)
		if not player.alive or Game.in_combat() and not &"heal" in _about:
			_left = 0.0
		return
	_gap -= delta
	_watch()
	if player.health < HURT and Game.loadout.injectors > 0 and player.alive and player.controlled and not _knows(&"hint_heal"):
		_say(&"hint_heal", "{heal} Use an injector to heal", [&"heal"])
		return
	if _gap > 0.0 or not player.alive or not player.controlled or Story.in_cutscene or Game.in_combat():
		return
	_walked += Vector2(player.velocity.x, player.velocity.z).length() * delta
	if _walked > WALKED and not _knows(&"hint_sprint"):
		_say(&"hint_sprint", sprint_text(), [&"sprint", &"dash"])
	elif player.arsenal.current == &"spanner" and not _knows(&"hint_swing"):
		_say(&"hint_swing", "{fire} Swing the spanner", [&"fire"])
	elif player.arsenal.current == &"rivet_gun" and not _knows(&"hint_aim"):
		_say(&"hint_aim", "{fire} Shoot   {aim} Aim for the glowing parts", [&"aim"])
	elif player.arsenal.owned().size() > 1 and not _knows(&"hint_wheel"):
		_say(&"hint_wheel", "Tap {weapon_wheel} to switch weapons. Hold to choose.", [&"weapon_wheel"])

## Nobody needs telling what they have just done.
func _watch() -> void:
	if not player.controlled or player.arsenal.wheel_open:
		return
	var held := player.arsenal.current
	if held == &"spanner" and Input.is_action_just_pressed(&"fire"):
		_known(&"hint_swing")
	elif held == &"rivet_gun" and Input.is_action_just_pressed(&"aim"):
		_known(&"hint_aim")
	if Input.is_action_just_pressed(&"weapon_wheel"):
		_known(&"hint_wheel")
	if Input.is_action_just_pressed(&"heal"):
		_known(&"hint_heal")

func _known(flag: StringName) -> void:
	if not _knows(flag):
		_learn(flag)

static func _knows(flag: StringName) -> bool:
	return _told.has(flag) if Coop.guest else bool(Game.flag(flag))

static func _learn(flag: StringName) -> void:
	Game.set_flag(flag)
	if Coop.guest:
		_told[flag] = true

## The words differ as well as the pictures.
func _on_device() -> void:
	if _left > 0.0 and &"sprint" in _about:
		set_text(sprint_text(), Look.play_size(23))

static func sprint_text() -> String:
	if Controls.pad_active and Controls.same_button(&"sprint", &"dash"):
		return "{jump} Jump   {sprint} Sprint while moving forwards. Press again to dash."
	var latched := Controls.pad_active or Settings.on(&"toggle_sprint")
	return "{jump} Jump   {sprint} %s   {dash} Dash" % ("Sprint" if latched else "Hold to sprint")

func _say(flag: StringName, text: String, about: Array[StringName]) -> void:
	_learn(flag)
	set_text(text, Look.play_size(23))
	# Zero width about the middle: it grows both ways from there.
	offset_left = 0
	offset_right = 0
	_about = about
	_left = SHOWN_FOR
	_gap = 4.0
