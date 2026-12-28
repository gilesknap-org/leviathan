extends RefCounted
# The Line and the forks from a real keyboard, mouse and controller: the events a person makes, on a player who is really
# being controlled. And with neither equipped, a level is as it was.

# "keys_1" is the guest at the keyboard; "latched" is a keyboard with crouch set to toggle.
const CASES := ["keyboard", "pad", "solo", "keys_0", "keys_1", "pad_0", "pad_1", "latched_0", "latched_1"]

var _bad: Array[String] = []
var s: Stage
var tree: SceneTree
var case_ := ""

class Stage extends CoopStage:
	var real := Player.new()
	var slot := 0
	func _spawn_player() -> void:
		real.name = "Player"
		real.set_meta(&"coop_slot", slot)
		real.position = Vector3(0, 10, 2)
		add_child(real)
		player = real
		b = ScriptedPlayer.new()
		b.name = "Moss"
		b.set_meta(&"coop_slot", 1 - slot)
		b.position = starts[1]
		add_child(b)
		pb.setup(b)
		add_child(pb)

func run(tree_: SceneTree, case: String) -> Array[String]:
	tree = tree_
	case_ = case
	_bad = []
	var was := Settings.num(&"pad_style")
	Settings.put(&"pad_style", 0)
	var latched: bool = Settings.on(&"toggle_crouch")
	s = Stage.new()
	s.slot = int(case.ends_with("_1"))
	s.starts = [Vector3(0, 10, 2), Vector3(0, 10, -0.6 + 1.2)]
	s.slab(Vector3(-6, 9.5, 0), Vector3(6, 10, 10))
	s.slab(Vector3(-20, -1, -30), Vector3(20, 0, 20))
	tree.root.add_child(s)
	tree.current_scene = s
	await s.ticks(20)
	# Not before: the partner's Pilot has set it for itself.
	Settings.put(&"toggle_crouch", case.begins_with("latched"))
	await call(case.trim_suffix("_0").trim_suffix("_1"))
	Settings.put(&"pad_style", int(was))
	Settings.put(&"toggle_crouch", latched)
	Controls.pad_active = false
	s.queue_free()
	await tree.process_frame
	return _bad

func _check(good: bool, text: String) -> void:
	if not good:
		_bad.append(text)

