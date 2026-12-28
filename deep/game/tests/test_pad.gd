extends Node
# The controller, driven by real pad events: both layouts, the zoom, and what aim assist does.

var _bad: Array[String] = []
var _player: Player

func run() -> Array[String]:
	get_tree().change_scene_to_file("res://tests/arena.tscn")
	await _ticks(20)
	_player = get_tree().get_first_node_in_group(&"player")
	_player.invulnerable = true
	Game.loadout.weapons.assign([&"spanner", &"rivet_gun", &"breacher"])
	Game.loadout.loaded = {rivet_gun = 12, breacher = 2}
	Game.loadout.flares = 2
	_player.arsenal.select(&"rivet_gun")
	await _ticks(60)
	var was := Settings.num(&"pad_style")
	Settings.put(&"pad_style", Controls.HALO)
	await _layout()
	await _zoom()
	await _sprint_and_slide()
	await _closing()
	_saved()
	Settings.put(&"pad_style", Controls.CLASSIC)
	await _classic()
	Settings.put(&"pad_style", Controls.HALO)
	await _follow()
	await _ladder()
	await _wheel()
	for style: int in [Controls.CLASSIC, Controls.HALO]:
		Settings.put(&"pad_style", style)
		await _wheel_flicked(style)
	await _wheel_on_ladder()
	await _wheel_by_keys()
	await _swap()
	await _unplugged()
	await _death()
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	Settings.put(&"pad_style", int(was))
	Controls.pad_active = false
	return _bad

func _layout() -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(4)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(Controls.pad_active, "a trigger did not switch to the controller")
	_check(_player.arsenal.loaded() == 11, "the right trigger did not fire")
	await _ticks(20)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	await _ticks(60)
	_check(Game.loadout.flares == 1, "D-pad left did not throw a flare")
	await _tap(JOY_BUTTON_RIGHT_STICK)
	_check(_player.arsenal._busy > 0.0, "a click of the right stick did not strike")
	_check(not _player.arsenal.aiming, "a click of the right stick zoomed")
	await _ticks(60)
	await _tap(JOY_BUTTON_B)
	_check(_player.motor.crouched, "B did not crouch")
	await _ticks(20)
	_check(_player.motor.crouched, "crouching did not last after B was let go")
	await _tap(JOY_BUTTON_B)
	await _ticks(20)
	_check(not _player.motor.crouched, "B again did not stand up")
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _ticks(10)
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(_player.motor.dash_ready > 0.0, "the left bumper did not dash")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _ticks(60)

## Held on the left trigger, twice as large, and turning slows by as much.
func _zoom() -> void:
	var arsenal := _player.arsenal
	var view := _player.view
	await _stand(Vector3(-2, 0.05, 17), 0.0)
	arsenal.select(&"rivet_gun")
	await _ticks(60)
	var plain := tan(deg_to_rad(view.camera.fov) * 0.5)
	var turned := {}
	for zoomed: bool in [false, true]:
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if zoomed else 0.0)
		await _ticks(9)
		_check(is_equal_approx(arsenal.aim_amount, 1.0 if zoomed else 0.0), "zooming took longer than 0.15 s")
		await _ticks(10)
		if zoomed:
			_check(arsenal.aiming, "the left trigger did not zoom")
			var times := plain / tan(deg_to_rad(view.camera.fov) * 0.5)
			_check(absf(times - 2.0) < 0.03, "the rivet gun magnifies %.2f times, not twice" % times)
		var from := view.yaw
		_axis(JOY_AXIS_RIGHT_X, 0.6)
		await _ticks(20)
		_axis(JOY_AXIS_RIGHT_X, 0.0)
		await _ticks(2)
		turned[zoomed] = absf(wrapf(view.yaw - from, -PI, PI))
		view.set_facing(0.0)
	var share: float = turned[true] / turned[false] / Settings.num(&"aim_sensitivity")
	_check(absf(share - 0.5) < 0.06, "zoomed in, the stick turns %.2f times as fast, not half" % share)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _ticks(12)
	_check(not arsenal.aiming and arsenal.aim_amount == 0.0, "letting go of the left trigger did not zoom out")
	# Whoever would rather press than hold.
	Settings.values.toggle_aim = true
	for on: bool in [true, false]:
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
		await _ticks(4)
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
		await _ticks(20)
		_check(arsenal.aiming == on, "with Aim on Press, a pull of the left trigger did not zoom %s" % ("in and stay" if on else "out"))
	Settings.values.toggle_aim = false

