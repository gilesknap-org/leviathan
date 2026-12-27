class_name HeightsGolf extends Node3D
# Nine holes with a spanner. Stand at the ball and press interact: the view drops behind it, look left and
# right to aim, hold fire for power, let go to putt. The course is numbers from golf.py; the ball rolls on
# those numbers, not on the physics engine, so it cannot fall through and it is the same for everyone.
# Of two, each putts on their own machine and sees the other's ball roll. The host counts the strokes of both.

signal holed(hole: int, strokes: int)

const BALL := 0.065
const CUP := 0.15
const MAX_STROKES := 8
const NEEDED := 5
const GRAVITY := 9.8
const FULL := 7.2

@export var holes: Array = []

var strokes: Array[int] = []
var done: Array[bool] = []
var hole := -1
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var rolling := false
var playing := false
var aim := 0.0
var power := -1.0
var clock := 0.0

var _tees: Array[Interactable] = []
var _ball: Node3D
var _balls: Array[Node3D] = []
var _camera := Camera3D.new()
var _card := HeightsCard.new()
var _line := MeshInstance3D.new()
var _player: Player
var _still := 0.0
var _last := Vector2.ZERO
var _under := 0.0
var _out: Array = []
var _sails: Node3D
var _cloud: Node3D
var _mouse := 0.0
var _armed := false
var _roll := 0.0
## The ball is in, and the word for it is on the card.
var _sunk := false
## The hole the other one plays, or -1, and where their ball has got to.
var _theirs := -1
var _their_ball := Vector2.ZERO
var _their_rest := Vector2.ZERO
var _word := 0

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"heights_golf")
	for i in holes.size():
		strokes.append(0)
		done.append(false)
		var h: Dictionary = holes[i]
		var ball := HeightsParts.part(self, "golfball")
		add_child(ball)
		_balls.append(ball)
		var tee := Interactable.new()
		tee.name = "Tee%d" % (i + 1)
		tee.verb = "Play hole %d" % (i + 1)
		tee.extra_reach = 0.5
		add_child(tee)
		tee.add_to_group(&"coop_local")
		tee.used.connect(_start.bind(i))
		_tees.append(tee)
		_put(i, Vector2(h.tee[0], h.tee[1]))
	_camera.fov = 58
	add_child(_camera)
	_card.hide()
	add_child(_card)
	var arrow := BoxMesh.new()
	arrow.size = Vector3(0.035, 0.006, 1.5)
	_line.mesh = arrow
	_line.material_override = Fx._glow(Color("fff2a8"), 1.0)
	_line.hide()
	add_child(_line)
	_sails = HeightsParts.part(self, "sails")
	add_child(_sails)
	_sails.position = Vector3(36, 3.3, -12.15)
	_cloud = HeightsParts.part(self, "cloud")
	add_child(_cloud)
	Story.cutscene_started.connect(func(_id: StringName) -> void: leave())
	Coop.partner_left.connect(func() -> void: _they_play(-1))

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return {strokes = Array(strokes), done = Array(done)}

func load_state(value: Variant) -> void:
	for i in mini(holes.size(), value.done.size()):
		if playing and i == hole:
			# What the host has written down may be older than the last putt
			continue
		strokes[i] = int(value.strokes[i])
		done[i] = value.done[i]
		if done[i]:
			_put(i, Vector2(holes[i].cup[0], holes[i].cup[1]))
			_tees[i].enabled = false

func _put(i: int, at: Vector2) -> void:
	var y: float = holes[i].y + height(i, at) + BALL
	_balls[i].position = Vector3(at.x, y, at.y)
	_tees[i].position = _balls[i].position + Vector3(0, 0.12, 0)

# ---- the course --------------------------------------------------------

