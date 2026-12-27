extends RefCounted
# The Line by itself: what it does to two people on an empty stage.

const CASES := ["hang", "haul", "tow", "swing", "pump", "solo_swing", "wrap", "drop", "leap", "clip_rules", "leash", "stray", "two_ways", "seen"]

var _bad: Array[String] = []
var s: CoopStage

func run(tree: SceneTree, case: String) -> Array[String]:
	_bad = []
	s = CoopStage.new()
	# A deck at 10 m with an edge at z = 0, and the ground far below.
	s.starts = [Vector3(0, 10, 2), Vector3(0, 10, 0.5)]
	s.slab(Vector3(-6, 9.5, 0), Vector3(6, 10, 10))
	s.slab(Vector3(-20, -1, -30), Vector3(20, 0, 20))
	s.ring("running", Vector3(0, 16, -9), "Wheel")
	s.ring("anchor", Vector3(5, 11.5, 6), "Plate")
	s.ring("anchor", Vector3(-5, 11.5, 6), "Plate2")
	tree.root.add_child(s)
	tree.current_scene = s
	await s.ticks(20)
	await call(case)
	s.queue_free()
	await tree.process_frame
	await tree.process_frame
	return _bad

func _check(good: bool, text: String) -> void:
	if not good:
		_bad.append(text)

func _note(text: String) -> void:
	print("      . ", text)

func _join() -> void:
	s.pa.look = s.b.global_position + Vector3.UP * 1.1
	await s.ticks(4)
	s.pa.tap(&"grapple")
	await s.ticks(4)
	_check(s.line.ends == ["@0", "@1"], "a tap on the partner did not join the suits: %s" % [s.line.ends])

## A braced, B hanging just over the lip.
func _over(length := 4.0) -> void:
	await _join()
	s.pa.look = Vector3.INF
	s.pa.tap(&"crouch")
	await s.ticks(5)
	_check(s.pa.player.get_node("LineTool").braced, "crouch did not brace")
	s.pb.goal = Vector3(0, 10, -1.2)
	_check(await s.until(func() -> bool: return LineTool.of(s.b).hanging, 4.0), "B walked off the edge and is not hanging, at %s" % s.b.global_position)
	s.pb.goal = Vector3.INF
	s.pa.stick = Vector2(0, -1)
	await s.until(func() -> bool: return s.line.length >= length, 6.0)
	s.pa.stick = Vector2.ZERO
	await s.secs(0.5)

func hang() -> void:
	await _over(5.0)
	await s.secs(2.5)
	var was := s.b.global_position
	var a0 := s.a.global_position
	var low := INF
	var high := -INF
	for i in 180:
		await s.ticks(1)
		low = minf(low, s.b.global_position.y)
		high = maxf(high, s.b.global_position.y)
	_note("hung at %s, %d bends, wander %.3f, B drift %.2f" % [was, s.line.path.bends.size(), high - low, was.distance_to(s.b.global_position)])
	_check(high - low < 0.12, "hanging still, B bobs by %.2f m" % (high - low))
	_check(a0.distance_to(s.a.global_position) < 0.02, "the braced one moved %.2f m" % a0.distance_to(s.a.global_position))
	_check(s.line.path.bends.size() in [1, 2], "line should bend at the lip, bends %d" % s.line.path.bends.size())
	_check(absf(LineTool.of(s.a).tension - 1.0) < 0.25, "A should feel one player's weight, feels %.2f" % LineTool.of(s.a).tension)
	_check(s.line.used < s.line.length + 0.12, "line stretched: %.2f of %.2f" % [s.line.used, s.line.length])

func haul() -> void:
	await _over(6.0)
	var y := s.b.global_position.y
	s.pa.stick = Vector2(0, 1)
	await s.secs(1.0)
	var rate := s.b.global_position.y - y
	_note("hauled %.2f m in a second" % rate)
	_check(rate > 1.7 and rate < 2.8, "hauling lifts %.2f m a second" % rate)
	s.pb.look = s.b.global_position + Vector3(0, 2, 6)
	await s.until(func() -> bool: return s.line.length < 2.6, 5.0)
	s.pa.stick = Vector2.ZERO
	# At the lip B climbs over by hand, as from any ledge.
	s.pb.look = Vector3.INF
	s.pb.lean = Vector3(0, 0, 1)
	s.pa.stick = Vector2(0, 1)
	var up := await s.until(func() -> bool: return s.b.is_on_floor() and s.b.global_position.y > 9.9, 5.0)
	_check(up, "B could not get over the lip; at %s, line %.2f" % [s.b.global_position, s.line.length])

