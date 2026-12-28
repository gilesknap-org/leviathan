extends "res://levels/l1_station/test/pair_walk.gd"
# Whoever is crouched on the Line works the winch and whoever stands walks: the host and the guest, each with the keyboard and with a
# controller, three times over, in two real games. The other one sees the Line run out.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_winch.gd rooms=0-0+calm delay=40 loss=2

func _all_steps(_to: int) -> void:
	var jetty: PairJetty = _level.get_node(^"Play/PairJetty")
	_bot.set_physics_process(true)
	if host:
		await _walk(Vector3(2.7, 0, 80), "the Line", 0.7)
		_hands(false)
		_good(await _press(jetty.taken.use.use_point(), func() -> bool: return jetty.taken.on, jetty.taken.hold_time), "the Line is there to be taken")
	_good(await _until(func() -> bool: return LineTool.of(_player) != null and is_instance_valid(CoopLine.current), 60.0), "it is in this one's hands")
	await _walk(Vector3(0.9, 0, 75.4) if host else Vector3(2.9, 0, 75.4), "a place to stand", 0.5)
	_hands(false)
	await _meet("in place")
	if host:
		_good(await _clip(LineTool.of(_player), CoopLine.current), "clipped on")
	_good(await _ticks_until(LineTool.of(_player).on_line, 10.0), "both are on the Line")
	for pad: bool in [true, false]:
		for turn in 2:
			await _meet("%s %d" % [pad, turn])
			if host == (turn == 0):
				await _winch(pad)
			else:
				await _watch(pad)
	await _meet("done")

func _winch(pad: bool) -> void:
	var tool := LineTool.of(_player)
	var line := CoopLine.current
	var me := "%s with the %s" % ["the host" if host else "the guest", "controller" if pad else "keyboard"]
	_look(_player.global_position + Vector3(0, 1.2, 9))
	for time in 3:
		await _crouch(pad, true)
		_good(tool.braced and _player.motor.crouched, "%s, time %d: crouched %s, braced %s" % [me, time + 1, _player.motor.crouched, tool.braced])
		var from := _player.global_position
		var out := line.length
		_push(pad, -1.0)
		await _ticks(40)
		var reel: float = line.grips[tool.slot].reel
		var ran := line.length - out
		if time == 0:
			_note("runs out %s" % pad)
			await _until(func() -> bool: return _noted("saw it %s" % pad), 8.0)
		_push(pad, 1.0)
		await _ticks(30)
		var back: float = line.grips[tool.slot].reel
		_push(pad, 0.0)
		_good(reel > 0.5 and ran > 0.8 and back < -0.5, "%s, time %d: forward lets %.1f m out, back hauls in (%.1f, %.1f)" % [me, time + 1, ran, reel, back])
		_good(_player.global_position.distance_to(from) < 0.1, "%s, time %d: and they stay where they are: %.2f m" % [me, time + 1, _player.global_position.distance_to(from)])
		await _crouch(pad, false)
		await _ticks(20)
		_good(not tool.braced and not _player.motor.crouched, "%s, time %d: upright again: crouched %s, braced %s" % [me, time + 1, _player.motor.crouched, tool.braced])
		from = _player.global_position
		_push(pad, -1.0)
		await _ticks(12)
		_push(pad, 1.0)
		await _ticks(1)
		_good(_player.global_position.distance_to(from) > 0.3, "%s, time %d: and walks: %.2f m" % [me, time + 1, _player.global_position.distance_to(from)])
		await _ticks(12)
		_push(pad, 0.0)
		await _ticks(10)

func _watch(pad: bool) -> void:
	var line := CoopLine.current
	await _until(func() -> bool: return _noted("runs out %s" % pad), 20.0)
	_good(await _ticks_until(func() -> bool: return line.locked and line.length > line.used + 0.5, 6.0), "the other one sees it run out: %.1f m of %.1f" % [line.length, line.used])
	_note("saw it %s" % pad)

func _ticks(n: int) -> void:
	for i in n:
		await _tick()

func _crouch(pad: bool, on: bool) -> void:
	if not pad:
		_press_key(KEY_CTRL, on)
	else:
		for down: bool in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = JOY_BUTTON_B
			e.pressed = down
			Input.parse_input_event(e)
			await _ticks(3)
	await _ticks(4)

func _push(pad: bool, way: float) -> void:
	if not pad:
		_press_key(KEY_W, way < 0.0)
		_press_key(KEY_S, way > 0.0)
		return
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = way
	Input.parse_input_event(e)