## A click runs until the stick is let go. B on the run slides.
func _sprint_and_slide() -> void:
	await _stand(Vector3(-2, 0.05, 17), 0.0)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(10)
	await _tap(JOY_BUTTON_LEFT_STICK)
	await _ticks(25)
	_check(_player.motor.sprinting, "a click of the left stick did not sprint, or did not stay")
	await _tap(JOY_BUTTON_B)
	_check(_player.motor.mode == PlayerMotor.Mode.SLIDE, "B on the run did not slide")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _ticks(90)
	if _player.motor.crouched:
		await _tap(JOY_BUTTON_B)
	await _ticks(20)
	_check(not _player.motor.sprinting and not _player.motor.crouched, "after the slide they do not stand still")
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(20)
	_check(not _player.motor.sprinting, "sprinting went on after a stop")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _ticks(20)

## B closes the menu, and does nothing else.
func _closing() -> void:
	await _tap(JOY_BUTTON_START)
	await get_tree().process_frame
	var hud := (Game.level as Level).hud
	_check(hud._open is PauseMenu, "Menu did not pause")
	_button(JOY_BUTTON_B, true)
	for i in 6:
		await get_tree().process_frame
	_button(JOY_BUTTON_B, false)
	await _ticks(20)
	_check(not get_tree().paused, "B did not close the menu")
	_check(not _player.motor.crouched, "closing the menu with B left them crouching")

## Settings from before the layouts changed places.
func _saved() -> void:
	var was := Settings.values.duplicate(true)
	for case: Array in [[{pad_layout = 0}, Controls.HALO], [{pad_layout = 1}, Controls.HALO], [{}, Controls.HALO], [{pad_style = 1}, Controls.CLASSIC],
			[{pad_layout = 0, bindings = {"melee/1": ["b10"]}}, Controls.CLASSIC], [{pad_layout = 1, bindings = {"melee/1": ["b10"]}}, Controls.HALO],
			[{pad_layout = 0, bindings = {"jump/0": [KEY_K]}}, Controls.HALO]]:
		var file := ConfigFile.new()
		for key: String in case[0]:
			file.set_value("settings", key, case[0][key])
		Settings.values = Settings.DEFAULTS.duplicate(true)
		Settings.take(file)
		_check(int(Settings.num(&"pad_style")) == case[1], "settings %s came in with layout %d" % [case[0], Settings.num(&"pad_style")])
		_check(Settings.values.bindings == case[0].get("bindings", {}), "settings %s lost their own buttons" % case[0])
	Settings.values = was

## The Halo of the first games, the second choice.
func _classic() -> void:
	Game.loadout.flares = 2
	Game.loadout.loaded.rivet_gun = 12
	await _ticks(60)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(4)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(_player.arsenal.loaded() == 11, "the right trigger did not fire")
	await _ticks(20)
	_button(JOY_BUTTON_RIGHT_STICK, true)
	await _ticks(3)
	_button(JOY_BUTTON_RIGHT_STICK, false)
	await _ticks(20)
	_check(_player.arsenal.aiming, "a click of the right stick did not zoom, or did not stay")
	_button(JOY_BUTTON_RIGHT_STICK, true)
	await _ticks(3)
	_button(JOY_BUTTON_RIGHT_STICK, false)
	await _ticks(20)
	_check(not _player.arsenal.aiming, "a second click did not zoom out")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _ticks(4)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _ticks(60)
	_check(Game.loadout.flares == 1, "the left trigger did not throw a flare")
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(10)
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _ticks(10)
	_check(_player.motor.sprinting and _player.motor.dash_ready <= 0.0, "left bumper going forward should run, not dash")
	_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _ticks(30)
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _ticks(10)
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _ticks(3)
	_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_check(_player.motor.dash_ready > 0.0, "left bumper going sideways should dash")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _ticks(60)
	_button(JOY_BUTTON_LEFT_STICK, true)
	await _ticks(10)
	_check(_player.motor.crouched, "left stick click did not crouch")
	_button(JOY_BUTTON_LEFT_STICK, false)
	await _ticks(20)
	_check(not _player.motor.crouched, "letting go of the left stick did not stand up")