## Height of the felt above its base. Must match height() in golf.py.
func height(i: int, at: Vector2) -> float:
	var h: Dictionary = holes[i]
	var y := 0.0
	var along: Array = h.along
	if along:
		if at.y <= along[0][0]:
			y = along[0][1]
		elif at.y >= along[-1][0]:
			y = along[-1][1]
		else:
			for k in along.size() - 1:
				if at.y <= along[k + 1][0]:
					var t: float = (at.y - along[k][0]) / (along[k + 1][0] - along[k][0])
					y = lerpf(along[k][1], along[k + 1][1], t * t * (3.0 - 2.0 * t))
					break
	if h.hill:
		var d := at.distance_to(Vector2(h.hill[0], h.hill[1]))
		var prof: Array = h.hill[2]
		for k in prof.size() - 1:
			if d <= prof[k + 1][0]:
				y += lerpf(prof[k][1], prof[k + 1][1], (d - prof[k][0]) / (prof[k + 1][0] - prof[k][0]))
				break
	return y

func slope(i: int, at: Vector2) -> Vector2:
	var e := 0.02
	return Vector2(height(i, at + Vector2(e, 0)) - height(i, at - Vector2(e, 0)), height(i, at + Vector2(0, e)) - height(i, at - Vector2(0, e))) / (2.0 * e)

## The mill's sails pass the doorway four times a turn; the door is shut while one is across it.
func gate_shut(i: int) -> bool:
	var g: Array = holes[i].gate
	if not g:
		return false
	return fposmod(clock / g[4] + g[5] * 0.5, 1.0) < g[5]

func _mover(i: int) -> Vector3:
	var m: Array = holes[i].mover
	return Vector3(m[0] + sin(clock * TAU / m[4]) * m[3], m[2], m[1])

## One small step of the ball. Returns "", "cup", "wet" or "shaft".
func step(dt: float) -> String:
	var h: Dictionary = holes[hole]
	var s := slope(hole, pos)
	vel -= s * GRAVITY * dt / (1.0 + s.length_squared())
	var pace := vel.length()
	var drag := 0.62 if pace > 0.8 else 0.85
	if s.length() < 0.06 or pace > 0.3:
		vel = vel.move_toward(Vector2.ZERO, drag * dt)
	vel *= 1.0 - 0.16 * dt
	pos += vel * dt
	for b: Array in h.bars:
		_bounce_bar(Vector2(b[0], b[1]), Vector2(b[2], b[3]))
	if gate_shut(hole):
		_bounce_bar(Vector2(h.gate[0], h.gate[1]), Vector2(h.gate[2], h.gate[3]))
	for p: Array in h.posts:
		_bounce_post(Vector2(p[0], p[1]), p[2])
	if h.mover:
		var m := _mover(hole)
		_bounce_post(Vector2(m.x, m.z), m.y)
	for w: Array in h.wet:
		if pos.x > w[0] and pos.x < w[2] and pos.y > w[1] and pos.y < w[3]:
			return "wet"
	for k: Array in h.shafts:
		if pos.distance_to(Vector2(k[0], k[1])) < k[2] and vel.length() < 5.5:
			_out = k
			return "shaft"
	if h.goal != 0.0:
		return "cup" if pos.y < h.goal else ""
	var cup := Vector2(h.cup[0], h.cup[1])
	var gap := pos.distance_to(cup)
	if gap < CUP and vel.length() < 2.6:
		return "cup"
	if gap < CUP * 1.9 and vel.length() < 1.6:
		vel += (cup - pos).normalized() * 2.4 * dt
	return ""

func _bounce_bar(a: Vector2, b: Vector2) -> void:
	var near := Geometry2D.get_closest_point_to_segment(pos, a, b)
	_push(near, 0.06 + BALL)

func _bounce_post(at: Vector2, r: float) -> void:
	_push(at, r + BALL)

func _push(from: Vector2, r: float) -> void:
	var away := pos - from
	var d := away.length()
	if d >= r or d < 0.0001:
		return
	var n := away / d
	pos = from + n * r
	var into := vel.dot(n)
	if into < 0.0:
		vel -= n * into * 1.72
		if into < -0.4 and is_inside_tree():
			HeightsParts.chirp(self, "golf_tap", randf_range(0.7, 0.85), -14.0 + minf(-into * 2.0, 8.0))

