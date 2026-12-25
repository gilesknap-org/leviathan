extends RefCounted
# The Line and the forks from a real keyboard, mouse and controller: the events a person makes, on a player who is really
# being controlled. And with neither equipped, a level is as it was.

const CASES := ["keyboard", "pad", "solo"]

var _bad: Array[String] = []
var s: Stage
var tree: SceneTree

class Stage extends CoopStage:
	var real := Player.new()
	func _spawn_player() -> void:
		real.name = "Player"
		real.set_meta(&"coop_slot", 0)
		real.position = Vector3(0, 10, 2)
		add_child(real)
		player = real
		b = _one("Moss", 1)
		pb.setup(b)
		add_child(pb)

func run(tree_: SceneTree, case: String) -> Array[String]:
	tree = tree_
	_bad = []
	var was := Settings.num(&"pad_layout")
	Settings.put(&"pad_layout", 0)
	s = Stage.new()
	s.starts = [Vector3(0, 10, 2), Vector3(0, 10, -0.6 + 1.2)]
	s.slab(Vector3(-6, 9.5, 0), Vector3(6, 10, 10))
	s.slab(Vector3(-20, -1, -30), Vector3(20, 0, 20))
	tree.root.add_child(s)
	tree.current_scene = s
	await s.ticks(20)
	await call(case)
	Settings.put(&"pad_layout", int(was))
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

## Join, brace, lower, haul, climb, let go: `press` and `stick` do it with one device or the other.
func _drill(clip: Callable, crouch: Callable, stick: Callable) -> void:
	s.line = CoopTools.equip(s, true)
	await s.ticks(4)
	var tool := LineTool.of(s.real)
	_face(s.b.global_position + Vector3.UP * 1.1)
	await s.ticks(4)
	clip.call(true)
	await s.ticks(3)
	clip.call(false)
	await s.ticks(4)
	_check(s.line.holds(0) and s.line.holds(1), "the clip button did not join them: %s, target %s" % [s.line.ends, tool.target])
	_check(s.real.arsenal.grapple.phase == Grapple.Phase.IDLE, "the grapple fired as well")
	_face(Vector3(0, 10, -20))
	crouch.call(true)
	await s.ticks(4)
	crouch.call(false)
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

func keyboard() -> void:
	await _drill(func(on: bool) -> void: _key(KEY_C, on), func(on: bool) -> void: _key(KEY_CTRL, on),
		func(v: float) -> void:
			_key(KEY_W, v < 0.0)
			_key(KEY_S, v > 0.0))

func pad() -> void:
	await _drill(func(on: bool) -> void: _button(JOY_BUTTON_RIGHT_SHOULDER, on), func(on: bool) -> void: _button(JOY_BUTTON_LEFT_STICK, on),
		func(v: float) -> void: _axis(JOY_AXIS_LEFT_Y, v))
	_check(Controls.pad_active, "the controller was not noticed")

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