func _key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func _button(code: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = on
	Input.parse_input_event(e)

func _axis(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)

func _face(at: Vector3) -> void:
	var d := at - s.real.view.aim_origin()
	s.real.view.set_facing(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

func _tap(button: Callable) -> void:
	button.call(true)
	await s.ticks(3)
	button.call(false)
	await s.ticks(4)

func _join(clip: Callable) -> void:
	_face(s.b.global_position + Vector3.UP * 1.1)
	await s.ticks(4)
	await _tap(clip)
	_check(s.line.holds(0) and s.line.holds(1), "the clip button did not join them: %s, target %s" % [s.line.ends, LineTool.of(s.real).target])

## Join, brace, lower, haul, climb, let go: `press` and `stick` do it with one device or the other. `crouch` goes low or up again,
## whichever way this device has of doing it.
func _drill(clip: Callable, crouch: Callable, stick: Callable) -> void:
	s.line = CoopTools.equip(s, true)
	await s.ticks(4)
	var tool := LineTool.of(s.real)
	await _join(clip)
	_check(s.real.arsenal.grapple.phase == Grapple.Phase.IDLE, "the grapple fired as well")
	_face(Vector3(0, 10, -20))
	await crouch.call(true)
	await s.ticks(4)
	_check(tool.braced, "crouch did not brace")
	s.pb.goal = Vector3(0, 10, -1.4)
	_check(await s.until(func() -> bool: return LineTool.of(s.b).hanging, 4.0), "the partner is not hanging")
	s.pb.goal = Vector3.INF
	await s.secs(0.5)
	var y := s.b.global_position.y
	var z := s.real.global_position.z
	stick.call(-1.0)
	await s.secs(1.0)
	stick.call(0.0)
	await s.ticks(10)
	_check(s.b.global_position.y < y - 1.5, "pushing forward did not pay out: %.2f" % (s.b.global_position.y - y))
	y = s.b.global_position.y
	stick.call(1.0)
	await s.secs(1.0)
	stick.call(0.0)
	await s.ticks(10)
	_check(s.b.global_position.y > y + 1.2, "leaning back did not haul: %.2f" % (s.b.global_position.y - y))
	_check(absf(s.real.global_position.z - z) < 0.05, "the braced player walked %.2f m" % absf(s.real.global_position.z - z))
	y = s.b.global_position.y
	clip.call(true)
	await s.secs(0.8)
	clip.call(false)
	await s.ticks(6)
	_check(s.b.global_position.y > y + 0.6, "holding the clip button should haul too: %.2f" % (s.b.global_position.y - y))
	_check(s.line.strung(), "holding the button let go")
	clip.call(true)
	await s.ticks(3)
	clip.call(false)
	await s.ticks(8)
	_check(s.line.strung(), "one tap dropped a hanging partner")
	clip.call(true)
	await s.ticks(3)
	clip.call(false)
	await s.ticks(6)
	_check(not s.line.strung(), "a double tap should let go")
	await crouch.call(false)

## Whoever is low on solid ground works the winch, whoever stands walks, time after time, whichever way they crouch.
func _stance(clip: Callable, crouch: Callable, stick: Callable, jump: Callable) -> void:
	s.line = CoopTools.equip(s, true)
	await s.ticks(4)
	var tool := LineTool.of(s.real)
	var motor := s.real.motor
	_check(tool.slot == s.slot, "in the wrong place: %d" % tool.slot)
	await _join(clip)
	_face(Vector3(0, 10, -20))
	for time in 3:
		var said := "time %d: " % (time + 1)
		await crouch.call(true)
		await s.ticks(4)
		_check(motor.crouched and tool.braced, said + "crouched %s, braced %s" % [motor.crouched, tool.braced])
		_check(("hold {crouch}" in HowTo.text("brace")) == case_.begins_with("keys"), "the hint tells of another way to crouch: %s" % HowTo.text("brace"))
		_check(("left stick" in HowTo.text("reel")) == case_.begins_with("pad"), "the hint tells of another device: %s" % HowTo.text("reel"))
		var z := s.real.global_position.z
		for way: float in [-1.0, 1.0]:
			var out := s.line.length
			stick.call(way)
			await s.secs(0.4)
			var reel: float = s.line.grips[s.slot].reel
			_check(reel * -way > 0.5 and (way > 0.0 or s.line.length > out + 0.5), said + "%s, the winch turns %.1f and the line went from %.2f to %.2f" % [
				"back" if way > 0.0 else "forward", reel, out, s.line.length])
			stick.call(0.0)
			await s.ticks(6)
			_check(absf(s.real.global_position.z - z) < 0.05, said + "crouched they walked %.2f m" % (s.real.global_position.z - z))
		await crouch.call(false)
		await s.ticks(20)
		_check(not motor.crouched and not tool.braced, said + "upright again, but crouched %s, braced %s" % [motor.crouched, tool.braced])
		z = s.real.global_position.z
		stick.call(1.0)
		await s.secs(0.25)
		stick.call(-1.0)
		_check(s.real.global_position.z > z + 0.3, said + "upright they walk %.2f m" % (s.real.global_position.z - z))
		await s.until(func() -> bool: return s.real.global_position.z < z, 2.0)
		stick.call(0.0)
		await s.ticks(10)
	# Low before the clip goes on
	s.line.ask(&"stow", s.slot)
	await s.ticks(4)
	await crouch.call(true)
	await s.ticks(20)
	_check(motor.crouched and not tool.braced, "braced on nothing")
	await _join(clip)
	_check(motor.crouched and tool.braced, "clipped on while low: crouched %s, braced %s" % [motor.crouched, tool.braced])
	# Jump lets go, whatever the hand does with the crouch button; and back on the ground the two still go together.
	jump.call(true)
	await s.ticks(4)
	jump.call(false)
	_check(not tool.braced and not s.real.is_on_floor(), "a jump did not let go: braced %s, on the ground %s" % [tool.braced, s.real.is_on_floor()])
	await s.until(func() -> bool: return s.real.is_on_floor(), 3.0)
	await s.ticks(6)
	_check(motor.crouched == tool.braced, "after the jump crouched %s, braced %s" % [motor.crouched, tool.braced])
	if motor.crouched:
		await crouch.call(false)
	await s.ticks(10)
	_check(not motor.crouched and not tool.braced, "at the end crouched %s, braced %s" % [motor.crouched, tool.braced])
	# Crouch lets the line run while hanging. That leaves nobody crouched at the bottom.
	_face(Vector3(0, 9, -20))
	stick.call(-1.0)
	_check(await s.until(func() -> bool: return tool.hanging, 5.0), "never came to hang, at %s" % s.real.global_position)
	stick.call(0.0)
	await s.secs(0.5)
	await crouch.call(true, true)
	_check(await s.until(func() -> bool: return s.real.is_on_floor() and s.real.global_position.y < 1.0, 9.0), "did not slide down to the ground, at %s" % s.real.global_position)
	await crouch.call(false, true)
	await s.ticks(20)
	_check(not motor.crouched and not tool.braced, "slid down: crouched %s, braced %s" % [motor.crouched, tool.braced])

func _clip_key(on: bool) -> void:
	_key(KEY_C, on)

func _walk_keys(v: float) -> void:
	_key(KEY_W, v < 0.0)
	_key(KEY_S, v > 0.0)

func _hold_ctrl(on: bool, _slide := false) -> void:
	_key(KEY_CTRL, on)

func _tap_ctrl(on: bool, slide := false) -> void:
	if slide:
		_key(KEY_CTRL, on)
	else:
		await _tap(func(down: bool) -> void: _key(KEY_CTRL, down))

func _clip_button(on: bool) -> void:
	_button(JOY_BUTTON_RIGHT_SHOULDER, on)

func _tap_b(on: bool, slide := false) -> void:
	if slide:
		_button(JOY_BUTTON_B, on)
	else:
		await _tap(func(down: bool) -> void: _button(JOY_BUTTON_B, down))

func _walk_stick(v: float) -> void:
	_axis(JOY_AXIS_LEFT_Y, v)

func keyboard() -> void:
	await _drill(_clip_key, _hold_ctrl, _walk_keys)

func pad() -> void:
	if case_ == "pad":
		await _drill(_clip_button, _tap_b, _walk_stick)
	else:
		await _stance(_clip_button, _tap_b, _walk_stick, func(on: bool) -> void: _button(JOY_BUTTON_A, on))
	_check(Controls.pad_active, "the controller was not noticed")

func keys() -> void:
	await _stance(_clip_key, _hold_ctrl, _walk_keys, func(on: bool) -> void: _key(KEY_SPACE, on))

func latched() -> void:
	await _stance(_clip_key, _tap_ctrl, _walk_keys, func(on: bool) -> void: _key(KEY_SPACE, on))

## Nobody equips anything: no nodes, no groups, and the buttons do what they did.
func solo() -> void:
	_check(CoopLine.current == null, "a line in a solo level")
	_check(tree.get_nodes_in_group(&"coop_piece").is_empty(), "co-op pieces in a solo level")
	Game.loadout.weapons.assign([&"spanner", &"grapple"])
	s.real.arsenal.refresh()
	await s.ticks(30)
	_key(KEY_C, true)
	await s.ticks(3)
	_check(s.real.arsenal.grapple.phase != Grapple.Phase.IDLE, "the grapple did not fire")
	_key(KEY_C, false)
	_key(KEY_CTRL, true)
	await s.ticks(10)
	_check(s.real.motor.crouched, "crouch did not crouch")
	_key(KEY_CTRL, false)
	await s.ticks(10)
