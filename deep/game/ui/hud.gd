class_name Hud extends CanvasLayer
# In-play interface: reticle, vitals, prompts, notices, boss bar, wheel; opens the full screens.

const NEW_OBJECTIVE := 8.0
const FIRST_OBJECTIVE := 11.0
## How long the map's button is held down where it also has Tully say it again.
const HOLD := 0.35
## How long after a clue the button for hearing it again is shown.
const OFFERED := 15.0

var level: Level
var player: Player
var crosshair := Crosshair.new()
var vitals := Vitals.new()
var screen := ScreenFx.new()
var prompt := PromptLabel.new()
var wheel := WeaponWheel.new()
var hints := Hints.new()
## Those who say how something works, the most pressing first. They take turns: see may_teach().
var teachers: Array[Control] = [hints]

var _root := Control.new()
var _held := -1.0
var _again := PromptLabel.new()
var _offer := 0.0
var _kept := PromptLabel.new()
var _place := VBoxContainer.new()
var _place_fade: Tween
var _notices := VBoxContainer.new()
var _objective := VBoxContainer.new()
var _objective_head := Look.label("OBJECTIVE", 15, Look.AMBER, &"SemiBold", 3)
var _objective_text: Label
var _objective_tween: Tween
# Seconds an objective is still to be shown for, once somebody is there to read it.
var _objective_due := 0.0
var _objective_new := true
var _boss := BossBar.new()
var _open: Control
var _after_scene := {}
var _said: Array = ["", 34, 3.0]

func _init() -> void:
	layer = 10

func _ready() -> void:
	level = get_parent() as Level
	player = level.player
	var behind := CanvasLayer.new()
	behind.layer = 5
	add_child(behind)
	behind.add_child(screen)
	screen.setup(player)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Look.theme()
	add_child(_root)
	for part: Control in [crosshair, vitals, wheel, _boss]:
		_root.add_child(part)
	crosshair.setup(player)
	vitals.setup(player)
	wheel.setup(player)
	prompt.set_anchors_preset(Control.PRESET_CENTER)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.offset_top = 96
	prompt.offset_bottom = 96
	prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(prompt)
	hints.setup(player)
	_root.add_child(hints)
	for line: PromptLabel in [_again, _kept]:
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		line.grow_horizontal = Control.GROW_DIRECTION_BOTH
		line.modulate.a = 0.0
		_root.add_child(line)
	_again.offset_top = -52
	_again.offset_bottom = -52
	Story.clue_given.connect(func() -> void: _offer = OFFERED + Story.voice_length(StringName(Clues.last()), ""))
	_build_notices()
	player.interact.focus_changed.connect(_on_focus)
	player.sensed.connect(func(_p: Vector3, _d: float) -> void: _show_objective(3.5))
	hints.lost.connect(func() -> void: _show_objective(NEW_OBJECTIVE))
	player.control_changed.connect(_on_control)
	Game.item_taken.connect(func(icon: StringName, text: String) -> void: notice(text, _tint(icon)))
	Game.toast.connect(func(text: String, icon: StringName) -> void:
		if icon == &"warning":
			notice(text, Look.AMBER, 7.0)
		else:
			notice(text))
	Game.objective_changed.connect(func(_t: String) -> void: _show_objective(NEW_OBJECTIVE))
	Game.checkpoint_reached.connect(func() -> void: notice("Progress saved", Look.DIM))
	Game.secret_found.connect(func(title: String, found: int, total: int) -> void:
		notice("%s   %d of %d hidden places" % [title, found, total], Look.AMBER))
	Game.log_opened.connect(_on_log)
	Game.boss_changed.connect(_boss.follow)
	Settings.pad_lost.connect(_stop_for_player)
	Story.cutscene_started.connect(_on_scene)
	Story.cutscene_finished.connect(_on_scene_over)

func _unhandled_input(event: InputEvent) -> void:
	if _open or not player.alive:
		return
	if event.is_action_pressed(&"pause"):
		open_screen("res://ui/pause_menu.gd")
	elif Story.in_cutscene:
		return
	elif event.is_action_pressed(&"map"):
		if event.is_action(&"replay") and Clues.last():
			_held = 0.0
		else:
			_open_book(Notebook.MAP)
	elif event.is_action_pressed(&"journal"):
		_open_book(Notebook.JOURNAL)
	elif event.is_action_pressed(&"replay"):
		Story.say_again()

func _open_book(page: int) -> void:
	open_screen("res://ui/notebook.gd", {page = page})

