class_name Darts extends TableGame
# The board on the wall. Origin at its middle, 1.73 m up, back at z = 0, facing -Z.
# Point with the mouse or a stick, hold to draw back and steady the hand, let go to throw: the dart
# goes where the hand is pointing when it lets go, and a hand held too long starts to shake.

const OCHE := 2.37
const HAND := Vector3(0.10, -0.11, -0.42)
const FLIGHT := 0.24
const STEADY := 0.75
const TIRED := 2.4
const MOUSE := 0.00042
const STICK := 0.30
const COLORS: Array[String] = ["b5442f", "e8dcc0", "2f6a62"]

enum { AIMING, FLYING, TALLY }

var aim := Vector2.ZERO
## Where the hand really points: `aim` and its trembling.
var pointing := Vector2.ZERO
var thrown: Array = []

var _state := AIMING
var _held := -1.0
var _clock := 0.0
var _wait := 0.0
var _flying := 0.0
var _path := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _held_dart: Node3D
var _stuck: Array[Node3D] = []
var _ring: MeshInstance3D
var _mouse := Vector2.ZERO

func _ready() -> void:
	super()
	extra_reach = 1.2
	if verb == "Use":
		verb = "Play darts"
	if needs_flag == &"":
		needs_flag = &"keep_darts"
	if not get_node_or_null("Model"):
		DartsBoard.build(self)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 4
	_ring.mesh = torus
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.86, 0.55, 0.85)
	m.no_depth_test = true
	_ring.material_override = m
	_ring.rotation_degrees.x = 90
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.hide()
	add_child(_ring)

## A point on the board as the player sees it, in this node's space: they look along +Z, so right is -X.
func on_board(at: Vector2, out := 0.045) -> Vector3:
	return Vector3(-at.x, at.y, -out)

func _seat() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.05, -OCHE))

func _lens() -> float:
	return lerpf(25.0, 21.5, clampf(_held / STEADY, 0.0, 1.0))

func _opened() -> void:
	aim = Vector2.ZERO
	_new_round()

func _closed() -> void:
	_ring.hide()
	_clear()
	if _held_dart:
		_held_dart.queue_free()
		_held_dart = null

func _unhandled_input(event: InputEvent) -> void:
	if current == self and event is InputEventMouseMotion:
		_mouse += (event as InputEventMouseMotion).screen_relative

func _clear() -> void:
	for d in _stuck:
		d.queue_free()
	_stuck.clear()

func _new_round() -> void:
	_clear()
	thrown.clear()
	_state = AIMING
	_held = -1.0
	_take_dart()
	hint.set_text("Hold {fire} to steady. Let go to throw      {interact} Leave", 22)
	var mine := Scores.best(&"darts")
	say("Three darts.  %s" % ("Your best is %d" % mine if mine >= 0 else "Olwen has %d" % int(Scores.GAMES[&"darts"].mark)), Look.DIM)

func _take_dart() -> void:
	_held_dart = KeepsakeModels.dart(COLORS[thrown.size() % 3])
	camera.add_child(_held_dart)
	_held_dart.position = HAND + Vector3(0, -0.12, 0)

func _tick(delta: float) -> void:
	_clock += delta
	match _state:
		AIMING: _aim(delta)
		FLYING: _fly(delta)
		TALLY:
			_wait -= delta
			if _wait <= 0.0:
				_new_round()

func _aim(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_down", &"look_up", 0.12) + Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward", 0.15)
	var slow := 0.45 if _held >= 0.0 else 1.0
	aim += stick.limit_length(1.0) * stick.limit_length(1.0).length() * STICK * slow * delta
	aim += Vector2(_mouse.x, -_mouse.y) * MOUSE * slow * Settings.num(&"mouse_sensitivity")
	_mouse = Vector2.ZERO
	aim = aim.limit_length(0.27)
	pointing = aim + tremble(_clock, _held)
	var down := Input.is_action_pressed(&"fire") or Input.is_action_pressed(&"jump")
	if down:
		_held = maxf(_held, 0.0) + delta
	elif _held >= 0.0:
		_throw()
		return
	_ring.show()
	_ring.position = on_board(pointing, 0.05)
	_ring.scale = Vector3.ONE * (0.004 + unsteadiness(_held) * 0.45)
	var back := clampf(_held / STEADY, 0.0, 1.0)
	var at := HAND + Vector3(aim.x * 0.12, aim.y * 0.12, 0.10 * back)
	_held_dart.position = _held_dart.position.lerp(at, 1.0 - exp(-14.0 * delta))
	var target := camera.global_transform.affine_inverse() * to_global(on_board(pointing))
	_held_dart.basis = Basis.looking_at(target - _held_dart.position)

## How far the hand wanders, in metres on the board: wide when idle, small when drawn, growing again
## when held too long.
static func unsteadiness(held: float) -> float:
	if held < 0.0:
		return 0.026
	var steady := lerpf(0.026, 0.0062, smoothstep(0.0, STEADY, held))
	return steady + 0.05 * smoothstep(TIRED, TIRED + 2.5, held)

static func tremble(clock: float, held: float) -> Vector2:
	var way := Vector2(sin(clock * 1.9) * 0.7 + sin(clock * 4.7 + 1.0) * 0.3, cos(clock * 1.5 + 0.4) * 0.7 + sin(clock * 5.9) * 0.3)
	return way * unsteadiness(held)

func _throw() -> void:
	# A tap is a flick: it flies, but not kindly.
	if _held < 0.12:
		_held = -1.0
		return
	_held = -1.0
	_ring.hide()
	_state = FLYING
	_flying = 0.0
	var start := to_local(_held_dart.global_position)
	var end := on_board(pointing, 0.032 + 0.045)
	_path = [start, (start + end) * 0.5 + Vector3.UP * 0.05, end]
	_held_dart.reparent(self)
	HouseSound.play(&"dart_throw", self)
	Settings.rumble(0.25, 0.0, 0.05)

func _fly(delta: float) -> void:
	_flying += delta / FLIGHT
	var t := minf(_flying, 1.0)
	var a: Vector3 = _path[0].lerp(_path[1], t)
	var b: Vector3 = _path[1].lerp(_path[2], t)
	_held_dart.position = a.lerp(b, t)
	if a.distance_to(b) > 0.001:
		_held_dart.basis = Basis.looking_at(b - a)
	if t >= 1.0:
		_land()

func _land() -> void:
	var got := DartsRules.score(pointing)
	thrown.append(got)
	_held_dart.rotation_degrees += Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(0, 90))
	_stuck.append(_held_dart)
	_held_dart = null
	HouseSound.play(&"dart_hit" if pointing.length() < DartsRules.EDGE else &"dart_miss", self)
	Settings.rumble(0.35, 0.1, 0.05)
	var total: int = thrown.reduce(func(n: int, d: Array) -> int: return n + int(d[0]), 0)
	var words := "   ".join(PackedStringArray(thrown.map(func(d: Array) -> String: return d[1])))
	say("%s      %d" % [words, total])
	if int(got[0]) >= 50 or int(got[0]) >= 57:
		_applause()
	if thrown.size() < 3:
		_state = AIMING
		_take_dart()
		return
	_state = TALLY
	_wait = 2.2
	var best := Scores.post(&"darts", total)
	if best and Scores.beaten(&"darts"):
		say("%s      %d      The best on the board" % [words, total], Look.AMBER)
	elif best:
		say("%s      %d      Your best yet" % [words, total], Look.AMBER)

## Somebody was watching after all.
func _applause() -> void:
	var kit := People.find(get_tree(), &"kit")
	if kit and not Chat.busy():
		kit.wave()
