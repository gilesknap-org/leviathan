class_name Hints extends PromptLabel
# Says once per game what a button does, when it first matters and nothing is going on. Only the way
# to heal is worth saying in a fight. All of it stays in Journal, Hints: see HowTo.

## They have been getting no nearer to what they are after.
signal lost

const SHOWN_FOR := 15.0
## Seconds without getting nearer before the objective is shown again, and before the way to ask for it is.
const ASTRAY := 45.0
const WANDERING := 170.0
const NEARER := 4.0
const WALKED := 4.0
const HURT := 45.0

## How far above the bottom of the screen; lower while aiming, out of the way of the ring.
const HEIGHT := 400.0
const HEIGHT_AIMING := 306.0

var player: Player

## Flags are the host's. What a second player has been told is remembered here.
static var _told := {}

var _left := 0.0
# The name of the chapter goes first.
var _gap := 7.0
var _walked := 0.0
var _about: Array[StringName] = []
## What a fight broke into: [text, about, seconds left].
var _put_by := []
var _aim := ""
var _nearest := INF
var _astray := 0.0
var _reminded := 0
var _look_wait := 0.0

func setup(owner_player: Player) -> void:
	player = owner_player
	modulate.a = 0.0
	alignment = BoxContainer.ALIGNMENT_CENTER
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	_place()
	Settings.device_changed.connect(_on_device)

func _place() -> void:
	var height := lerpf(HEIGHT, HEIGHT_AIMING, player.arsenal.aim_amount)
	offset_top = -height
	offset_bottom = -height

func _process(delta: float) -> void:
	_place()
	# Put by, not used up: what is left of it is said afterwards. The chapter is named after its opening scene, too, and the
	# hints wait for that.
	if Story.in_cutscene:
		modulate.a = 0.0
		return
	var healing := &"heal" in _about
	var away := not player.alive or not player.controlled or Game.in_combat() and not healing
	modulate.a = move_toward(modulate.a, 1.0 if _left > 0.0 and not away else 0.0, delta * 4.0)
	if _left > 0.0:
		if not away:
			_left -= delta
			# The only one that stands in a fight, so it goes once it has been of use.
			if healing and Input.is_action_just_pressed(&"heal"):
				_left = minf(_left, 1.5)
		elif Game.in_combat() and _needs_healing():
			_put_by = [_source, _about, _left]
			_heal()
		return
	if _put_by:
		_begin(_put_by[0], _put_by[1], _put_by[2])
		_put_by = []
		return
	_gap -= delta
	_watch()
	_mind_the_way(delta)
	if _needs_healing():
		_heal()
		return
	if away or Game.in_combat():
		return
	_walked += Vector2(player.velocity.x, player.velocity.z).length() * delta
	if _gap > 0.0 or not (player.get_parent() as Level).hud.may_teach(self):
		return
	if _walked > WALKED and not _knows(&"hint_sprint"):
		_say(&"hint_sprint", sprint_text(), [&"sprint", &"dash"])
	elif _walked > WALKED * 3.0 and not _knows(&"hint_sense"):
		_say(&"hint_sense", HowTo.text("sense"), [&"sense"])
	elif _astray > WANDERING and not _knows(&"hint_sense_again"):
		_say(&"hint_sense_again", HowTo.text("sense"), [&"sense"])
	elif player.arsenal.current == &"spanner" and not _knows(&"hint_swing"):
		_say(&"hint_swing", HowTo.text("swing"), [&"fire"])
	elif player.arsenal.current == &"rivet_gun" and not _knows(&"hint_aim"):
		_say(&"hint_aim", HowTo.text("aim"), [&"aim"])
	elif player.arsenal.owned().size() > 1 and not _knows(&"hint_wheel"):
		_say(&"hint_wheel", HowTo.text("wheel"), [&"weapon_wheel"])

func _needs_healing() -> bool:
	return player.health < HURT and Game.loadout.injectors > 0 and player.alive and player.controlled and not _knows(&"hint_heal")

func _heal() -> void:
	_say(&"hint_heal", HowTo.text("heal"), [&"heal"])

func sign_up() -> Control:
	return self if _left > 0.0 else null

func waits() -> bool:
	return not _put_by.is_empty()

## How long they have been getting no nearer to what they are after, on foot and in peace.
func _mind_the_way(delta: float) -> void:
	if not player.alive or not player.controlled or Game.in_combat():
		return
	if Input.is_action_just_pressed(&"sense"):
		_astray = 0.0
	_astray += delta
	_look_wait -= delta
	if _look_wait > 0.0:
		return
	_look_wait = 0.5
	var mark := player.objective()
	var far := player.global_position.distance_to(mark.global_position) if mark else INF
	if Game.objective != _aim:
		_aim = Game.objective
		_nearest = far
		_astray = 0.0
		_reminded = 0
	elif far < _nearest - NEARER:
		_nearest = far
		_astray = 0.0
	# Twice for each objective, then they are left in peace.
	if mark and _astray > ASTRAY * (_reminded + 1) and _reminded < 2:
		_reminded += 1
		lost.emit()

## Nobody needs telling what they have just done.
func _watch() -> void:
	if not player.controlled or player.arsenal.wheel_open:
		return
	var held := player.arsenal.current
	if held == &"spanner" and Input.is_action_just_pressed(&"fire"):
		_known(&"hint_swing")
	elif held == &"rivet_gun" and Input.is_action_just_pressed(&"aim"):
		_known(&"hint_aim")
	if Input.is_action_just_pressed(&"sense"):
		_known(&"hint_sense")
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
	_begin(text, about, SHOWN_FOR)

func _begin(text: String, about: Array[StringName], time: float) -> void:
	set_text(text, Look.play_size(23))
	# Zero width about the middle: it grows both ways from there.
	offset_left = 0
	offset_right = 0
	_about = about
	_left = time
	_gap = 4.0
