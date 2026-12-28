class_name RoomPlays extends RefCounted
# How two people play each room of the test level. Used by the solving pairs, and in part by those who misbehave.

var level: Level
var room: Node3D
var a: Pilot
var b: Pilot
var log_: Array[String] = []
var line: CoopLine:
	get:
		return CoopLine.current
## Ticks to allow for word to come back from another process.
var lag := 0

func note(text: String) -> void:
	print("      . ", text)

func fail(text: String) -> void:
	log_.append(text)

func check(good: bool, text: String) -> bool:
	if not good:
		log_.append(text)
	return good

func start(tree: SceneTree, number: int) -> void:
	CoopTest.only = number
	CoopTest.scripted = true
	Game.checkpoint_id = ""
	var test: CoopTest = load("res://levels/coop_test/coop_test.tscn").instantiate()
	level = test
	tree.root.add_child(level)
	tree.current_scene = level
	room = test.rooms[0]
	a = test.pilots[0]
	b = test.pilots[1]
	await ticks(30)

func end() -> void:
	level.queue_free()
	await level.get_tree().process_frame

## Give up this play wherever it has got to; whatever was waiting never wakes.
var stopped := false
signal _never

func stop() -> void:
	stopped = true
	a.rest()
	b.rest()

func _tick() -> void:
	if stopped:
		await _never
	await level.get_tree().physics_frame
	if stopped:
		await _never

func ticks(n: int) -> void:
	for i in n:
		await _tick()

func secs(t: float) -> void:
	await ticks(roundi(t * 60))

func until(when: Callable, most := 10.0) -> bool:
	for i in roundi(most * 60):
		if when.call():
			return true
		await _tick()
	return false

func at(p: Pilot) -> Vector3:
	return room.to_local(p.player.global_position)

## A LineTool, or in the two-process test the partner's reported one.
func tool(p: Pilot) -> Node:
	return p.line_tool()

func grounded(p: Pilot) -> bool:
	return Pair.grounded(p.player)

## As the host knows it.
func held(h: Handle) -> bool:
	return h._piece.hands(String(h.name)) > 0

func eye(p: Pilot) -> Vector3:
	return p.player.global_position + Vector3.UP * 1.64

func fork(p: Pilot) -> Node:
	return p.fork_tool()

## What stands against somebody who cannot get on.
func _touching(p: Pilot) -> Array:
	var ask := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.5
	body.height = 1.5
	ask.shape = body
	ask.transform = Transform3D(Basis(), p.player.global_position + Vector3.UP * 0.95)
	ask.collision_mask = p.player.collision_mask
	ask.exclude = [p.player.get_rid()]
	return p.player.get_world_3d().direct_space_state.intersect_shape(ask).map(func(hit: Dictionary) -> String:
		return "%s at %s" % ["/".join(String((hit.collider as Node).get_path()).split("/").slice(-3)), room.to_local((hit.collider as Node3D).global_position)])

## Walk through each point in turn.
func go(p: Pilot, path: Array, most := 10.0, run := false) -> bool:
	p.look = Vector3.INF
	p.lean = Vector3.ZERO
	p.run_to = run
	for step: Vector3 in path:
		p.goal = room.to_global(step)
		if not await until(p.there, most):
			var where := at(p)
			p.goal = Vector3.INF
			p.run_to = false
			var t := tool(p)
			var why := "" if not t is LineTool else " (alive %s, health %.0f, mode %s, braced %s, plug '%s', pins %s, hanging %s, stick %s, speed %s)" % [
				p.player.alive, p.player.health, p.player.motor.mode, t.braced, t.plug, t.pins, t.hanging, p.player.motor.input_vector(), p.player.velocity]
			fail("%s could not walk to %s, stuck at %s, touching %s%s" % [p.player.name, step, where, _touching(p), why])
			return false
	p.goal = Vector3.INF
	p.run_to = false
	await ticks(6)
	return true

func use(p: Pilot, thing: Interactable, most := 5.0) -> bool:
	p.use(thing)
	var ok := await until(func() -> bool: return not p.using(), most)
	p.look = Vector3.INF
	if not ok:
		p.rest()
		fail("%s could not use %s (%s) from %s" % [p.player.name, thing.name, thing.verb, at(p)])
	return ok

func grip(p: Pilot, thing: Handle) -> void:
	p.grip(thing)
	if not await until(func() -> bool: return held(thing), 1.0 + lag / 20.0):
		fail("%s could not take hold of %s from %s" % [p.player.name, thing.name, at(p)])
	await ticks(2)