# ---- playing -----------------------------------------------------------

func _start(player: Player, i: int) -> void:
	if playing or Game.in_combat():
		return
	_player = player
	hole = i
	_ball = _balls[i]
	pos = Vector2(_ball.position.x, _ball.position.z)
	_last = pos
	vel = Vector2.ZERO
	rolling = false
	playing = true
	power = -1.0
	_armed = false
	var cup := Vector2(holes[i].cup[0], holes[i].cup[1])
	var to := cup - pos
	aim = atan2(-to.x, -to.y)
	if holes[i].bars.size() > 0 and i == 1 and pos.y > -13.0:
		aim = 0.0
	player.set_control(false)
	player.view.hands.hide()
	_card.show()
	_tees[i].enabled = false
	_camera.global_transform = player.view.camera.global_transform
	_camera.make_current()
	Sfx.play(&"ui_accept")
	HeightsParts.pass_on(self, &"tee", i)

func leave() -> void:
	if not playing:
		return
	playing = false
	_sunk = false
	if _under > 0.0:
		_under = 0.0
		_ball.show()
	_line.hide()
	_card.hide()
	_card.meter(-1.0)
	if not done[hole]:
		_put(hole, _last if rolling else pos)
		_tees[hole].enabled = true
	rolling = false
	HeightsParts.let_go(_player)
	HeightsParts.pass_on(self, &"tee", -1)

func _input(event: InputEvent) -> void:
	if playing and event is InputEventMouseMotion:
		_mouse -= event.relative.x * 0.0016 * Settings.num(&"mouse_sensitivity") if Settings.has_method("num") else event.relative.x * 0.0016

func _process(delta: float) -> void:
	_sails.rotation.z = -clock / 2.2 * TAU / 4.0
	_cloud.position = Vector3(_mover(8).x, holes[8].y, _mover(8).z) if holes.size() > 8 else Vector3.ZERO
	if not playing or _sunk:
		return
	if Game.in_combat():
		leave()
		return
	if HeightsParts.in_menu(_player):
		_mouse = 0.0
		return
	var stick := Input.get_axis(&"look_left", &"look_right")
	if not rolling:
		aim += _mouse - signf(stick) * stick * stick * delta * 1.7 - Input.get_axis(&"move_left", &"move_right") * delta * 0.5
	_mouse = 0.0
	var h: Dictionary = holes[hole]
	_card.score("Hole %d   Par %d   Stroke %d" % [hole + 1, h.par, strokes[hole] + (0 if rolling else 1)])
	_card.hint("" if rolling else ("{fire} Hold for power, let go to putt     {interact} Leave" if power < 0.0 else "Let go of {fire}"))
	_place_camera(delta)
	if rolling:
		return
	if not _armed:
		_armed = not Input.is_action_pressed(&"interact") and not Input.is_action_pressed(&"fire")
		return
	if Input.is_action_just_pressed(&"interact"):
		leave()
		return
	if Input.is_action_pressed(&"fire"):
		# Up and down again, for as long as it is held
		_roll += delta * 0.75
		power = 1.0 - absf(1.0 - fposmod(_roll * 2.0, 2.0)) if _roll < 50.0 else 0.5
		_card.meter(power)
	elif power >= 0.0:
		_putt(maxf(power, 0.05))

func _putt(p: float) -> void:
	_card.meter(-1.0)
	power = -1.0
	_roll = 0.0
	strokes[hole] += 1
	_last = pos
	vel = Vector2(-sin(aim), -cos(aim)) * (0.5 + pow(p, 1.25) * FULL)
	rolling = true
	_still = 0.0
	_line.hide()
	HeightsParts.chirp(self, "golf_tap", 1.0, -4.0)
	_card_says(&"putt")
	Settings.rumble(0.1 + p * 0.3, 0.0, 0.07)