func tow() -> void:
	await _join()
	s.pa.look = Vector3.INF
	s.a.global_position = Vector3(0, 10.02, 6)
	await s.ticks(3)
	s.pb.goal = Vector3(0, 10, -2.0)
	await s.until(func() -> bool: return LineTool.of(s.b).hanging, 4.0)
	s.pb.goal = Vector3.INF
	var z := s.a.global_position.z
	await s.secs(1.0)
	var rate := z - s.a.global_position.z
	_note("unbraced partner towed at %.2f m/s" % rate)
	_check(rate > 0.8 and rate < 2.5, "towed at %.2f m/s" % rate)
	await s.secs(5.0)
	_check(s.a.global_position.y > 9.9 and LineTool.of(s.a).braced, "A should have dug in at the lip, is at %s" % s.a.global_position)
	_check(LineTool.of(s.b).hanging, "B should still hang")

func swing() -> void:
	await _over(6.0)
	var side := 0.0
	for i in 600:
		var v := s.b.velocity
		s.pb.lean = Vector3(signf(v.x) if absf(v.x) > 0.05 else 1.0, 0, 0)
		await s.ticks(1)
		side = maxf(side, absf(s.b.global_position.x))
	var hang_ := s.line.length - s.line.spent_beyond(1)
	var angle := rad_to_deg(asin(clampf(side / hang_, 0, 1)))
	_note("leaning reaches %.1f m to the side on %.1f m: %.0f degrees" % [side, hang_, angle])
	_check(angle > 30 and angle < 65, "leaning swings to %.0f degrees" % angle)

## A holds the drum through the wheel; B swings under it, with and without A's help.
func _wheel() -> void:
	await _join()
	s.pa.look = s.ring_at("Wheel") if s.has_method("ring_at") else (s.get_node("Wheel") as Node3D).global_position
	await s.ticks(4)
	s.pa.tap(&"grapple")
	await s.ticks(3)
	_check(s.line.over == "Wheel", "the line did not go through the running ring: over '%s'" % s.line.over)
	s.pa.look = Vector3.INF
	s.pa.tap(&"crouch")
	await s.ticks(4)
	s.pb.goal = Vector3(0, 10, -2)
	await s.until(func() -> bool: return LineTool.of(s.b).hanging, 5.0)
	s.pb.goal = Vector3.INF

## Degrees from hanging straight down.
func _reach_with(help: bool) -> float:
	var best := 0.0
	var tool := LineTool.of(s.b)
	for i in 1500:
		var v := s.b.velocity
		s.pb.lean = Vector3(signf(v.x) if absf(v.x) > 0.05 else 1.0, 0, clampf(-v.z, -1, 1))
		if help and tool.hanging:
			var hang_ := s.line.length - s.line.spent_beyond(1)
			var x := absf(s.b.global_position.x) / hang_
			# In past the bottom, out on the way back from the end.
			var back := v.x * s.b.global_position.x < 0.0
			s.pa.stick = Vector2(0, 1 if x < 0.3 and absf(v.x) > 1.0 and hang_ > 6.0 else (-1 if x > 0.3 and back and hang_ < 8.5 else 0))
		await s.ticks(1)
		var off := CoopLine.chest(s.b) - s.line.pivot_for(1)
		if tool.hanging and off.length() > 1.0:
			best = maxf(best, rad_to_deg(off.angle_to(Vector3.DOWN)))
	return best

func pump() -> void:
	await _wheel()
	var alone := await _reach_with(false)
	var with := await _reach_with(true)
	_note("swing under the wheel: %.0f degrees leaning only, %.0f with the partner pumping" % [alone, with])
	_check(with > alone + 12.0, "pumping should make a clear difference: %.0f against %.0f" % [with, alone])