func clip(p: Pilot, thing: Node3D) -> bool:
	p.look = CoopLine.chest(thing) if thing is CharacterBody3D else thing.global_position
	await ticks(4 + lag)
	var ok: bool = tool(p).target == thing
	p.tap(&"grapple")
	await ticks(4 + lag)
	p.look = Vector3.INF
	if not ok:
		fail("%s has no line on %s from %s: target %s, refused %s" % [p.player.name, thing.name, at(p), tool(p).target, tool(p).refused])
	return ok

## Unclip, as anybody does: look where there is nothing to clip to, and tap.
func let_line_go(p: Pilot) -> bool:
	for way: Vector3 in [Vector3(0, 6, 2), Vector3(2, 6, -2), Vector3(-2, 6, 0), Vector3(0, -6, 2)]:
		if not line.strung():
			break
		p.look = eye(p) + way
		await ticks(4 + lag)
		if not tool(p).target:
			p.tap(&"grapple")
			await ticks(8 + lag)
	p.look = Vector3.INF
	return check(not line.strung(), "%s could not let the line go at %s" % [p.player.name, at(p)])

func brace(p: Pilot, on := true) -> void:
	# Whoever dug in at the lip without crouching goes low first, and then up.
	for i in 2:
		if tool(p).braced != on:
			p.tap(&"crouch")
			await until(func() -> bool: return tool(p).braced == on, 1.0 + lag / 20.0)
	check(tool(p).braced == on, "%s brace %s failed at %s: ends %s, bends %d, line %.2f used %.2f, grips %s, partner %s" % [p.player.name, on, at(p), line.ends,
		line.path.bends.size(), line.length, line.used, line.grips, at(a if p == b else b)])

## Swing along `way` (world) until `when`, then leap.
func swing(p: Pilot, way: Vector3, when: Callable, most := 20.0, helper: Pilot = null, shortest := 5.0, longest := 9.0) -> bool:
	var t := tool(p)
	for i in roundi(most * 60):
		if when.call():
			if helper:
				helper.stick = Vector2.ZERO
			p.lean = way
			p.tap(&"jump")
			await ticks(2)
			return true
		var v := p.player.velocity.dot(way)
		p.lean = way * (signf(v) if absf(v) > 0.05 else 1.0)
		p.look = eye(p) + way * 10.0
		if helper and t.hanging:
			var l := line
			var hang := l.length - l.spent_beyond(int(t.slot))
			var off := CoopLine.chest(p.player) - l.pivot_for(int(t.slot))
			var x := absf(off.dot(way)) / maxf(hang, 0.5)
			# Haul as they pass the bottom; pay out as they come back from the end.
			var back := v * off.dot(way) < 0.0
			helper.stick = Vector2(0, 1 if x < 0.3 and absf(v) > 1.0 and hang > shortest else (-1 if x > 0.35 and back and hang < longest else 0))
		await ticks(1)
	if helper:
		helper.stick = Vector2.ZERO
	p.lean = Vector3.ZERO
	return false

## The two-hander at the end of a room, from wherever they stand near it.
func leave() -> bool:
	var d: TwoHander = room.door
	for i in 2:
		var p := a if i == 0 else b
		p.goal = d.handles[i].global_position + Vector3(0, 0, 0.9)
	var there := await until(func() -> bool: return a.there() and b.there(), 14.0)
	a.goal = Vector3.INF
	b.goal = Vector3.INF
	if not check(there, "did not reach the door: A %s, B %s" % [at(a), at(b)]):
		return false
	await grip(a, d.handles[0])
	await grip(b, d.handles[1])
	var ok := await until(func() -> bool: return d.is_open, 4.0)
	a.rest()
	b.rest()
	return check(ok, "the door did not open: hands %d %d" % [d.hands("Handle0"), d.hands("Handle1")])

# ---- each room ---------------------------------------------------------

func solve(number: int) -> bool:
	return await call("play_%d" % number)

func _hang_from_gantry(up: Pilot, down: Pilot, x: float, edge: float, depth: float) -> bool:
	if not line.strung():
		await clip(up, down.player)
	await brace(up)
	down.goal = room.to_global(Vector3(x, 0, edge - 1.3))
	var ok := await until(func() -> bool: return tool(down).hanging, 5.0)
	down.goal = Vector3.INF
	if not check(ok, "%s is not hanging: %s" % [down.player.name, at(down)]):
		return false
	return await reel(up, depth)

## Until the line is this long.
func reel(p: Pilot, to: float, most := 9.0) -> bool:
	var l := line
	p.stick = Vector2(0, -1 if l.length < to else 1)
	var ok := await until(func() -> bool: return absf(l.length - to) < 0.08, most)
	p.stick = Vector2.ZERO
	return check(ok, "line would not go to %.1f, is %.1f" % [to, l.length])