## Strafe past a still target without touching the right stick: how far does the aim drift off it?
func _follow() -> void:
	for f: Node in get_tree().get_nodes_in_group(&"flare"):
		f.queue_free()
	var drift := {}
	for strength: float in [0.0, 1.0]:
		Settings.values.aim_assist = strength
		_player.global_position = Vector3(-2, 0.05, 17)
		_player.velocity = Vector3.ZERO
		var foe: Enemy = Game.level.spawn(&"host", Vector3(-2, 0.05, 9.5), false)
		await _ticks(5)
		foe.set_physics_process(false)
		var to := foe.aim_point() - _player.view.camera.global_position
		_player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		await _ticks(5)
		_axis(JOY_AXIS_LEFT_X, 0.7)
		await _ticks(30)
		_axis(JOY_AXIS_LEFT_X, 0.0)
		to = foe.aim_point() - _player.view.camera.global_position
		drift[strength] = rad_to_deg(_player.view.forward().angle_to(to))
		foe.queue_free()
		await _ticks(5)
	print("     drift while strafing: %.1f degrees without help, %.1f with" % [drift[0.0], drift[1.0]])
	Settings.values.aim_assist = Settings.DEFAULTS.aim_assist
	_check(drift[1.0] < drift[0.0] * 0.75, "aim assist does not carry the aim along")
	_check(drift[1.0] > drift[0.0] * 0.2, "aim assist aims by itself")

## Up a ladder and down again with X and the left stick. The stick is let go as the hands reach the top, as people do, and pushed on later.
func _ladder() -> void:
	var ladder: Ladder = get_tree().get_first_node_in_group(&"ladder")
	var motor := _player.motor
	var top := ladder.to_global(ladder.floors()[0])
	for held: bool in [false, true]:
		await _stand(ladder.line(0.0) + ladder.global_basis.z * 0.9, ladder.facing())
		_axis(JOY_AXIS_LEFT_Y, -1.0)
		await _ticks(40)
		_check(motor.mode != PlayerMotor.Mode.LADDER, "the stick alone took hold of a ladder")
		_axis(JOY_AXIS_LEFT_Y, 0.0)
		await _stand(ladder.line(0.0) + ladder.global_basis.z * 0.9, ladder.facing())
		await _tap(JOY_BUTTON_X)
		_check(motor.mode == PlayerMotor.Mode.LADDER, "X at the foot of a ladder did not get on")
		await _ticks(20)
		_axis(JOY_AXIS_LEFT_Y, -0.9)
		for i in 400:
			await _ticks(1)
			if motor.mode != PlayerMotor.Mode.LADDER or not held and _player.global_position.y > top.y - 1.0:
				break
		if held:
			await _ticks(10)
		_axis(JOY_AXIS_LEFT_Y, 0.0)
		await _ticks(90)
		if motor.mode == PlayerMotor.Mode.LADDER:
			# Let go too soon to be carried over the top: they hang there, and a push takes them on.
			_axis(JOY_AXIS_LEFT_Y, -0.6)
			await _ticks(90)
			_axis(JOY_AXIS_LEFT_Y, 0.0)
			await _ticks(20)
		_check(motor.mode != PlayerMotor.Mode.LADDER and motor.on_ground and absf(_player.global_position.y - top.y) < 0.2, "the stick did not bring them out at the top, but to %s" % _player.global_position)
		# Down: looking at the hatch, X, and the stick pulled back
		await _stand(top, ladder.facing() + PI, -0.6)
		await _tap(JOY_BUTTON_X)
		_check(motor.mode == PlayerMotor.Mode.LADDER, "X at the head of a ladder did not get on")
		await _ticks(50)
		_axis(JOY_AXIS_LEFT_Y, 1.0)
		for i in 400:
			await _ticks(1)
			if motor.mode != PlayerMotor.Mode.LADDER:
				break
		_axis(JOY_AXIS_LEFT_Y, 0.0)
		await _ticks(20)
		_check(motor.on_ground and _player.global_position.distance_to(ladder.line(0.0)) < 1.6, "the stick did not bring them down, but to %s" % _player.global_position)
	# Half way up, A lets go
	await _stand(ladder.line(0.0) + ladder.global_basis.z * 0.9, ladder.facing())
	await _tap(JOY_BUTTON_X)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(55)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _tap(JOY_BUTTON_A)
	_check(motor.mode != PlayerMotor.Mode.LADDER, "A did not let go of the ladder")
	await _ticks(60)