func solo_swing() -> void:
	# One end tied off at the wall: no drum to work, only leaning.
	await _wheel()
	s.line.ask(&"clip", 0, "Plate")
	await s.ticks(5)
	_check(s.line.ends.has("Plate") and s.line.ends.has("@1") and s.line.over == "Wheel", "tying off: %s over %s" % [s.line.ends, s.line.over])
	_check(LineTool.of(s.b).hanging, "B should be held by the wall now")

func wrap() -> void:
	s.slab(Vector3(-1, 10, 4), Vector3(1, 14, 5))
	await _join()
	s.pa.look = Vector3.INF
	s.a.global_position = Vector3(0, 10.02, 7)
	s.b.global_position = Vector3(4, 10.02, 7)
	s.line.path.clear()
	await s.ticks(5)
	s.pb.goal = Vector3(4, 10, 2)
	await s.until(s.pb.there, 5.0)
	s.pb.goal = Vector3(0, 10, 2)
	await s.until(s.pb.there, 5.0)
	_check(s.line.path.bends.size() in [1, 2], "round a pillar the line should bend, bends %d" % s.line.path.bends.size())
	s.pb.goal = Vector3(4, 10, 2)
	await s.until(s.pb.there, 5.0)
	s.pb.goal = Vector3(4, 10, 7)
	await s.until(s.pb.there, 5.0)
	await s.ticks(5)
	_check(s.line.path.bends.is_empty(), "back again the line should be straight, bends %d" % s.line.path.bends.size())

## Falls onto a tight line at speed and it holds without a spring.
func drop() -> void:
	await _join()
	s.pa.look = Vector3.INF
	s.pa.tap(&"crouch")
	await s.ticks(4)
	s.pa.stick = Vector2(0, -1)
	await s.until(func() -> bool: return s.line.length > 7.0, 6.0)
	s.pa.stick = Vector2.ZERO
	s.b.global_position = Vector3(0, 10.3, -1.0)
	var worst := 0.0
	for i in 240:
		await s.ticks(1)
		worst = maxf(worst, s.line.used - s.line.length)
	_note("falling on to 7 m stretches it by %.2f m" % worst)
	_check(worst < 0.7, "stretched %.2f m" % worst)
	_check(LineTool.of(s.b).hanging and s.b.velocity.length() < 6.0, "should be hanging, speed %.1f" % s.b.velocity.length())

func leap() -> void:
	await _wheel()
	await _reach_with(true)
	var ok := false
	for i in 600:
		var v := s.b.velocity
		s.pb.lean = Vector3(signf(v.x), 0, clampf(-v.z, -1, 1))
		await s.ticks(1)
		if s.b.velocity.x > 5.0 and s.b.velocity.y > 0.5:
			ok = true
			break
	_check(ok, "never got up speed")
	s.pb.tap(&"jump")
	await s.ticks(3)
	_note("left with %s" % s.b.velocity)
	_check(not s.line.strung(), "jumping off should let go")
	_check(s.b.velocity.x > 4.5 and s.b.velocity.y > 3.5, "should keep speed when leaping: %s" % s.b.velocity)

func clip_rules() -> void:
	await _join()
	s.pa.look = Vector3(0, 30, 40)
	await s.ticks(3)
	s.pa.tap(&"grapple")
	await s.ticks(20)
	_check(not s.line.strung(), "a tap at nothing should let go")
	s.line.ask(&"clip", 0, "Plate")
	await s.ticks(2)
	_check(s.line.ends == ["@0", "Plate"], "first ring: %s" % [s.line.ends])
	s.line.ask(&"clip", 0, "Plate2")
	await s.ticks(2)
	_check(s.line.ends.has("Plate") and s.line.ends.has("Plate2"), "second ring should string it between: %s" % [s.line.ends])
	s.line.ask(&"clip", 1, "Plate")
	await s.ticks(2)
	_check(s.line.ends.has("@1") and s.line.ends.has("Plate2"), "either player can take an end back: %s" % [s.line.ends])
	s.line.ask(&"clip", 0, "@1")
	await s.ticks(2)
	_check(s.line.holds(0) and s.line.holds(1), "partner: %s" % [s.line.ends])

