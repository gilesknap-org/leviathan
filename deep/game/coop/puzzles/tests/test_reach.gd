extends RefCounted
# What the way through a room does not need, or only sometimes: each is walked up to, looked at and used while the game
# offers it. Whatever the plays in RoomPlays use is proved there in the same way.

const CASES := ["2", "3", "4"]

var p: RoomPlays

func run(tree: SceneTree, case: String) -> Array[String]:
	p = RoomPlays.new()
	await p.start(tree, int(case))
	await call("_room_" + case)
	await p.end()
	return p.log_

## Every wheel, whichever today's card wants, then the drain, then the handle that shuts the main.
func _room_2() -> void:
	var v: ValveSet = p.room.set_
	await p.go(p.a, [Vector3(-3.5, 0, -2.5), Vector3(-3.5, 0, -6)])
	await p.go(p.b, [Vector3(3.5, 0, -2.5), Vector3(3.5, 0, -6)])
	await p.until(func() -> bool: return v.sealed, 5.0)
	for twice in 2:
		for i in ValveSet.WHEELS:
			if v.is_routed or twice and not ((v.wanted() ^ v.open_) >> i & 1):
				continue
			await p.go(p.b, [Vector3(5.2, 0, p.room.to_local(v._wheels[i].global_position).z)])
			for again in 1 if twice else 2:
				await p.use(p.b, v._wheels[i], 8.0)
		if not twice:
			var at: Vector3 = p.room.to_local(v._drain.global_position)
			await p.go(p.a, [at * Vector3(1, 0, 1) + Vector3(0.9, 0, 0)])
			await p.grip(p.a, v._drain)
			p.a.rest()
	if not p.check(await p.until(func() -> bool: return v.is_routed, 3.0), "the wheels did not route it"):
		return
	await p.go(p.a, [Vector3(-2.0, 0, -12.8)])
	for h: Handle in v._turns:
		await p.grip(p.a, h)
		p.a.rest()

## Shut in by the shutters when the line goes dead, each lane can be cranked open and walked back.
func _room_3() -> void:
	var a := p.a
	var b := p.b
	await p.go(b, [Vector3(0.4, 0, -2.5)])
	await p.go(a, [Vector3(-0.9, 0, -1.1)])
	await p.clip(a, b.player)
	await p.use(a, p.room.sockets[0]._use)
	if not await p._through_live(b, a, [Vector3(0, -0.6, -6), Vector3(0, -0.6, -11), Vector3(0, -0.6, -16)]):
		return
	await _back(a, b, 0.0, [p.room.shutters[1], p.room.shutters[0]])
	await p.clip(a, b.player)
	await p.use(a, p.room.sockets[0]._use)
	if not await p._through_live(b, a, [Vector3(0, -0.6, -6), Vector3(0, -0.6, -11), Vector3(0, -0.6, -16), Vector3(4, -0.6, -16)]):
		return
	a.tap(&"jump")
	await p.ticks(5)
	await p.go(b, [Vector3(4, 0, -7), Vector3(4, 0, -5), Vector3(4.8, 0, -4.4)])
	await p.go(a, [Vector3(0.6, 0, -2.6)])
	if p.level.line.strung():
		await p.let_line_go(a)
	await p.clip(b, a.player)
	await p.use(b, p.room.sockets[1]._use)
	if not await p._through_live(a, b, [Vector3(-2.6, 0, -2.4), Vector3(-4, -0.6, -6), Vector3(-4, -0.6, -11), Vector3(-4, -0.6, -16)]):
		return
	await _back(b, a, -4.0, [p.room.shutters[3], p.room.shutters[2]])

func _back(holder: Pilot, walker: Pilot, x: float, shutters: Array) -> void:
	holder.tap(&"jump")
	await p.ticks(5)
	await p.let_line_go(holder)
	await p.until(func() -> bool: return shutters.all(func(s: LiveShutter) -> bool: return s.t < 0.02), 6.0)
	for s: LiveShutter in shutters:
		var crank: Handle = s.get_node(^"Crank")
		await p.go(walker, [Vector3(x - 1.2, -0.6, s.position.z - 1.2)])
		await p.grip(walker, crank)
		p.check(await p.until(func() -> bool: return s.t > 0.95, 4.0), "%s is not lifted by its crank" % s.name)
		walker.rest()
		await p.go(walker, [Vector3(x - 0.8, -0.6, s.position.z + 1.6)], 3.0)
	# Up out of the water, on to the landing.
	walker.goal = p.room.to_global(Vector3(x, 0, -2.0))
	await p.until(func() -> bool: return p.at(walker).z > -3.6, 4.0)
	walker.tap(&"jump")
	p.check(await p.until(func() -> bool: return walker.there() and p.at(walker).y > -0.1, 3.0), "%s cannot get back up: %s" % [walker.player.name, p.at(walker)])
	walker.rest()
	await p.ticks(20)

func _room_4() -> void:
	var c: Crane = p.room.crane
	await p.go(p.a, [Vector3(-4.6, 0, -1.9)])
	await p.use(p.a, c.get_node(^"Cab1/Call"))
	p.check(c._called != Vector2.INF or c.speed.length() > 0.0, "the hook does not come to the first cab")
	if not await p.play_4():
		return
	await p.go(p.b, [Vector3(-3.6, 0, -26.6)])
	await p.use(p.b, c.get_node(^"Cab2/Call"))
	p.check(c._called != Vector2.INF or c.speed.length() > 0.0, "the hook does not come to the second cab")