## Zero width about the middle: it grows both ways from there.
static func _put(line: PromptLabel, text: String, points: int, color: Color) -> void:
	line.set_text(text, points, color)
	line.offset_left = 0
	line.offset_right = 0

## One button for the map and for hearing Tully again: a tap or a hold.
func _tap_or_hold(delta: float) -> void:
	if _held < 0.0:
		return
	if _open or not player.alive or Story.in_cutscene:
		_held = -1.0
	elif not Input.is_action_pressed(&"map"):
		_held = -1.0
		_open_book(Notebook.MAP)
	else:
		_held += delta
		if _held >= HOLD:
			_held = -1.0
			Story.say_again()

# ---- how things work ---------------------------------------------------

## One at a time. The next waits until this one has had its time, and whoever is less pressing until nobody else is waiting.
func may_teach(who: Control) -> bool:
	for other in teachers:
		if other != who and (other.sign_up() or other.waits() and teachers.find(other) < teachers.find(who)):
			return false
	return true

func _show_prompts(delta: float) -> void:
	var calm := player.alive and player.controlled and not Story.in_cutscene and not Game.in_combat()
	if calm:
		_offer -= delta
	_again.modulate.a = move_toward(_again.modulate.a, 1.0 if calm and _offer > 0.0 and not Story._speaking else 0.0, delta * 4.0)
	_put(_again, HowTo.again(), Look.play_size(19), Look.BONE)
	# Under whatever is being explained: where it can be read again.
	var up: Control
	for who in teachers:
		up = up if up else who.sign_up()
	if up:
		_kept.offset_top = up.offset_top + Look.play_size(42)
		_kept.offset_bottom = _kept.offset_top
		_put(_kept, HowTo.kept(), Look.play_size(17), Color(Look.BONE, 0.75))
	_kept.modulate.a = up.modulate.a if up else move_toward(_kept.modulate.a, 0.0, delta * 4.0)
	# What a scene covers keeps its own strength
	_kept.visible = not Story.in_cutscene

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not Settings.volatile:
		_stop_for_player()

## Nobody is at the controls. Scenes wait too.
func _stop_for_player() -> void:
	if not _open and player.alive:
		open_screen("res://ui/pause_menu.gd")

# ---- screens -----------------------------------------------------------

## Open a full-screen Control script over the paused game.
func open_screen(path: String, args := {}) -> Control:
	if _open or Game.is_busy():
		return null
	_open = (load(path) as GDScript).new()
	for key: String in args:
		_open.set(key, args[key])
	_open.process_mode = Node.PROCESS_MODE_ALWAYS
	_open.theme = Look.theme()
	_open.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_open)
	_open.tree_exited.connect(_on_closed)
	# With somebody else in the level, the world goes on behind a menu.
	get_tree().paused = not Coop.together()
	# Over the bars and the black of a scene.
	layer = 55
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if Controls.pad_active else Input.MOUSE_MODE_VISIBLE
	return _open

func _on_closed() -> void:
	_open = null
	layer = 10
	if is_inside_tree():
		if is_instance_valid(player):
			player.back_at = Engine.get_physics_frames()
		# A reload asked for from this screen keeps the old level frozen while it fades.
		get_tree().paused = Game.is_busy()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func open_bench(who: Player) -> void:
	if Coop.bench_is_theirs(who):
		return
	open_screen("res://ui/bench.gd", {player = who})

func show_death(hit: Hit) -> void:
	_place.hide()
	Music.sting(&"death_sting")
	_root.create_tween().tween_property(vitals, "modulate:a", 0.0, 0.3)
	await get_tree().create_timer(1.1, true, false, true).timeout
	if is_inside_tree():
		open_screen("res://ui/death_screen.gd", {hit = hit})
		get_tree().paused = false

func show_summary(of: Level) -> void:
	open_screen(of.summary_screen, {level = of})

func _on_log(_id: StringName, title: String, text: String) -> void:
	var recorded := Story.line("recordings", _id)
	if recorded or Coop.tale.for_partner:
		notice(title, Look.DIM)
		return
	open_screen("res://ui/reader.gd", {title = title, text = text})

## Nothing is written across a scene. What was up, or comes up, is shown when it is over.
func _on_scene(_id: StringName) -> void:
	if _place_fade and _place_fade.is_running():
		_place_fade.kill()
		_after_scene[&"place"] = _announce.bindv(_said)
	if _objective_tween and _objective_tween.is_running():
		_objective_tween.kill()
		_objective_due = NEW_OBJECTIVE
	_place.modulate.a = 0.0
	_objective.modulate.a = 0.0