## Walking apart: the drum runs out at 24 m and nobody is flung.
func leash() -> void:
	s.slab(Vector3(-60, 9.5, 10), Vector3(60, 10, 14))
	s.a.global_position = Vector3(0, 10.02, 12)
	s.b.global_position = Vector3(2, 10.02, 12)
	await s.ticks(10)
	await _join()
	s.pa.look = Vector3.INF
	s.pb.goal = Vector3(50, 10, 12)
	s.pb.run_to = true
	var fastest := 0.0
	for i in 480:
		await s.ticks(1)
		fastest = maxf(fastest, s.b.velocity.length())
	var apart := s.a.global_position.distance_to(s.b.global_position)
	_note("walked apart to %.1f m, fastest %.1f" % [apart, fastest])
	_check(apart < 24.6 or s.a.global_position.x > 3.0, "line ran out past the drum: %.1f" % apart)
	_check(fastest < 9.0, "flung at %.1f" % fastest)

## Nonsense: both let go, die, leave, or are thrown about while roped. Nothing may stick or shoot off.
func stray() -> void:
	await _over(5.0)
	s.a.alive = false
	await s.ticks(5)
	_check(not s.line.strung(), "a dead partner should free the line")
	s.a.alive = true
	s.b.place(Transform3D(Basis.IDENTITY, Vector3(0, 10.05, 1)))
	await s.ticks(20)
	await _over(4.0)
	s.b.motor.push(Vector3(30, 12, 0))
	var far := 0.0
	for i in 240:
		await s.ticks(1)
		far = maxf(far, s.b.velocity.length())
		if not s.b.global_position.is_finite():
			_check(false, "position is not a number")
			return
	_check(far < 20.0, "thrown to %.1f m/s" % far)
	s.b.queue_free()
	await s.ticks(5)
	_check(not s.line.strung(), "a partner who left should free the line")

## The other machine has the line round a corner that this one does not see: it must count here too, for as long as it does
## there. Else one of the two is held by a line that hangs slack in the hands of the other.
func two_ways() -> void:
	await _over(4.0)
	var l := s.line
	var theirs := l.path.lay()
	_check(not theirs.is_empty(), "the line should bend at the lip")
	theirs.insert(0, l.points[0] + Vector3(1.5, 0.5, 0.0))
	var own := l.used
	l._lay = theirs
	var least := INF
	for i in 90:
		await s.ticks(1)
		l._measure()
		l._agree()
		if i > 40:
			least = minf(least, l.used)
	_note("%.2f m by itself, %.2f m the other way round" % [own, least])
	_check(least > own + 0.5, "the way round of the host counts for a moment only: %.2f m, by itself %.2f m" % [least, own])
	l._measure()
	l._lay = l.path.lay()
	l._agree()
	_check(l.used < own + 0.3, "the line has not come back to its own way: %.2f m, was %.2f m" % [l.used, own])

## Drawn well clear of the eye, whether one crouches with it, hangs from it or turns about on it.
func seen() -> void:
	await _over(5.0)
	s.pa.hold(&"crouch")
	await s.secs(0.5)
	# That was a second press, so they stand loose by now: brace again, and stay down.
	if not LineTool.of(s.a).braced:
		s.pa.tap(&"crouch")
		await s.secs(0.5)
	var view: LineView = s.line.find_children("*", "LineView", true, false)[0]
	for who: Player in [s.a, s.b]:
		who.view.camera.make_current()
		await s.secs(0.5)
		var near := 9.0
		for i in 90:
			who.view.set_facing(i * TAU / 90.0, -0.6)
			await s.get_tree().process_frame
			for p: Vector3 in view.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				near = minf(near, p.distance_to(who.view.camera.global_position))
		_note("%s, eye at %.2f: nearest %.2f m" % [who.name, who.motor.eye, near])
		_check(near > 0.25, "the Line is drawn %.2f m from the eye of %s" % [near, who.name])