func play_1() -> bool:
	await go(a, [Vector3(0, 0, -2.6)])
	await go(b, [Vector3(0.9, 0, -3.2)])
	if not await _hang_from_gantry(a, b, 0.0, -4.0, 5.2):
		return false
	for step: Array in [[0, 5.2, Vector3.LEFT], [1, 7.6, Vector3.RIGHT], [2, 9.2, Vector3.BACK]]:
		var l: Latch = room.latches[step[0]]
		if l.on:
			continue
		await reel(a, step[1])
		b.use(l.use)
		var ok := false
		for i in 900:
			var v := b.player.velocity.dot(step[2])
			b.lean = step[2] * (signf(v) if absf(v) > 0.05 else 1.0)
			await ticks(1)
			if l.on:
				ok = true
				break
		b.rest()
		if not check(ok, "latch %d out of reach, B at %s" % [step[0] + 1, at(b)]):
			return false
	check(await until(func() -> bool: return room.hatch.is_open(), 4.0), "the hatch stayed shut")
	await reel(a, 5.0)
	var landed := false
	for attempt in 4:
		await swing(b, Vector3.BACK, func() -> bool: return b.player.velocity.z > 4.0 and at(b).z > -4.6 and at(b).z < -3.0, 14.0)
		b.lean = Vector3.BACK
		b.hold(&"jump")
		landed = await until(func() -> bool: return grounded(b) and at(b).y > -4.3 and at(b).y < -3.5, 2.5)
		b.rest()
		if landed:
			break
		await secs(1.5)
		if at(b).y > -1.0:
			await brace(a, false)
			await _hang_from_gantry(a, b, 0.0, -4.0, 5.0)
	if not check(landed, "B never made the hatch: %s" % at(b)):
		return false
	await brace(a, false) if tool(a).braced else null
	await go(b, [Vector3(0, -4, 1.7), Vector3(-9.2, -4, 1.7), Vector3(-9.2, 1.5, -14.6), Vector3(-1, 1.5, -15.5), Vector3(-1, 1.5, -13.7)], 14.0)
	# Change places: B is the winch, and A steps into nothing.
	await go(a, [Vector3(-1, 0, -3.4)])
	if not await clip(b, a.player):
		return false
	await brace(b)
	await reel(b, 9.6, 3.0)
	a.goal = room.to_global(Vector3(-1, 0, -6))
	check(await until(func() -> bool: return tool(a).hanging, 4.0), "A did not jump")
	a.goal = Vector3.INF
	await haul_in(b, a, Vector3.FORWARD, 1.4)
	return check(at(a).y > 1.3, "A was not hauled up: %s" % at(a))

## Haul somebody up to a lip and let them climb over it.
func haul_in(up: Pilot, down: Pilot, way: Vector3, top: float, most := 16.0) -> bool:
	up.stick = Vector2(0, 1)
	down.lean = way
	var ok := false
	for i in roundi(most * 60):
		if grounded(down) and at(down).y > top - 0.15:
			ok = true
			break
		if not line.strung():
			break
		await ticks(1)
	up.stick = Vector2.ZERO
	down.rest()
	if line.strung():
		await brace(up, false)
	return ok

func play_2() -> bool:
	await go(a, [Vector3(-3.5, 0, -2.5)])
	await go(b, [Vector3(3.5, 0, -2.5)])
	a.goal = room.to_global(Vector3(-3.5, 0, -6))
	b.goal = room.to_global(Vector3(3.5, 0, -6))
	check(await until(func() -> bool: return a.there() and b.there(), 5.0), "could not get in")
	var v: ValveSet = room.set_
	if not check(await until(func() -> bool: return v.sealed or v.done, 5.0), "the shutters did not fall"):
		return false
	# B says "a fish"; A reads that card; B finds the wheels by their spokes.
	for i in ValveSet.WHEELS:
		if (v.wanted() ^ v.open_) >> i & 1 and not v.is_routed:
			var w: Interactable = v._wheels[i]
			await go(b, [Vector3(5.2, 0, room.to_local(w.global_position).z)])
			if not await use(b, w):
				return false
	if not check(await until(func() -> bool: return v.is_routed, 3.0), "the right wheels did not route it"):
		return false
	await go(a, [Vector3(-2.0, 0, -12.8)])
	for i in 40:
		if v.done:
			break
		var h: Handle = v._turns[0] if v.main < v._band else v._turns[1]
		if absf(v.main - v._band) > 0.03:
			await grip(a, h)
			await until(func() -> bool: return absf(v.main - v._band) < 0.02, 6.0)
			a.let_go()
		await secs(0.5)
	a.rest()
	if not check(v.done, "the main never settled: %.2f of %.2f" % [v.main, v._band]):
		return false
	await secs(1.2)
	await go(a, [Vector3(-4.8, 0, -13), Vector3(-4.8, 0, -16.2)])
	return await go(b, [Vector3(4.8, 0, -13), Vector3(4.8, 0, -16.2)])

