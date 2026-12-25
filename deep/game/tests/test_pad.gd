extends Node
# The controller, driven by real pad events: the Halo layout, and what aim assist does.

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
	var was := Settings.num(&"pad_layout")
	Settings.put(&"pad_layout", 0)
	await _layout()
	await _follow()
	await _ladder()
	await _swap()
	await _unplugged()
	await _death()
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	Settings.put(&"pad_layout", int(was))
	Controls.pad_active = false
	return _bad

func _layout() -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _ticks(4)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(Controls.pad_active, "a trigger did not switch to the controller")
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
