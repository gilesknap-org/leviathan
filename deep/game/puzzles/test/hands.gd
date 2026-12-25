extends Node
# Plays quiet puzzles as a person does: walks with W or the left stick, looks with the mouse or the right stick,
# presses, holds and pulls. Everything goes through Input.

var player: Player
var puzzle: QuietPuzzle
var pad := false
var trouble: Array[String] = []

func setup(who: Player, what: QuietPuzzle, with_pad: bool) -> void:
	player = who
	puzzle = what
	pad = with_pad

# ---- events ------------------------------------------------------------

func key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func axis(which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)

func button(on: bool) -> void:
	if pad:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_X
		e.pressed = on
		Input.parse_input_event(e)
	else:
		key(KEY_E, on)

func mouse(radians: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.screen_relative = radians / (PlayerView.MOUSE * Settings.num(&"mouse_sensitivity"))
	e.relative = e.screen_relative
	Input.parse_input_event(e)

func still() -> void:
	if pad:
		for a: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			axis(a, 0.0)
	else:
		key(KEY_W, false)

func tick(n := 1) -> void:
	for i in n:
		await get_tree().process_frame

# ---- body --------------------------------------------------------------

## Yaw and pitch still to turn to face a point.
func off(point: Vector3) -> Vector2:
	var to := point - player.view.aim_origin()
	var yaw := atan2(-to.x, -to.z)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	return Vector2(wrapf(player.view.yaw - yaw, -PI, PI), player.view.pitch - pitch)

func turn(point: Vector3) -> float:
	var d := off(point)
	if pad:
		axis(JOY_AXIS_RIGHT_X, clampf(d.x * 5.0, -1.0, 1.0) if absf(d.x) > 0.02 else 0.0)
		axis(JOY_AXIS_RIGHT_Y, clampf(d.y * 5.0, -1.0, 1.0) if absf(d.y) > 0.02 else 0.0)
	else:
		# The view answers a frame later, so go most of the way, not all of it.
		mouse((d * 0.35).limit_length(0.12))
	return d.length()

func walk(goal: Vector3, close := 0.35, limit := 14.0) -> bool:
	var map := get_viewport().world_3d.navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, goal, true)
	var next := 1
	var time := 0.0
	var stuck := 0.0
	while time < limit:
		var here := player.global_position
		if Vector2(here.x - goal.x, here.z - goal.z).length() < close:
			still()
			return true
		while next < path.size() - 1 and Vector2(here.x - path[next].x, here.z - path[next].z).length() < 0.3:
			next += 1
		var to := path[next] if next < path.size() else goal
		to.y = here.y + 1.5
		var d := off(to)
		turn(to)
		var go := absf(d.x) < 0.5
		if pad:
			axis(JOY_AXIS_LEFT_Y, -1.0 if go else 0.0)
		else:
			key(KEY_W, go)
		await tick()
		time += get_process_delta_time()
		if go and player.global_position.distance_to(here) < 0.004:
			stuck += get_process_delta_time()
			if stuck > 1.2:
				break
		else:
			stuck = 0.0
	still()
	return false

## Where to stand for a piece: a place on the floor from which it is in reach and under the eye.
func stand_for(piece: PuzzlePiece) -> Vector3:
	if puzzle.has_method(&"stand_for"):
		return puzzle.to_global(puzzle.call(&"stand_for", piece))
	var at := piece.global_transform * piece.box.get_center()
	var map := get_viewport().world_3d.navigation_map
	var best := at
	var least := INF
	for ring: float in [1.3, 1.0, 1.7]:
		for i in 16:
			var a := TAU * i / 16.0
			var p := at + Vector3(cos(a), 0, sin(a)) * ring
			p.y = puzzle.global_position.y
			var near := NavigationServer3D.map_get_closest_point(map, p)
			var miss := Vector2(near.x - p.x, near.z - p.z).length() * 4.0
			var walkway := NavigationServer3D.map_get_path(map, player.global_position, near, true)
			if walkway.is_empty() or walkway[-1].distance_to(near) > 0.4:
				continue
			var facing := (near + Vector3.UP * 1.6 - at).normalized().dot(piece.global_basis.z)
			var cost := miss + (1.0 - facing) * 0.8 + near.distance_to(player.global_position) * 0.05 + absf(ring - 1.3)
			if cost < least:
				least = cost
				best = near
	return best