func _through_live(walker: Pilot, holder: Pilot, path: Array, want := 0.35) -> bool:
	for step: Vector3 in path:
		walker.goal = room.to_global(step)
		var ok := false
		for i in 900:
			var l := line
			# The one at the socket keeps it nearly tight.
			var spare := l.length - l.used
			holder.stick = Vector2(0, -1 if spare < want * 0.6 else (1 if spare > want else 0))
			await ticks(1)
			if walker.there():
				ok = true
				break
		if not check(ok, "%s could not get to %s live, at %s, tripped %.1f, length %.1f used %.1f, bends %d" % [walker.player.name, step, at(walker), line.tripped, line.length, line.used, line.path.bends.size()]):
			holder.stick = Vector2.ZERO
			return false
	holder.stick = Vector2.ZERO
	walker.goal = Vector3.INF
	return true

func play_3() -> bool:
	await go(b, [Vector3(0.4, 0, -2.5)])
	await go(a, [Vector3(-0.9, 0, -1.1)])
	await clip(a, b.player)
	await use(a, room.sockets[0]._use)
	if not check(room.sockets[0].user == 0, "A is not plugged in"):
		return false
	if not await _through_live(b, a, [Vector3(0, -0.6, -6), Vector3(0, -0.6, -11), Vector3(0, -0.6, -16), Vector3(4, -0.6, -16)]):
		return false
	a.tap(&"jump")
	await ticks(5)
	await go(b, [Vector3(4, 0, -7), Vector3(4, 0, -5), Vector3(4.8, 0, -4.4)])
	await go(a, [Vector3(0.6, 0, -2.6)])
	if line.strung():
		await let_line_go(a if line.holds(0) else b)
	if not await clip(b, a.player):
		return false
	await use(b, room.sockets[1]._use)
	# Their word that the button was pressed may come before what the button did
	if not check(await until(func() -> bool: return room.sockets[1].user == 1, 2.0), "B is not plugged in"):
		return false
	if not await _through_live(a, b, [Vector3(-2.6, 0, -2.4), Vector3(-4, -0.6, -6), Vector3(-4, -0.6, -11), Vector3(-4, -0.6, -16)]):
		return false
	# Past the last shutter the line has done its work, and there is not enough of it to go on.
	a.look = eye(a) + Vector3(-3, 4, -8)
	await ticks(3 + lag)
	a.tap(&"grapple")
	await ticks(12 + lag)
	check(not line.strung(), "A could not let the line go")
	await go(a, [Vector3(-4, -0.6, -20.4), Vector3(-1.2, -0.6, -20.2)])
	await use(a, room.release.use)
	b.tap(&"jump")
	await ticks(5)
	if line.strung():
		await let_line_go(b if line.holds(1) else a)
	return await go(b, [Vector3(4, 0, -5), Vector3(4, -0.6, -16), Vector3(1.4, -0.6, -17), Vector3(1.4, -0.6, -20.5)])

## Drive the hook to a place, in the crane's own terms.
func drive(p: Pilot, lever: Handle, to: Vector2, most := 12.0) -> bool:
	var c: Crane = room.crane
	var ok := false
	for i in roundi(most * 60):
		var d := to - c.at
		if d.length() < 0.25:
			ok = true
			break
		p.stick = d.limit_length(1.0) if d.length() > 1.0 else d
		await ticks(1)
	p.stick = Vector2.ZERO
	await ticks(20)
	return check(ok, "the hook did not get to %s, is at %s" % [to, c.at])

func _fly(rider: Pilot, driver: Pilot, lever: Handle, from: Vector2, to_x: float, lands: Callable) -> bool:
	var c: Crane = room.crane
	for attempt in 5:
		if not await drive(driver, lever, from):
			return false
		await secs(1.0)
		driver.stick = Vector2(clampf(to_x - c.at.x, -1, 1), -1)
		await until(func() -> bool: return c.at.y <= -c.length + 0.01, 8.0)
		# The rails have ended. Leap as the swing passes the bottom.
		await until(func() -> bool: return rider.player.velocity.z < -3.0 and rider.player.global_position.z < c.ring.global_position.z - 0.6, 1.5)
		rider.lean = Vector3.FORWARD
		rider.look = eye(rider) + Vector3.FORWARD * 10
		rider.tap(&"jump")
		driver.stick = Vector2.ZERO
		await ticks(2)
		rider.hold(&"jump")
		var ok := await until(lands, 3.0)
		note("leapt %d, came down at %s" % [attempt + 1, at(rider)])
		rider.rest()
		if ok:
			return true
		await secs(1.5)
		return false
	return false