const WAYS: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

func _push(way: Vector2, right := false) -> void:
	_axis(JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X, way.x)
	_axis(JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y, way.y)

## Y held, and either stick chooses while they stand still: slowed as when alone, and at full speed as for two.
func _wheel() -> void:
	var arsenal := _player.arsenal
	Game.loadout.weapons.assign(Arsenal.SLOTS)
	Game.loadout.loaded.arc_lance = 50
	await _stand(Vector3(-2, 0.05, 17), 0.0)
	for slowed: bool in [true, false]:
		for right: bool in [false, true]:
			for i in WAYS.size():
				var what := "%s stick to %s%s" % ["right" if right else "left", WAYS[i], "" if slowed else " at full speed"]
				arsenal.select(Arsenal.SLOTS[(i + 2) % 4])
				await _ticks(60)
				var from := _player.global_position
				var facing := Vector2(_player.view.yaw, _player.view.pitch)
				_button(JOY_BUTTON_Y, true)
				await _ticks(20)
				_check(arsenal.wheel_open, "holding Y did not open the wheel")
				if not slowed:
					Fx.slow_motion(1.0)
				_push(WAYS[i], right)
				await _ticks(30)
				_check(arsenal.wheel_index == i, "%s chose %s" % [what, Arsenal.SLOTS[arsenal.wheel_index]])
				# It springs back, a little too far
				_push(WAYS[i] * -0.15, right)
				await _ticks(5)
				_push(Vector2.ZERO, right)
				await _ticks(5)
				_button(JOY_BUTTON_Y, false)
				await _ticks(60)
				_check(arsenal.current == Arsenal.SLOTS[i], "%s took %s" % [what, arsenal.current])
				_check(_player.global_position.distance_to(from) < 0.02, "%s moved them %.2f m" % [what, _player.global_position.distance_to(from)])
				_check(Vector2(_player.view.yaw, _player.view.pitch).is_equal_approx(facing), "%s turned them" % what)
	await _wheel_on_the_run()
	# On the run, and then turned: they stop, and stay so until the stick has been let go
	await _run_with(&"rivet_gun")
	_button(JOY_BUTTON_Y, true)
	await _ticks(20)
	Fx.slow_motion(1.0)
	_push(Vector2.DOWN)
	await _ticks(20)
	var at := _player.global_position
	_button(JOY_BUTTON_Y, false)
	await _ticks(40)
	_check(_player.global_position.distance_to(at) < 0.02, "a stick still held over walked off with them %.2f m" % _player.global_position.distance_to(at))
	_check(arsenal.current == &"breacher", "turned on the run, the stick took %s" % arsenal.current)
	_push(Vector2.ZERO)
	await _ticks(3)
	_push(Vector2.UP)
	await _ticks(20)
	_check(_player.velocity.length() > 2.0, "they do not walk again after the wheel")
	# A tap swaps and does not stop anybody
	var had := arsenal.current
	await _tap(JOY_BUTTON_Y)
	_check(_player.velocity.length() > 2.0, "a tap of Y stopped the walk")
	_push(Vector2.ZERO)
	await _ticks(60)
	_check(arsenal.current != had, "a tap of Y did not swap")

func _run_with(weapon: StringName) -> void:
	_push(Vector2.ZERO)
	await _stand(Vector3(-2, 0.05, 17), 0.0)
	_player.arsenal.select(weapon)
	await _ticks(60)
	_push(Vector2.UP)
	await _ticks(20)
	_check(_player.velocity.length() > 2.0, "the stick does not walk")