func _place_camera(delta: float) -> void:
	var at := _ball.global_position
	var back := Vector3(sin(aim), 0, cos(aim))
	var want := at + back * 1.7 + Vector3.UP * 0.85
	if rolling:
		want = at + back * 2.4 + Vector3.UP * 1.5
	_camera.global_position = _camera.global_position.lerp(want, 1.0 - exp(-7.0 * delta))
	_camera.look_at(at + Vector3.UP * 0.12 - back * (0.9 if not rolling else 0.0))
	_line.visible = not rolling
	_line.global_position = at - back * 0.95 + Vector3.UP * (-BALL + 0.02 + maxf(height(hole, pos - Vector2(back.x, back.z) * 0.9) - height(hole, pos), 0.0))
	_line.rotation = Vector3(0, aim, 0)

func _physics_process(delta: float) -> void:
	if Coop.active:
		clock = Coop.clock()
	elif not _sunk:
		clock += delta
	if _theirs >= 0:
		var last := Vector2(_balls[_theirs].position.x, _balls[_theirs].position.z)
		_show_ball(_theirs, _their_ball if last.distance_to(_their_ball) > 1.0 else last.lerp(_their_ball, 1.0 - exp(-24.0 * delta)))
	if not playing or not rolling or _sunk:
		return
	_word += 1
	if _word % 2 == 0:
		HeightsParts.pass_on(self, &"ball", [hole, strokes[hole], pos, _under > 0.0], true)
	if _under > 0.0:
		_under -= delta
		if _under <= 0.0:
			_ball.show()
			pos = Vector2(_out[3], _out[4])
			vel = Vector2(_out[5], _out[6])
			_put(hole, pos)
		return
	var result := ""
	var n := 6
	for i in n:
		result = step(delta / n)
		if result:
			break
	_show_ball(hole, pos)
	match result:
		"cup":
			_finish_hole()
		"wet":
			if Coop.host:
				_splash(hole)
			strokes[hole] += 1
			pos = _last
			_card_says(&"wet")
			vel = Vector2.ZERO
			_put(hole, pos)
			_settle()
		"shaft":
			_under = 0.9
			_ball.hide()
			HeightsParts.chirp(self, "golf_cup", 0.8)
	if rolling:
		_still = _still + delta if vel.length() < 0.05 else 0.0
		if _still > 0.25:
			_settle()

func _show_ball(i: int, at: Vector2) -> void:
	var ball := _balls[i]
	var before := ball.position
	_put(i, at)
	var moved := ball.position - before
	if moved.length() > 0.0005:
		ball.rotate(Vector3(moved.z, 0, -moved.x).normalized(), moved.length() / BALL)

## Heard and seen by both when the host does it.
func _splash(i: int) -> void:
	Sfx.play(&"splash", _balls[i].global_position)
	Fx.burst(&"splash", _balls[i].global_position, Vector3.UP, 0.5)

func _settle() -> void:
	rolling = false
	vel = Vector2.ZERO
	_last = pos
	_armed = false
	if strokes[hole] >= MAX_STROKES:
		# Eight is enough for anybody
		pos = Vector2(holes[hole].cup[0], holes[hole].cup[1])
		_put(hole, pos)
		_finish_hole()
		return
	_card_says(&"rest")
	var to := Vector2(holes[hole].cup[0], holes[hole].cup[1]) - pos
	if to.length() > 0.2:
		aim = atan2(-to.x, -to.y)

func _finish_hole() -> void:
	var i := hole
	rolling = true
	done[i] = true
	strokes[i] = mini(strokes[i], MAX_STROKES)
	_card_says(&"in")
	HeightsParts.chirp(self, "golf_cup")
	_put(i, Vector2(holes[i].cup[0], holes[i].cup[1]))
	_balls[i].position.y -= 0.05
	var over: int = strokes[i] - int(holes[i].par)
	var word := "Hole in one!" if strokes[i] == 1 else ("Under par!" if over < 0 else ("Par" if over == 0 else ("It is only a game" if over < 3 else "Haldie saw nothing")))
	_card.score(word)
	_sunk = true
	await get_tree().create_timer(1.3, false).timeout
	if playing and hole == i:
		rolling = false
		leave()
	if Coop.host:
		holed.emit(i, strokes[i])