func play_4() -> bool:
	await go(a, [Vector3(-5, 0, -1.9)])
	await go(b, [Vector3(0, 0, -3.3)])
	var c: Crane = room.crane
	await grip(a, room.levers[0])
	if not check(held(room.levers[0]), "A has no hold of the lever"):
		return false
	await drive(a, room.levers[0], Vector2(0, 0))
	for attempt in 3:
		if not await clip(b, c.ring):
			return false
		b.goal = room.to_global(Vector3(0, 0, -5.4))
		check(await until(func() -> bool: return tool(b).hanging, 4.0), "B is not on the hook: %s" % at(b))
		b.goal = Vector3.INF
		# Under the steam, then up for the wall.
		await climb(b, 6.5)
		await drive(a, room.levers[0], Vector2(-0.5, -8.4))
		await climb(b, 3.4)
		if await _fly(b, a, room.levers[0], Vector2(-0.5, -7.2), -0.5, func() -> bool: return grounded(b) and at(b).z < -20.4):
			break
		if at(b).z > -20:
			await until(func() -> bool: return at(b).y > -0.5, 4.0)
			await drive(a, room.levers[0], Vector2(0, 0))
	if not check(at(b).z < -20.4, "B never cleared the wall: %s" % at(b)):
		return false
	a.rest()
	if not await _climb_out(b):
		return false
	await go(b, [Vector3(-4, 0, -26.6)])
	b.look = room.levers[1].global_position
	await ticks(3)
	return await _fetch(b, a)

## The first across drives the other over.
func _fetch(driver: Pilot, rider: Pilot) -> bool:
	var c: Crane = room.crane
	await grip(driver, room.levers[1])
	driver.look = eye(driver) + Vector3.FORWARD * 10
	if not check(held(room.levers[1]), "no hold of the second lever from %s" % at(driver)):
		return false
	await drive(driver, room.levers[1], Vector2(0, 0))
	await go(rider, [Vector3(0, 0, -3.3)])
	if not await clip(rider, c.ring):
		return false
	rider.goal = room.to_global(Vector3(0, 0, -5.4))
	check(await until(func() -> bool: return tool(rider).hanging, 4.0), "the second is not on the hook: %s, mode %s, ends %s, line %.2f used %.2f locked %s, ring %s, still %s %s" % [at(rider), rider.player.motor.mode, line.ends, line.length, line.used, line.locked, room.to_local(c.ring.global_position), tool(rider).braced, tool(rider).pins])
	rider.goal = Vector3.INF
	await climb(rider, 6.5)
	await drive(driver, room.levers[1], Vector2(-0.5, -8.4))
	await climb(rider, 3.4)
	var ok := await _fly(rider, driver, room.levers[1], Vector2(-0.5, -7.2), -0.5, func() -> bool: return grounded(rider) and at(rider).z < -20.4)
	driver.rest()
	if not check(ok, "the second did not clear the wall: %s" % at(rider)):
		return false
	return await _climb_out(rider)

## Up the ladder of the court; a long leap goes straight on to the deck.
func _climb_out(p: Pilot) -> bool:
	if at(p).y > -0.5:
		return true
	await go(p, [Vector3(3, -7, -23.6)])
	var ladder: Ladder = room.get_node("Ladder")
	if not check(ladder.can_use(p.player), "%s is not offered the ladder at %s" % [p.player.name, at(p)]):
		return false
	if p.m:
		ladder.use(p.player)
	else:
		# Their own machine puts them on it, by the button: here is only the likeness of a far player.
		p.use(ladder)
		p.look = ladder.line(1.5)
		if not check(await until(func() -> bool: return not p.using() and p.player.motor.mode == PlayerMotor.Mode.LADDER, 4.0), "%s did not get on to the ladder at %s" % [p.player.name, at(p)]):
			return false
		p.look = Vector3.INF
	p.stick = Vector2(0, -1)
	var ok := await until(func() -> bool: return at(p).y > -0.1 and grounded(p), 6.0)
	p.rest()
	return check(ok, "%s did not climb out: %s" % [p.player.name, at(p)])

## Hanging: to this much line below the pivot.
func climb(p: Pilot, to: float) -> bool:
	var l := line
	var slot: int = tool(p).slot
	var hang := func() -> float: return l.length - l.spent_beyond(slot)
	var up: bool = hang.call() > to
	p.hold(&"grapple" if up else &"crouch")
	var ok := await until(func() -> bool: return (hang.call() <= to) == up, 8.0)
	p.hold(&"grapple", false)
	p.hold(&"crouch", false)
	return check(ok and tool(p).hanging, "%s could not get to %.1f of line, at %.1f, hanging %s" % [p.player.name, to, hang.call(), tool(p).hanging])