## A stick that is over before the wheel opens walks on and chooses nothing, however long Y is held, and leaves the choice to the right one.
func _wheel_on_the_run() -> void:
	var arsenal := _player.arsenal
	for held: int in [10, 11, 30]:
		await _run_with(&"rivet_gun")
		_button(JOY_BUTTON_Y, true)
		await _ticks(held)
		var opened := arsenal.wheel_open
		_check(opened or held < 30, "the wheel did not open on the run")
		Fx.slow_motion(1.0)
		_button(JOY_BUTTON_Y, false)
		await _ticks(5)
		_check(_player.velocity.length() > 2.0, "Y held for %d ticks on the run stopped them" % held)
		_push(Vector2.ZERO)
		await _ticks(60)
		if opened:
			_check(arsenal.current == &"rivet_gun", "Y held for %d ticks on the run took %s" % [held, arsenal.current])
	await _run_with(&"rivet_gun")
	_button(JOY_BUTTON_Y, true)
	await _ticks(20)
	Fx.slow_motion(1.0)
	_push(Vector2.LEFT * 0.7, true)
	await _ticks(10)
	_push(Vector2.ZERO, true)
	_button(JOY_BUTTON_Y, false)
	await _ticks(20)
	_check(_player.velocity.length() > 2.0, "choosing with the right stick stopped the run")
	_push(Vector2.ZERO)
	await _ticks(60)
	_check(arsenal.current == &"arc_lance", "on the run the right stick took %s" % arsenal.current)

## Y and the stick almost together, from a stand: it chooses, and they do not walk off.
func _wheel_flicked(style: int) -> void:
	var arsenal := _player.arsenal
	for after: int in [0, 3, 6, 9]:
		await _stand(Vector3(-2, 0.05, 17), 0.0)
		arsenal.select(&"rivet_gun")
		await _ticks(60)
		var from := _player.global_position
		_button(JOY_BUTTON_Y, true)
		await _ticks(after)
		_push(Vector2.LEFT)
		await _ticks(20)
		Fx.slow_motion(1.0)
		await _ticks(10)
		_button(JOY_BUTTON_Y, false)
		await _ticks(20)
		var gone := _player.global_position.distance_to(from)
		_push(Vector2.ZERO)
		await _ticks(60)
		print("     layout %d, the stick %d ticks after Y: %s, %.2f m" % [style, after, arsenal.current, gone])
		_check(arsenal.current == &"arc_lance", "layout %d, the stick %d ticks after Y took %s" % [style, after, arsenal.current])
		# Until the wheel opens it could still be a tap, and that stops nobody: 0.17 s of walking, and the stop
		_check(gone < 1.0, "layout %d, the stick %d ticks after Y walked them %.2f m" % [style, after, gone])

## On the rungs the stick chooses as well, and takes them nowhere.
func _wheel_on_ladder() -> void:
	var ladder: Ladder = get_tree().get_first_node_in_group(&"ladder")
	await _stand(ladder.line(0.0) + ladder.global_basis.z * 0.9, ladder.facing())
	await _tap(JOY_BUTTON_X)
	await _ticks(20)
	_push(Vector2.UP)
	await _ticks(15)
	_push(Vector2.ZERO)
	await _ticks(30)
	_check(_player.motor.mode == PlayerMotor.Mode.LADDER, "they are not on the ladder")
	var at := _player.global_position
	_button(JOY_BUTTON_Y, true)
	await _ticks(20)
	Fx.slow_motion(1.0)
	_push(Vector2.UP)
	await _ticks(30)
	_button(JOY_BUTTON_Y, false)
	await _ticks(30)
	_check(_player.motor.mode == PlayerMotor.Mode.LADDER and _player.global_position.distance_to(at) < 0.02, "the wheel on a ladder moved them %.2f m" % _player.global_position.distance_to(at))
	_push(Vector2.ZERO)
	await _ticks(3)
	_push(Vector2.UP)
	await _ticks(15)
	_check(_player.global_position.y > at.y + 0.05, "they do not climb on after the wheel")
	_push(Vector2.ZERO)
	await _tap(JOY_BUTTON_A)
	await _ticks(60)