## Look at a piece until it answers.
func aim(piece: PuzzlePiece, limit := 5.0) -> bool:
	var time := 0.0
	while time < limit:
		var at := piece.global_transform * piece.box.get_center()
		var d := turn(at)
		await tick()
		time += get_process_delta_time()
		if d < 0.05 and player.interact.target == piece:
			still()
			await tick(2)
			if player.interact.target == piece:
				return true
	still()
	return false

func reach(piece: PuzzlePiece) -> bool:
	if player.interact.target == piece:
		return true
	var at := piece.global_transform * piece.box.get_center()
	var eye := player.view.aim_origin()
	if eye.distance_to(at) < PlayerInteract.REACH + piece.extra_reach - 0.3 and await aim(piece, 2.0):
		return true
	await walk(stand_for(piece))
	return await aim(piece)

## Carry out [piece, place] by hand. Alternates taps and pulls so that both are proved.
func make(move: Array, pulling: bool) -> bool:
	var piece: PuzzlePiece = move[0]
	if not await reach(piece):
		trouble.append("cannot get at %s from %s (sees %s)" % [piece.name, player.global_position.snappedf(0.01), player.interact.target])
		return false
	var goal := int(move[1])
	if piece is KeyPiece:
		button(true)
		await tick(3)
		button(false)
		await tick(4)
		if puzzle.has_method(&"rest_after"):
			await get_tree().create_timer(maxf(puzzle.call(&"rest_after"), 0.0)).timeout
		return true
	if piece is CarryPiece:
		var set_: CarrySet = (piece as CarryPiece).carry
		for target: PuzzlePiece in [piece, set_.slots[goal]]:
			if not await reach(target):
				trouble.append("cannot get at %s" % target.name)
				return false
			button(true)
			await tick(3)
			button(false)
			await tick(20)
		return piece.value == goal
	if not pulling:
		for i in piece.count + 1:
			if piece.value == goal:
				return true
			# What was pushed away has to be followed.
			if not await reach(piece):
				break
			var was := piece.value
			button(true)
			await tick(3)
			button(false)
			await tick(8)
			if piece.value == was and i > 1:
				break
		if piece.value == goal:
			return true
	return await pull(piece, goal)

func pull(piece: PuzzlePiece, goal: int) -> bool:
	if not await reach(piece):
		return false
	button(true)
	await tick(4)
	if not piece.held:
		button(false)
		trouble.append("%s was not gripped" % piece.name)
		return false
	var time := 0.0
	while piece.value != goal and time < 4.0:
		var left := float(goal - piece.value)
		if piece.wraps:
			left = wrapf(left, -piece.count * 0.5, piece.count * 0.5)
		# Try both ways of moving the hand and keep the one that helps, as anyone would.
		var eye := player.view.aim_origin()
		var far := eye.distance_to(piece.global_position)
		var basis_ := player.view.camera.global_basis
		var x := piece.reading(Vector2(1, 0), basis_, far)
		var y := piece.reading(Vector2(0, 1), basis_, far)
		var way := Vector2(x, y).normalized() * signf(left)
		if pad:
			axis(JOY_AXIS_RIGHT_X, way.x * 0.55)
			axis(JOY_AXIS_RIGHT_Y, way.y * 0.55)
		else:
			mouse(way * 0.012)
		await tick()
		time += get_process_delta_time()
	still()
	await tick(3)
	button(false)
	await tick(10)
	return piece.value == goal
