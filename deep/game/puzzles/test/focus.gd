extends Node
# Does the pipe in the middle of the screen light, at once, and is it the one that turns? Measured at the boiler's
# wall with the hand of hands.gd, from three places where a person would stand.
#   run.sh headless --fixed-fps 60 --script res://puzzles/test/run.gd -- boiler focus [say=1]

const STANDS := {front = Vector3(-0.1, 0, -7.2), aslant = Vector3(-2.6, 0, -7.9), close = Vector3(1.0, 0, -8.35)}
const HOT := 0.5

var hands: Node
var puzzle: BoilerPuzzle
var player: Player
var loud := false
var pad := true

func go(with: Node, talk: bool, hands_ := [true, false], places := STANDS.keys()) -> Array[String]:
	hands = with
	puzzle = hands.puzzle
	player = hands.player
	loud = talk
	# Only turned to and fro here: nobody wants it solved half way.
	puzzle.set_physics_process(true)
	var bad: Array[String] = []
	for with_pad: bool in hands_:
		pad = with_pad
		hands.pad = pad
		Controls.pad_active = pad
		for place: String in places:
			player.global_position = puzzle.to_global(STANDS[place])
			player.velocity = Vector3.ZERO
			player.reset_physics_interpolation()
			await hands.tick(6)
			for pace: String in ["slow", "quick"]:
				for down: bool in [false, true]:
					bad.append_array(await _sweep(place, pace, down))
			bad.append_array(await _row(place))
		if "front" in places:
			bad.append_array(await _slant())
			bad.append_array(await _pulls())
	if hands_[0]:
		bad.append_array(await _flicks())
	return bad

func _say(text: String) -> void:
	if loud:
		print("     ", text)

# ---- what the eye sees -------------------------------------------------

func _spot() -> Vector2:
	var eye := puzzle.to_local(player.view.aim_origin())
	var d := puzzle.global_basis.inverse() * player.view.forward()
	var at := eye + d * ((BoilerPuzzle.FIRST.z - eye.z) / d.z)
	return Vector2(at.x - BoilerPuzzle.FIRST.x, BoilerPuzzle.FIRST.y - at.y) / BoilerPuzzle.TILE

func _seen() -> PuzzlePiece:
	return _pipe(Vector2i(_spot().round()))

func _pipe(t: Vector2i) -> PuzzlePiece:
	if t.x < 0 or t.y < 0 or t.x >= BoilerPuzzle.W or t.y >= BoilerPuzzle.H or BoilerPuzzle.KINDS[t.y][t.x] == ".":
		return null
	return puzzle.piece(BoilerPuzzle.tile_name(t))

func _lit(p: PuzzlePiece) -> bool:
	return p != null and p._hot >= HOT

func _face(spot: Vector2) -> void:
	var at := puzzle.to_global(BoilerPuzzle.FIRST + Vector3(spot.x, -spot.y, 0) * BoilerPuzzle.TILE)
	for i in 3:
		var d: Vector2 = hands.off(at)
		player.view.set_facing(player.view.yaw - d.x, player.view.pitch - d.y)
		await hands.tick()
	await hands.tick(14)

func _push(way: Vector2) -> void:
	if pad:
		hands.axis(JOY_AXIS_RIGHT_X, way.x)
		hands.axis(JOY_AXIS_RIGHT_Y, way.y)
	elif way:
		# As far as the stick would go in this time.
		hands.mouse(way * way.length() * 0.036)

# ---- from pipe to pipe -------------------------------------------------