## With keyboard and mouse the mouse chooses, and W still walks.
func _wheel_by_keys() -> void:
	var arsenal := _player.arsenal
	for i in WAYS.size():
		await _stand(Vector3(-2, 0.05, 17), 0.0)
		arsenal.select(Arsenal.SLOTS[(i + 2) % 4])
		await _ticks(60)
		_key(KEY_Z, true)
		_key(KEY_W, true)
		await _ticks(20)
		Fx.slow_motion(1.0)
		var from := _player.global_position
		var move := InputEventMouseMotion.new()
		move.relative = WAYS[i] * 120.0
		move.screen_relative = move.relative
		Input.parse_input_event(move)
		await _ticks(20)
		_check(arsenal.wheel_open and not Controls.pad_active, "holding Z did not open the wheel")
		_check(from.distance_to(_player.global_position) > 0.8, "W does not walk while the wheel is open")
		_key(KEY_Z, false)
		await _ticks(10)
		_check(_player.velocity.length() > 2.0, "W does not walk on after the wheel")
		_key(KEY_W, false)
		await _ticks(60)
		_check(arsenal.current == Arsenal.SLOTS[i], "the mouse to %s took %s" % [WAYS[i], arsenal.current])

func _key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func _stand(at: Vector3, yaw: float, pitch := 0.0) -> void:
	_player.place(Transform3D(Basis.IDENTITY, at))
	_player.velocity = Vector3.ZERO
	await _ticks(20)
	_player.view.set_facing(yaw, pitch)
	await _ticks(10)

func _tap(button: JoyButton) -> void:
	_button(button, true)
	await _ticks(4)
	_button(button, false)
	await _ticks(4)

func _axis(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)

func _button(index: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = on
	Input.parse_input_event(e)

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _check(ok: bool, text: String) -> void:
	if not ok:
		_bad.append(text)

## A pad that goes flat with the stick held: the game waits, and the player does not walk on.
func _unplugged() -> void:
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(5)
	Input.joy_connection_changed.emit(Controls.pad_id + 1, false)
	_check(not get_tree().paused, "another controller leaving stopped the game")
	Input.joy_connection_changed.emit(Controls.pad_id, false)
	await get_tree().process_frame
	_check(get_tree().paused and (Game.level as Level).hud._open is PauseMenu, "losing the controller did not pause")
	_check(not Input.is_action_pressed(&"move_forward"), "the lost controller still holds its stick")
	_check(not Controls.pad_active, "the lost controller is still the one in use")
	(Game.level as Level).hud._open.close()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not get_tree().paused, "closing the pause menu left the game stopped")
	# Another window in front. Bots play on, a player does not.
	var hud := (Game.level as Level).hud
	var bots := Settings.volatile
	Settings.volatile = false
	hud.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	Settings.volatile = bots
	_check(get_tree().paused and hud._open is PauseMenu, "another window in front did not pause")
	if hud._open:
		hud._open.close()
	await get_tree().process_frame
	await get_tree().process_frame
	for action: StringName in [&"ui_accept", &"ui_cancel", &"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
		_check(InputMap.action_get_events(action).any(Controls.is_pad_event), "no pad button for %s" % action)

func _death() -> void:
	var level := Game.level as Level
	_player._die(Hit.make(1.0, &"acid", null, _player.global_position, Vector3.UP))
	for i in 240:
		await get_tree().physics_frame
		if level.hud._open is DeathScreen:
			break
	_check(level.hud._open is DeathScreen, "dying did not bring the death screen")
	await _ticks(30)
	var screen: Node = level.hud._open
	_button(JOY_BUTTON_A, true)
	await _ticks(3)
	_button(JOY_BUTTON_A, false)
	await _ticks(3)
	_check(not is_instance_valid(screen) or screen.is_queued_for_deletion(), "A on the death screen does nothing")

## Either hand may take over at any moment, and what it is told follows it.
func _swap() -> void:
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(3)
	_check(Controls.pad_active, "the stick did not make it the pad's turn")
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(40, 0)
	move.screen_relative = move.relative
	Input.parse_input_event(move)
	await _ticks(2)
	_check(not Controls.pad_active, "the mouse did not take over from the pad")
	_check(Input.is_action_pressed(&"move_forward"), "taking the mouse stopped the walk")
	_axis(JOY_AXIS_LEFT_Y, -0.9)
	await _ticks(2)
	_check(Controls.pad_active, "the pad did not take over from the mouse")
	# A stick that never quite rests is not a hand on the pad.
	Input.parse_input_event(move)
	await _ticks(2)
	_axis(JOY_AXIS_LEFT_Y, -0.2)
	await _ticks(2)
	_check(not Controls.pad_active, "a drifting stick took over from the mouse")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_axis(JOY_AXIS_LEFT_X, 0.5)
	await _ticks(2)
	_axis(JOY_AXIS_LEFT_X, 0.0)