func play_5() -> bool:
	var lift: CounterLift = room.lift
	await go(b, [Vector3(-5.2, 0, -3.4)])
	await use(b, room.chute)
	await go(a, [Vector3(3, 0, -2.6)])
	await clip(a, lift.ring)
	await brace(a)
	# Weigh it down: hauling on a taut line pulls the cage to me.
	a.stick = Vector2(0, 1)
	var ok := await until(func() -> bool: return lift.p < 0.03, 14.0)
	if not check(ok, "A could not weigh the cage down: p %.2f, weights %s, line %.1f of %.1f" % [lift.p, lift.weights(), line.used, line.length]):
		return false
	await go(b, [Vector3(1.0, 0, -3.6), Vector3(1.1, 0, -6), Vector3(3, 0.0, -6)])
	check(lift.weights().x > 1.5, "B is not on the cage: %s at %s" % [lift.weights(), at(b)])
	a.stick = Vector2.ZERO
	await brace(a, false)
	a.tap(&"grapple")
	a.look = eye(a) + Vector3(0, 5, 10)
	await ticks(20)
	a.tap(&"grapple")
	await secs(1.0)
	check(lift.p < 0.1, "the cage left without its load: %.2f" % lift.p)
	await go(a, [Vector3(-2, 0, -2.4), Vector3(-10.3, 0, -3.2)], 10.0)
	await use(a, room.chain)
	ok = await until(func() -> bool: return lift.p > 0.96, 9.0)
	if not check(ok, "the skip did not lift B: p %.2f, weights %s" % [lift.p, lift.weights()]):
		return false
	await go(b, [Vector3(3, 5.4, -9.2), Vector3(-2, 5.4, -9.4), Vector3(-2, 5.4, -8.2)])
	# Back from the wall, or the lip of the deck is in the way.
	await go(a, [Vector3(-2, 0, -3.4)])
	b.look = a.player.global_position
	await clip(a, b.player)
	await brace(b)
	return check(await haul_in(b, a, Vector3.FORWARD, 5.4), "A was not hauled on to the deck: %s" % at(a))

func play_6() -> bool:
	await go(a, [Vector3(0, 0, -2.6)])
	await go(b, [Vector3(1.0, 0, -3.2)])
	await clip(a, b.player)
	await clip(a, room.wheel)
	if not check(line.over != "", "the line is not through the wheel"):
		return false
	await brace(a)
	if not await _push(b, a, Vector3(0, 0, -5.4), Vector3.FORWARD, func() -> bool: return grounded(b) and at(b).z < -21.8):
		return false
	# And now the pusher is pushed.
	await go(b, [Vector3(0, room.TOP, -23.0)])
	await brace(a, false) if tool(a).braced else null
	await go(a, [Vector3(0, 0, -3.2)])
	await clip(a, room.wheel)
	if not check(line.over != "", "the second line is not through the wheel: %s" % [line.ends]):
		return false
	await brace(b)
	return await _push(a, b, Vector3(0, 0, -5.4), Vector3.FORWARD, func() -> bool: return grounded(a) and at(a).z < -21.8)

func _push(rider: Pilot, pusher: Pilot, off: Vector3, way: Vector3, landed: Callable) -> bool:
	rider.goal = room.to_global(off)
	if not check(await until(func() -> bool: return tool(rider).hanging, 5.0), "%s is not on the line: %s" % [rider.player.name, at(rider)]):
		return false
	rider.goal = Vector3.INF
	var wheel: Vector3 = room.wheel.position
	var best := [0.0]
	var go_ := func() -> bool:
		var p := at(rider)
		var v := rider.player.velocity
		best[0] = maxf(best[0], wheel.z - p.z)
		# Leap when the arc from here would come down on the far side.
		var vy := maxf(v.y, 0.0) * 0.8 + 4.6
		var over: float = vy * vy + 2.0 * 22.0 * (p.y - room.TOP + 1.6)
		var air := (vy + sqrt(maxf(over, 0.0))) / 22.0
		return over > 0.0 and v.z < -3.0 and p.z + v.z * 1.08 * air < room.FAR + 0.2
	if not await swing(rider, way, go_, 45.0, pusher, 6.5, 9.0):
		return check(false, "%s never swung high enough: %.1f m past the wheel" % [rider.player.name, best[0]])
	note("leapt %.1f m past the wheel at %.1f m/s" % [best[0], rider.player.velocity.length()])
	rider.hold(&"jump")
	var ok := await until(landed, 3.0)
	rider.rest()
	return check(ok, "%s fell short: %s" % [rider.player.name, at(rider)])