## Pass over pipes without pressing: how far past the border, and how long after it, does the new one glow alone?
func _sweep(place: String, pace: String, down: bool) -> Array[String]:
	var hard := 0.42 if pace == "slow" else 0.75
	var way := Vector2.DOWN if down else Vector2.RIGHT
	var lines := [Vector2i(1, 0), Vector2i(2, 0), Vector2i(4, 0)] if down else [Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 0)]
	var late: Array[float] = []
	var past: Array[float] = []
	var both := 0
	var wrong := 0
	var frames := 0
	for line: Vector2i in lines:
		await _face(Vector2(line) - way * 0.2)
		var was := _seen()
		var since := -1
		var border := 0.0
		for i in 900:
			_push(way * hard)
			await get_tree().physics_frame
			await hands.tick()
			var spot := _spot()
			# Along the row, as an eye goes, and not in the arc of a head that only turns.
			var stray := spot.x - line.x if down else spot.y - line.y
			if down:
				player.view.yaw += stray * 0.1
			else:
				player.view.pitch += stray * 0.1
			var along := spot.y if down else spot.x
			if along > (BoilerPuzzle.H if down else BoilerPuzzle.W) - 0.6:
				break
			var now := _seen()
			if now and player.view.aim_origin().distance_to(now.global_position) > PlayerInteract.REACH + now.extra_reach - 0.1:
				now = null
			if now != was:
				if since >= 0 and was:
					late.append(INF)
				was = now
				border = roundf(along) - 0.5
				since = 0 if now else -1
			if not now:
				continue
			frames += 1
			if puzzle.aimed != now or player.interact.target != now:
				wrong += 1
				var instead := "%s seen, %s chosen, %s answers, from %s" % [now.name, puzzle.aimed.name if puzzle.aimed else &"nothing",
					player.interact.target.name if player.interact.target else &"nothing", _spot().snappedf(0.01)]
				if since > 3 or since < 0:
					_say("  " + instead)
			var others := puzzle.pieces.filter(func(p: PuzzlePiece) -> bool: return p != now and _lit(p))
			if _lit(now) and others:
				both += 1
			if since >= 0:
				if _lit(now) and not others:
					late.append(since * 1000.0 / 60.0)
					past.append((along - border) * BoilerPuzzle.TILE * 100.0)
					since = -1
				else:
					since += 1
		hands.still()
		await hands.tick(4)
	var never := late.filter(func(t: float) -> bool: return t == INF).size()
	late = late.filter(func(t: float) -> bool: return t < INF)
	var name_ := "%s, %s, %s %s" % ["pad  " if pad else "mouse", place, pace, "down" if down else "across"]
	_say("%s: %d borders, lit alone after %.0f ms (worst %.0f), %.0f cm past the border (worst %.0f), never %d; both glow %d, not the one seen %d of %d frames" % [
		name_, late.size() + never, _mean(late), _most(late), _mean(past), _most(past), never, both, wrong, frames])
	var bad: Array[String] = []
	if never:
		bad.append("%s: %d pipes passed without glowing" % [name_, never])
	if _most(late) > 70.0:
		bad.append("%s: a pipe glows only %.0f ms after it is looked at" % [name_, _most(late)])
	return bad

## Tap, on to the next, tap: the hand does not wait for the button to come up. The thumb goes for the time that would
## bring a free look to the next pipe, and the tap is on what the eye then sees.
func _row(place: String) -> Array[String]:
	var bad: Array[String] = []
	var said := []
	for overlap: int in [0, 3, 6]:
		await _face(Vector2(0, 2))
		var meant := 0
		var right := 0
		for step in 5:
			var t := Vector2i(step, 2)
			var p := _pipe(t)
			var before := puzzle.pieces.map(func(q: PuzzlePiece) -> int: return q.value)
			hands.button(true)
			# Down for a tenth of a second; the thumb starts so many frames before it is up.
			var left := await _frames_for(t, t + Vector2i.RIGHT)
			for i in maxi(6, 6 - overlap + left):
				_push(Vector2(0.6, 0) if i >= 6 - overlap and i < 6 - overlap + left else Vector2.ZERO)
				if i == 6:
					hands.button(false)
				await hands.tick()
			hands.button(false)
			_push(Vector2.ZERO)
			await hands.tick(8)
			var turned := []
			for i in puzzle.pieces.size():
				if puzzle.pieces[i].value != before[i]:
					turned.append([puzzle.pieces[i], posmod(puzzle.pieces[i].value - before[i], puzzle.pieces[i].count)])
			if p:
				meant += 1
				if turned.size() == 1 and turned[0][0] == p and turned[0][1] == 1:
					right += 1
			said.append("%.2f" % (_spot().x - step))
			await _face(Vector2(t + Vector2i.RIGHT)) if absf(_spot().x - step - 1) > 0.5 else await hands.tick(6)
		var name_ := "%s, %s, tap along a row, thumb off %d ms early" % ["pad  " if pad else "mouse", place, overlap * 1000 / 60]
		_say("%s: %d of %d taps right; tiles gone each time (1 is meant): %s" % [name_, right, meant, " ".join(said)])
		if right < meant:
			bad.append("%s: %d of %d taps turned the pipe that was looked at" % [name_, right, meant])
		said.clear()
	return bad