func _on_scene_over(_id: StringName) -> void:
	for show_: Callable in _after_scene.values():
		show_.call()
	_after_scene.clear()

func _on_control(on: bool) -> void:
	var tween := create_tween().set_parallel()
	for part: Control in [crosshair, vitals, prompt, _notices]:
		tween.tween_property(part, "modulate:a", 1.0 if on else 0.0, 0.35)

# ---- notices -----------------------------------------------------------

func _build_notices() -> void:
	_notices.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_notices.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notices.offset_right = -64
	_notices.offset_left = -64
	_notices.offset_top = 120
	_notices.add_theme_constant_override(&"separation", 6)
	_notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_notices)
	_objective.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_objective.position = Vector2(64, 56)
	_objective.modulate.a = 0.0
	_objective.add_child(Look.halo(_objective_head))
	_objective_text = Look.halo(Look.label("", 26))
	_objective.add_child(_objective_text)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	holder.add_child(_objective)
	_place.set_anchors_preset(Control.PRESET_CENTER)
	_place.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_place.offset_top = -210
	_place.modulate.a = 0.0
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_place)

func notice(text: String, color := Look.BONE, time := 2.8) -> void:
	var l := Look.label(text, Look.play_size(21), color, &"SemiBold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Look.halo(l)
	l.modulate.a = 0.0
	_notices.add_child(l)
	if _notices.get_child_count() > 5:
		_notices.get_child(0).queue_free()
	var tween := l.create_tween()
	tween.tween_property(l, "modulate:a", 1.0, 0.15)
	tween.tween_interval(time)
	tween.tween_property(l, "modulate:a", 0.0, 0.6)
	tween.tween_callback(l.queue_free)

func _tint(icon: StringName) -> Color:
	return {&"amber": Color("ff7a45"), &"injector": Look.AMBER, &"flare": Color("ff8a60")}.get(icon, Look.BONE)

func _show_objective(time: float) -> void:
	if not Game.objective:
		return
	# Nobody reads it during a scene, or before they can move.
	if Story.in_cutscene or not player.controlled:
		_objective_due = maxf(_objective_due, time)
		return
	_objective_due = 0.0
	# The first of a level is all a newcomer has to go by.
	if _objective_new and not Game.checkpoint_id:
		time = maxf(time, FIRST_OBJECTIVE)
	_objective_new = false
	_objective_text.text = Game.objective
	_objective_head.add_theme_font_size_override(&"font_size", Look.play_size(15))
	_objective_text.add_theme_font_size_override(&"font_size", Look.play_size(26))
	if _objective_tween:
		_objective_tween.kill()
	_objective_tween = create_tween()
	_objective_tween.tween_property(_objective, "modulate:a", 1.0, 0.4)
	_objective_tween.tween_interval(time)
	_objective_tween.tween_property(_objective, "modulate:a", 0.0, 1.0)

func _on_focus(target: Node, text: String) -> void:
	prompt.visible = target != null
	if target:
		prompt.set_text(text, Look.play_size(23))

func show_title(text: String) -> void:
	_announce(text.to_upper(), 66, 3.5)

func show_place(text: String) -> void:
	if _place.modulate.a < 0.1:
		_announce(text, 34, 3.0)

func _process(delta: float) -> void:
	_tap_or_hold(delta)
	_show_prompts(delta)
	if _objective_due > 0.0 and player.alive and player.controlled and not Story.in_cutscene:
		_show_objective(_objective_due)
	if Game.in_combat():
		_clear_place()

## A fight needs the middle of the screen.
func _clear_place() -> void:
	if _place_fade and _place_fade.is_running():
		_place_fade.kill()
		create_tween().tween_property(_place, "modulate:a", 0.0, 0.3)
		_place_fade = null

func _announce(text: String, points: int, time: float) -> void:
	if Story.in_cutscene:
		_after_scene[&"place"] = _announce.bind(text, points, time)
		return
	_said = [text, points, time]
	for child in _place.get_children():
		child.queue_free()
	var l := Look.label(text, points, Look.BONE, &"Light", 14 if points > 50 else 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Look.halo(l)
	_place.add_child(l)
	var line := Look.rule(Look.AMBER, 2)
	line.custom_minimum_size.x = 60
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_place.add_child(line)
	if _place_fade:
		_place_fade.kill()
	_place_fade = create_tween()
	_place_fade.tween_property(_place, "modulate:a", 1.0, 1.0)
	_place_fade.tween_interval(time)
	_place_fade.tween_property(_place, "modulate:a", 0.0, 1.4)