## Ride until this height, then step off to `ledge`.
func _step_off(p: Pilot, up: float, ledge: Vector3, most := 16.0) -> bool:
	var ok := await until(func() -> bool: return at(p).y > up, most)
	var o := b if p == a else a
	if not check(ok, "%s was only lifted to %s: up %s, health %.0f, floor %s, line %s; partner at %s, up %s; held %s, q %.1f" % [p.player.name, at(p), Pair.is_up(p.player),
			p.player.health, p.player.is_on_floor(), line.ends, at(o), Pair.is_up(o.player), room.locks._held, room.locks.q]):
		return false
	p.goal = room.to_global(ledge)
	p.look = Vector3.INF
	p.hold(&"jump")
	ok = false
	for i in 300:
		# Another go at the edge each time round, as anybody would.
		if i % 30 == 29:
			p.tap(&"jump")
		await ticks(1)
		if p.there() and at(p).y > ledge.y - 0.2:
			ok = true
			break
	p.rest()
	if not check(ok, "%s could not step off to %s: %s" % [p.player.name, ledge, at(p)]):
		return false
	# Over a slow line they hear of it late and slide on. Back to the spot, or the next wheel is out of reach.
	await ticks(12 + lag)
	await until(func() -> bool: return grounded(p), 1.0)
	return Vector2(at(p).x - ledge.x, at(p).z - ledge.z).length() < 0.8 or await go(p, [ledge])

func play_7() -> bool:
	await go(b, [Vector3(3.5, 0, -4.5), Vector3(3.5, 0, -8)])
	await go(a, [Vector3(-4.2, 0, -5.0)])
	await grip(a, room.paddles.a0)
	if not await _step_off(b, room.B1 - 1.6, Vector3(4.4, room.B1, -11.2)):
		return false
	a.rest()
	# A gives up the ledge and gets on the raft at the bottom.
	await go(a, [Vector3(-3.5, 0, -5.0), Vector3(-3.5, 0, -8)], 12.0)
	await grip(b, room.paddles.b1)
	if not await _step_off(a, room.A1 - 1.6, Vector3(-4.4, room.A1, -11.2)):
		return false
	b.rest()
	# The rung where height has to be given away: B back down on to a low raft.
	await go(b, [Vector3(3.5, 0, -8)], 12.0)
	await grip(a, room.paddles.a1)
	if not await _step_off(b, room.OUT - 1.6, Vector3(4.4, room.OUT, -11.2), 20.0):
		return false
	a.rest()
	await go(a, [Vector3(-3.5, 0, -8)], 12.0)
	await grip(b, room.paddles.b2)
	if not await _step_off(a, room.OUT - 1.6, Vector3(-4.4, room.OUT, -11.2), 20.0):
		return false
	b.rest()
	return true

func strike(p: Pilot, e: Ear) -> bool:
	var f := fork(p)
	p.look = e.global_position
	await ticks(3 + lag)
	var ok: bool = f.target == e and e.hears(f.note)
	p.tap(&"melee")
	await ticks(3)
	return check(ok, "%s (%s fork) could not strike %s from %s; bracket %s" % [p.player.name, f.note, e.name, at(p), f.target])

func _held_across(walker: Pilot, path: Array, striker: Pilot, e: Ear) -> bool:
	await strike(striker, e)
	await secs(0.6)
	walker.look = Vector3.INF
	walker.run_to = true
	var left := path.duplicate()
	walker.goal = room.to_global(left[0])
	var ok := false
	for i in 900:
		await ticks(1)
		if e.left.high + e.left.low < 1.6:
			striker.look = e.global_position
			striker.tap(&"melee")
			await ticks(2)
		if walker.there():
			left.pop_front()
			if left.is_empty():
				ok = true
				break
			walker.goal = room.to_global(left[0])
	walker.rest()
	striker.rest()
	return check(ok, "%s did not get across: %s" % [walker.player.name, at(walker)])

func trade() -> bool:
	var was := ForkBox.current.high
	a.look = b.player.global_position + Vector3.UP * 1.4
	b.look = a.player.global_position + Vector3.UP * 1.4
	a.hold(&"interact")
	b.hold(&"interact")
	var ok := await until(func() -> bool: return ForkBox.current.high != was, 3.0)
	a.rest()
	b.rest()
	return check(ok, "they could not trade forks, %.1f m apart" % a.player.global_position.distance_to(b.player.global_position))

func play_8() -> bool:
	var e: Dictionary = room.ears
	if ForkBox.current.high != 0:
		await go(a, [Vector3(-0.7, 0, -1.6)])
		await go(b, [Vector3(0.7, 0, -1.6)])
		await trade()
	await go(b, [Vector3(4, 0, -2), Vector3(5, 0, -15.8)])
	await go(a, [Vector3(-4, 0, -2), Vector3(-6.8, 0, -8), Vector3(-6.8, 0, -15.2)])
	if not await _held_across(b, [Vector3(5, 0, -30.6)], a, e.e1):
		return false
	await go(a, [Vector3(-5, 0, -15.8)])
	await go(b, [Vector3(4.6, 0, -31.6)])
	if not await _held_across(a, [Vector3(-5, 0, -30.6)], b, e.e2):
		return false
	# Trade forks where the paths nearly touch.
	await go(a, [Vector3(-0.8, 0, -31)])
	await go(b, [Vector3(1.15, 0, -31)])
	if not await trade():
		return false
	await go(b, [Vector3(5, 0, -31), Vector3(5, 0, -32.8)])
	await go(a, [Vector3(-4.6, 0, -31.6)])
	if not await _held_across(b, [Vector3(5, 0, -46)], a, e.e3):
		return false
	await go(a, [Vector3(-5, 0, -32.6)])
	return await _held_across(a, [Vector3(-5, 0, -46)], b, e.e4)