## How many frames of stick 0.6 bring a free look from the middle of one pipe to the next.
func _frames_for(from: Vector2i, to: Vector2i) -> int:
	var eye := puzzle.to_local(player.view.aim_origin())
	var a := BoilerPuzzle.tile_at(from) - eye
	var b := BoilerPuzzle.tile_at(to) - eye
	var angle := absf(wrapf(atan2(a.x, -a.z) - atan2(b.x, -b.z), -PI, PI))
	var stick := PlayerView.shape_stick(Vector2(0.6, 0), Settings.num(&"dead_zone"), Settings.num(&"outer_zone"), Settings.num(&"pad_curve")).x
	return roundi(angle / ((stick * PlayerView.PAD_RATE.x * Settings.num(&"pad_sensitivity_x")) if pad else 0.36 * 0.036) * (60.0 if pad else 1.0))

func _in_front() -> void:
	player.global_position = puzzle.to_global(STANDS.front)
	player.reset_physics_interpolation()
	await hands.tick(6)

## Tap, and look on to the pipe across and down from it while the button is still down.
func _slant() -> Array[String]:
	await _in_front()
	await _face(Vector2(1, 2))
	var p := _pipe(Vector2i(1, 2))
	var value := p.value
	var way: Vector2 = hands.off(puzzle.to_global(BoilerPuzzle.tile_at(Vector2i(2, 3))))
	hands.button(true)
	for i in 6:
		if pad:
			hands.axis(JOY_AXIS_RIGHT_X, 1.0)
			hands.axis(JOY_AXIS_RIGHT_Y, 1.0)
		else:
			hands.mouse(way / 6.0)
		await hands.tick()
	hands.still()
	hands.button(false)
	await hands.tick(10)
	var on := _pipe(Vector2i(2, 3))
	var name_ := "%s, tap and on across and down" % ["pad  " if pad else "mouse"]
	_say("%s: turned %d, now at %s, %s answers" % [name_, posmod(p.value - value, 4), _spot().snappedf(0.01), player.interact.target])
	if posmod(p.value - value, 4) != 1 or not pad and player.interact.target != on:
		return ["%s: it is not so" % name_]
	return []

## Hold and pull to the left: it turns back one place, and the eye is still on it.
func _pulls() -> Array[String]:
	await _in_front()
	await _face(Vector2(2, 2))
	var p := _pipe(Vector2i(2, 2))
	var value := p.value
	var from := player.view.yaw
	hands.button(true)
	await hands.tick(8)
	for i in 60:
		if posmod(p.value - value, 4) == 3:
			break
		if pad:
			hands.axis(JOY_AXIS_RIGHT_X, -0.6)
		else:
			hands.mouse(Vector2(-0.015, 0))
		await hands.tick()
	hands.still()
	await hands.tick(3)
	hands.button(false)
	await hands.tick(10)
	var name_ := "%s, hold and pull to the left" % ["pad  " if pad else "mouse"]
	var moved := absf(from - player.view.yaw)
	_say("%s: turned %d, the view has moved %.2f degrees, %s answers" % [name_, posmod(p.value - value, 4), rad_to_deg(moved), player.interact.target])
	if posmod(p.value - value, 4) != 3 or moved > 0.005 or player.interact.target != p:
		return ["%s: it is not so" % name_]
	return []

## The same flick of the thumb with and without a tap in it: how much of the look is lost?
func _flicks() -> Array[String]:
	var bad: Array[String] = []
	pad = true
	hands.pad = true
	Controls.pad_active = true
	player.global_position = puzzle.to_global(STANDS.front)
	player.reset_physics_interpolation()
	await hands.tick(6)
	for hard: float in [0.6, 0.9]:
		var n := 14 if hard < 0.8 else 6
		var free := 0.0
		for start: int in [99, -4, 0, 3, 6, 8]:
			await _face(Vector2(0, 1))
			var p := _pipe(Vector2i(0, 1))
			var value := p.value
			var from := player.view.yaw
			for i in range(-4, 30):
				if start < 99 and i == 0:
					hands.button(true)
				if i == 8:
					hands.button(false)
				var s := 0 if start == 99 else start
				_push(Vector2(hard, 0) if i >= s and i < s + n else Vector2.ZERO)
				await hands.tick()
			var went := absf(from - player.view.yaw)
			if start == 99:
				free = went
			else:
				var said := "flick %.1f for %d ms, begun %d ms after the button (down 133 ms): the view goes %.0f%% of the way (%.0f cm short), the pipe turns %d" % [
					hard, n * 1000 / 60, start * 1000 / 60, went / free * 100.0, (free - went) * 250.0, posmod(p.value - value, 4)]
				_say(said)
				if absf(went / free - 1.0) > 0.1 or posmod(p.value - value, 4) != 1:
					bad.append(said)
	return bad

func _mean(a: Array[float]) -> float:
	return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxi(a.size(), 1)

func _most(a: Array[float]) -> float:
	return a.max() if a else 0.0