# ---- the other one's ball ----------------------------------------------

func _card_says(what: StringName) -> void:
	HeightsParts.pass_on(self, &"card", [hole, what, pos])

## The hole they stand at is closed to this one until they leave it.
func _they_play(i: int) -> void:
	if _theirs >= 0 and not done[_theirs]:
		_balls[_theirs].show()
		_put(_theirs, _their_rest)
		_tees[_theirs].enabled = not (playing and hole == _theirs)
	_theirs = i
	if i >= 0:
		_tees[i].enabled = false
		_their_rest = Vector2(_balls[i].position.x, _balls[i].position.z)
		_their_ball = _their_rest

func _their_card(i: int, what: StringName, at: Vector2) -> void:
	_their_ball = at
	_balls[i].show()
	match what:
		&"putt":
			HeightsParts.play(self, "golf_tap", _balls[i].position, -4.0)
			if is_instance_valid(Coop.people.partner.diver):
				Coop.people.partner.diver._swing = 1.0
		&"in":
			done[i] = true
			_theirs = -1
			HeightsParts.play(self, "golf_cup", _balls[i].position)
			_put(i, Vector2(holes[i].cup[0], holes[i].cup[1]))
			_balls[i].position.y -= 0.05
		_:
			_their_rest = at

func coop_told(what: StringName, value: Variant) -> void:
	if Coop.host:
		return
	match what:
		&"tee":
			# Both stepped up at once: the host was first
			if playing and hole == value:
				leave()
			_they_play(value)
		&"ball":
			_their_word(value)
		&"card":
			if value[0] == _theirs:
				_their_card(value[0], value[1], value[2])

func coop_asked(player: Player, what: StringName, value: Variant) -> void:
	match what:
		&"tee":
			if not value is int or value < -1 or value >= holes.size():
				return
			if value < 0 or not done[value] and not (playing and hole == value) and player.global_position.distance_to(_balls[value].global_position) < 7.0:
				_they_play(value)
		&"ball":
			if value is Array and value.size() == 4 and value[0] is int and value[1] is int and value[2] is Vector2 and value[3] is bool:
				_their_word(value)
		&"card":
			if value is Array and value.size() == 3 and value[0] is int and value[1] is StringName and value[2] is Vector2 and value[0] == _theirs and _on_felt(value[0], value[2]):
				_count(value[0], value[1], value[2])

func _their_word(value: Array) -> void:
	# From before the ball went into the water, or before it came to rest: too late
	if value[0] == _theirs and value[1] >= strokes[_theirs] and _on_felt(_theirs, value[2]):
		_their_ball = value[2]
		_balls[_theirs].visible = not value[3]

## Host: a stroke of theirs. The count is kept here.
func _count(i: int, what: StringName, at: Vector2) -> void:
	match what:
		&"putt":
			strokes[i] += 1
		&"wet":
			_splash(i)
			strokes[i] += 1
		&"in":
			var home: bool = at.y < holes[i].goal + 0.1 if holes[i].goal != 0.0 else at.distance_to(Vector2(holes[i].cup[0], holes[i].cup[1])) < CUP * 2.0
			if not home or strokes[i] == 0:
				return
		&"rest":
			pass
		_:
			return
	strokes[i] = mini(strokes[i], MAX_STROKES + 1 if what == &"wet" else MAX_STROKES)
	_their_card(i, what, at)
	if done[i]:
		holed.emit(i, strokes[i])

func _on_felt(i: int, at: Vector2) -> bool:
	return at.distance_to(Vector2(holes[i].tee[0], holes[i].tee[1])) < 40.0

func played() -> int:
	return done.count(true)

func total() -> int:
	var sum := 0
	for i in done.size():
		if done[i]:
			sum += strokes[i]
	return sum