func play_9() -> bool:
	var v: ValveRun = room.run
	# The low fork stays and sends; the high one goes first.
	var low := a if ForkBox.note_of(0) == "low" else b
	var high := b if low == a else a
	await go(high, [Vector3(0, 0, -4.6), Vector3(0, 0, -6.4)])
	await go(low, [Vector3(-4, 0, -2.5), Vector3(-15, 0, -2.5), Vector3(-15, 0, -10)])
	await strike(low, room.near)
	if not await _walk_run(high, low, room.near):
		return false
	await go(high, [Vector3(0, 0, -29.5), Vector3(4, 0, -31.4)])
	low.rest()
	# Now the round: low strikes, and runs; high comes in late enough.
	await strike(low, room.near)
	low.look = Vector3.INF
	low.run_to = true
	high.look = room.far.global_position
	var began := 0.0
	var called := false
	for step: Vector3 in [Vector3(-15, 0, -2.6), Vector3(-2, 0, -2.4), Vector3(0, 0, -6.4)]:
		low.goal = room.to_global(step)
		while not low.there() and began < 9.0:
			await ticks(1)
			began += 1.0 / 60.0
			if not called and began > 3.6:
				called = true
				check(room.far.awake, "the far ear is asleep when the second voice should come in")
				high.tap(&"melee")
	low.run_to = false
	if not called:
		high.tap(&"melee")
		await ticks(3)
	note("low at the first valve %.1f s after striking; openings %s" % [began, v.waves])
	return await _walk_run(low, high, room.far)

## The one left behind sings again whenever the walker has been left standing in a pocket.
func _walk_run(p: Pilot, caller: Pilot, e: Ear) -> bool:
	var v: ValveRun = room.run
	for i in v.valves:
		var z := v.position.z + v.z_of(i)
		p.goal = room.to_global(Vector3(0, 0, z + 1.0))
		await until(p.there, 4.0)
		var open := func() -> bool: return v._wide[i] > 0.75
		for again in 3:
			if await until(open, 3.0):
				break
			note("%s missed it at valve %d; once more" % [p.player.name, i + 1])
			await strike(caller, e)
		if not check(await until(open, 6.0), "%s waits for ever at valve %d; openings %s" % [p.player.name, i + 1, v.waves]):
			return false
		var through := false
		for again in 3:
			p.goal = room.to_global(Vector3(0, 0, z - 1.4))
			through = await until(p.there, 2.0)
			if through:
				break
			# Went for one that was closing: back a step, and ask for another.
			note("%s was too late for valve %d; once more" % [p.player.name, i + 1])
			p.goal = room.to_global(Vector3(0, 0, z + 1.0))
			await until(p.there, 2.0)
			await strike(caller, e)
			await until(open, 9.0)
		if not check(through, "%s did not get through valve %d" % [p.player.name, i + 1]):
			return false
	p.goal = Vector3.INF
	return true

func play_10() -> bool:
	var l: StepLines = room.lines
	await go(a, [Vector3(-2, 0, -2), Vector3(-10, 0, -2.4), Vector3(-10, 0, -12.2)])
	await go(b, [Vector3(2, 0, -2), Vector3(10, 0, -2.4), Vector3(10, 0, -12.2)])
	var ok := false
	var bursts := [0]
	l.burst_.connect(func() -> void: bursts[0] += 1)
	for i in 60 * 60:
		# Each is told how far the other has got, and holds back when ahead.
		for who: Array in [[a, l._handles[0], l.a - l.b], [b, l._handles[1], l.b - l.a]]:
			var p: Pilot = who[0]
			var h: Handle = who[1]
			if held(h) and who[2] > 0.1:
				p.let_go()
			elif not held(h) and who[2] < 0.04:
				p.grip(h)
		await ticks(1)
		if l.done:
			ok = true
			break
	a.rest()
	b.rest()
	note("%d bursts" % bursts[0])
	if not check(ok, "the lines never shut: %.2f %.2f" % [l.a, l.b]):
		return false
	await secs(1.4)
	await go(a, [Vector3(-10, 0, -16.4)])
	return await go(b, [Vector3(10, 0, -16.4)])
