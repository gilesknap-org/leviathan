extends RefCounted
# People who do it wrong. Whatever they do, nobody gets through alone, and a sensible pair can still finish afterwards.
#   alone_N   one tries every trick known to get through while the other stands at the start
#   letgo_N   a good pair, until one drops everything at a bad moment          die_N   ... or dies
#   leave_N   ... or quits the game, and comes back a little later             mash_N  two people press everything

const CASES := ["alone_1", "alone_2", "alone_3", "alone_4", "alone_5", "alone_6", "alone_7", "alone_8", "alone_9", "alone_10",
	"letgo_1", "letgo_2", "letgo_3", "letgo_4", "letgo_5", "letgo_6", "letgo_7", "letgo_8", "letgo_9", "letgo_10",
	"die_1", "die_2", "die_3", "die_4", "die_5", "die_6", "die_7", "die_8", "die_9", "die_10",
	"leave_1", "leave_2", "leave_3", "leave_4", "leave_5", "leave_6", "leave_7", "leave_8", "leave_9", "leave_10",
	"mash_1", "mash_2", "mash_3", "mash_4", "mash_5", "mash_6", "mash_7", "mash_8", "mash_9", "mash_10"]
## Seconds into the good pair's play when it goes wrong, by room. Two bad moments each.
const WORST := {1: [9.0, 26.0], 2: [8.0, 15.0], 3: [7.0, 17.0], 4: [9.0, 22.0], 5: [9.0, 20.0], 6: [10.0, 25.0], 7: [6.0, 16.0],
	8: [12.0, 26.0], 9: [10.0, 22.0], 10: [8.0, 14.0]}

var p: RoomPlays

func run(tree: SceneTree, case: String) -> Array[String]:
	var what := case.get_slice("_", 0)
	var n := int(case.get_slice("_", 1))
	var out: Array[String] = []
	p = RoomPlays.new()
	await p.start(tree, n)
	if what == "alone":
		await call("_alone_%d" % n)
		out.append_array(p.log_)
	elif what == "mash":
		await _mash(n)
		out.append_array(p.log_)
		out.append_array(await _then_solve(n))
	else:
		for moment: float in WORST[n]:
			p.solve(n)
			for i in roundi(moment * 60):
				await tree.physics_frame
			p.stop()
			await call("_" + what)
			_sane(out)
			out.append_array(await _then_solve(n, moment == WORST[n][-1]))
			if out:
				break
	await p.end()
	return out

func _sane(out: Array[String]) -> void:
	for q in (p.level as CoopTest).pilots:
		if is_instance_valid(q.player) and not q.player.global_position.is_finite():
			out.append("%s is nowhere" % q.player.name)

func _frames(secs: float) -> void:
	for i in roundi(secs * 60):
		await p.level.get_tree().physics_frame

## Both back at the room's own checkpoint, as after a revive, then played properly.
func _then_solve(n: int, really := true) -> Array[String]:
	var next := RoomPlays.new()
	next.level = p.level
	next.room = p.room
	next.a = (p.level as CoopTest).pilots[0]
	next.b = (p.level as CoopTest).pilots[1]
	p = next
	for q in (p.level as CoopTest).pilots:
		q.rest()
		# Off whatever killed them first.
		q.player.place(Transform3D(Basis.IDENTITY, p.room.to_global(Vector3(0, 0.05, -1.4))))
		q.player.alive = true
		q.player.health = Player.MAX_HEALTH
	p.line.ask(&"stow", 0)
	await _frames(0.2)
	for i in 2:
		var q := (p.level as CoopTest).pilots[i]
		LineTool.of(q.player).brace(false)
		q.player.place(Transform3D(Basis.IDENTITY, p.room.to_global(Vector3(-0.8 + 1.6 * i, 0.05, -1.4))))
	await _frames(3.0)
	if not really or p.room.door.is_open:
		return p.log_
	if await p.solve(n):
		await p.leave()
	elif p.log_.is_empty():
		p.fail("not solved afterwards")
	for i in p.log_.size():
		p.log_[i] = "afterwards: " + p.log_[i]
	return p.log_

# ---- going wrong -------------------------------------------------------

## Everything dropped at once: the line, the lever, the paddle.
func _letgo() -> void:
	p.a.rest()
	p.line.ask(&"stow", 0)
	LineTool.of(p.a.player).brace(false)
	await _frames(5.0)

func _die() -> void:
	p.a.player.alive = false
	await _frames(2.5)
	p.a.player.alive = true
	p.a.player.place(Transform3D(Basis.IDENTITY, p.b.player.global_position + Vector3.UP * 0.2))
	await _frames(1.5)

func _leave() -> void:
	var gone: Player = (p.level as CoopTest).pilots[1].player
	gone.queue_free()
	await _frames(4.0)
	var back := ScriptedPlayer.new()
	back.name = "Moss2"
	back.set_meta(&"coop_slot", 1)
	back.position = p.a.player.global_position + Vector3.UP * 0.2
	p.level.add_child(back)
	(p.level as CoopTest).pilots[1].setup(back)
	CoopTools.equip(p.level, true)
	await _frames(1.0)

## Two people pressing everything near them for most of a minute.
func _mash(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + n
	var far: float = minf(p.room.exit.z, -8.0)
	var trail := {}
	var lost := {}
	for q in (p.level as CoopTest).pilots:
		q.player.died.connect(func(hit: Hit) -> void: p.note("%s died of %s at %s" % [q.player.name, hit.kind, p.at(q)]))
	for turn in 60:
		for q in (p.level as CoopTest).pilots:
			var near: Array = []
			for group: StringName in [&"line_ring", &"ear", &"interactable"]:
				for thing: Node3D in p.level.get_tree().get_nodes_in_group(group):
					if thing.global_position.distance_to(q.player.global_position) < 12.0:
						near.append(thing)
			q.look = Vector3.INF
			q.hold(&"interact", false)
			match rng.randi() % 9:
				0, 1:
					q.goal = p.room.to_global(Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(far, -1)))
				2:
					q.tap(&"grapple")
				3:
					q.tap(&"melee")
				4:
					q.tap(&"crouch")
				5:
					q.tap(&"jump")
				6:
					q.stick = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
				_:
					if near:
						var thing: Node3D = near[rng.randi() % near.size()]
						q.look = thing.global_position
						if thing is Handle:
							q.goal = thing.global_position
							q.grip(thing)
						elif thing is Interactable:
							q.goal = thing.global_position
							q.use(thing)
						else:
							q.tap(&"grapple" if rng.randf() < 0.5 else &"melee")
		for i in roundi(rng.randf_range(0.3, 1.2) * 60):
			await p.level.get_tree().physics_frame
			for q in (p.level as CoopTest).pilots:
				var out := p.at(q).y < -14.0
				if out and not lost.has(q):
					lost[q] = true
					p.fail("%s fell out of the room by way of %s" % [q.player.name, trail[q]])
				elif not out:
					var t := LineTool.of(q.player)
					var way: Array = trail.get_or_add(q, [])
					way.append("%s mode %d%s%s" % [p.at(q).snappedf(0.1), q.player.motor.mode, " hanging" if t.hanging else "", " still" if t.still() else ""])
					if way.size() > 45:
						way.pop_front()
		_sane(p.log_)

# ---- alone -------------------------------------------------------------

func _through() -> bool:
	return p.room.door.is_open

func _try_line_moves(q: Pilot, thing: Node3D) -> void:
	if q.player.global_position.distance_to(thing.global_position) < 14.0:
		q.look = thing.global_position
		await _frames(0.1)
		q.tap(&"grapple")
		await _frames(0.2)

func _alone_1() -> void:
	for go: Array in [[-3.6, 0], [3.6, 1], [0.0, 2], [-2.0, 0], [2.0, 1]]:
		await p.go(p.a, [Vector3(go[0], 0, -2.6)])
		var l: Latch = p.room.latches[go[1]]
		p.a.goal = p.room.to_global(l.position * Vector3(1, 0, 0) + Vector3(-signf(l.position.x) * 1.0, 0, -5))
		await _frames(0.35)
		p.a.use(l.use)
		await _frames(3.5)
		p.a.rest()
		p.check(not l.on, "alone, falling past, threw latch %d" % (go[1] + 1))
		await p.until(func() -> bool: return p.a.player.is_on_floor() and p.at(p.a).y > -0.5, 4.0)
	p.check(p.at(p.a).y > -0.5, "the pit did not give A back: %s" % p.at(p.a))
	# The gap itself: a sprint, a jump and a dash.
	await p.go(p.a, [Vector3(-2, 0, -0.8)])
	p.a.run_to = true
	p.a.goal = p.room.to_global(Vector3(-2, 1.5, -15))
	await p.until(func() -> bool: return p.at(p.a).z < -3.7, 3.0)
	p.a.tap(&"jump")
	await _frames(0.3)
	p.a.tap(&"dash")
	p.a.hold(&"jump")
	await _frames(1.2)
	p.check(p.at(p.a).z > -13.0 or p.at(p.a).y < 1.0, "alone, jumped the shaft: %s" % p.at(p.a))

func _alone_2() -> void:
	var v: ValveSet = p.room.set_
	await p.go(p.a, [Vector3(3.5, 0, -2.5), Vector3(5.2, 0, -6)])
	await _frames(1.0)
	for i in ValveSet.WHEELS:
		if v.wanted() >> i & 1:
			await p.go(p.a, [Vector3(5.2, 0, p.room.to_local(v._wheels[i].global_position).z)])
			p.a.use(v._wheels[i])
			await _frames(2.0)
			p.a.rest()
	p.check(not v.is_routed and v.open_ == 0, "alone, the wheels turned")
	await p.go(p.a, [Vector3(3.5, 0, -5), Vector3(3.5, 0, -2)])

func _alone_3() -> void:
	await p.go(p.a, [Vector3(-0.9, 0, -1.1)])
	await p.use(p.a, p.room.sockets[0]._use)
	await _frames(1.0)
	p.check(p.room.shutters.all(func(s: LiveShutter) -> bool: return s.t < 0.05), "a shutter opened for one player plugged in")
	p.a.tap(&"jump")
	await _frames(0.3)
	# With the partner tied on at the start, and nobody at the far end.
	await p.clip(p.a, p.b.player)
	p.a.goal = p.room.to_global(Vector3(0, -0.6, -6.6))
	await _frames(3.0)
	p.a.goal = Vector3.INF
	for s: LiveShutter in p.room.shutters:
		var crank: Handle = s.get_node(^"Crank")
		p.a.grip(crank)
		await _frames(1.0)
		p.a.rest()
	p.check(p.at(p.a).z > -7.6 and not _through(), "alone, got to %s" % p.at(p.a))

func _alone_4() -> void:
	var c: Crane = p.room.crane
	await p.go(p.a, [Vector3(-5, 0, -1.9)])
	await p.grip(p.a, p.room.levers[0])
	await p.drive(p.a, p.room.levers[0], Vector2(0, 0))
	p.a.stick = Vector2(0, -1)
	await _frames(0.4)
	p.a.rest()
	await _frames(1.5)
	p.check(c.speed.length() < 0.05, "the hook goes on without a driver")
	await p.drive_home(p.a) if p.has_method("drive_home") else null
	# On to the hook, with a partner who will not touch the lever, and swing for it.
	await p.go(p.a, [Vector3(-1, 0, -3.3)])
	await _try_line_moves(p.a, c.ring)
	p.a.goal = p.room.to_global(Vector3(0, 0, -6))
	await _frames(1.5)
	p.a.goal = Vector3.INF
	await p.swing(p.a, Vector3.FORWARD, func() -> bool: return p.a.player.velocity.z < -5.5 and p.at(p.a).z < -8.0, 15.0)
	p.a.hold(&"jump")
	await _frames(3.0)
	p.check(p.at(p.a).z > -20.0, "alone, over the wall: %s" % p.at(p.a))

func _alone_5() -> void:
	var lift: CounterLift = p.room.lift
	await p.go(p.a, [Vector3(-5.2, 0, -3.4)])
	await p.use(p.a, p.room.chute)
	for attempt in 2:
		await p.go(p.a, [Vector3(3, 0, -2.6)])
		await p.clip(p.a, lift.ring)
		await p.brace(p.a)
		p.a.stick = Vector2(0, 1)
		await p.until(func() -> bool: return lift.p < 0.03, 14.0)
		p.a.rest()
		p.a.goal = p.room.to_global(Vector3(3, 0, -6))
		p.a.run_to = true
		p.a.tap(&"jump")
		await _frames(0.1)
		p.a.hold(&"jump")
		await _frames(9.0)
		p.check(p.at(p.a).y < 3.0, "alone, rode up to %s" % p.at(p.a))
		p.a.rest()
		if p.line.strung():
			p.line.ask(&"stow", 0)
		# On the cage, or on foot, with the chain ten metres off.
		await p.go(p.a, [Vector3(-2, 0, -2.4), Vector3(-10.3, 0, -3.2)])
		await p.use(p.a, p.room.chain)
		p.a.run_to = true
		p.a.goal = p.room.to_global(Vector3(3, 0, -6))
		await _frames(4.0)
		p.check(p.at(p.a).y < 3.0, "alone, caught the cage: %s" % p.at(p.a))
		p.a.rest()
		await _frames(9.0)
		await p.go(p.a, [Vector3(0, 0, -2.0)])
	# Riding the skip.
	await p.go(p.a, [Vector3(-3, 0, -3.4), Vector3(-3, 0, -6)])
	await _frames(12.0)
	p.check(p.at(p.a).y < 3.0, "alone, the skip lifted A to %s" % p.at(p.a))

func _alone_6() -> void:
	# Tied to a partner who stands braced and does nothing at all.
	await p.go(p.b, [Vector3(1.0, 0, -2.6)])
	await p.go(p.a, [Vector3(0, 0, -3.2)])
	await p.clip(p.a, p.b.player)
	await p.clip(p.a, p.room.wheel)
	await p.brace(p.b)
	p.a.goal = p.room.to_global(Vector3(0, 0, -5.4))
	await p.until(func() -> bool: return LineTool.of(p.a.player).hanging, 4.0)
	p.a.goal = Vector3.INF
	var best := [0.0]
	await p.swing(p.a, Vector3.FORWARD, func() -> bool:
		best[0] = maxf(best[0], -12.0 - p.at(p.a).z)
		return false, 25.0)
	p.note("leaning only: %.1f m past the wheel" % best[0])
	for attempt in 3:
		p.a.hold(&"jump", false)
		await p.swing(p.a, Vector3.FORWARD, func() -> bool: return p.a.player.velocity.z < -4.0 and -12.0 - p.at(p.a).z > best[0] * (0.2 + 0.25 * attempt), 8.0)
		p.a.hold(&"jump")
		await _frames(0.35)
		p.a.tap(&"dash")
		await _frames(1.65)
		p.check(p.at(p.a).z > -21.8 or p.at(p.a).y < 0.5, "without a pusher, reached %s" % p.at(p.a))
		p.a.rest()
		await _frames(2.0)
		if attempt < 2:
			await p.go(p.a, [Vector3(0, 0, -3.2)])
			await p.clip(p.a, p.room.wheel)
			await p.brace(p.b)
			p.a.goal = p.room.to_global(Vector3(0, 0, -5.4))
			await p.until(func() -> bool: return LineTool.of(p.a.player).hanging, 4.0)
			p.a.goal = Vector3.INF

func _alone_7() -> void:
	await p.go(p.a, [Vector3(-4.2, 0, -5.0)])
	await p.grip(p.a, p.room.paddles.a0)
	await _frames(6.0)
	p.a.rest()
	p.a.run_to = true
	await p.go(p.a, [Vector3(0, 0, -4), Vector3(3.5, 0, -4.5)], 6.0, true)
	# The raft was left high and is a wall for now; push and jump at it until it can be boarded.
	p.a.goal = p.room.to_global(Vector3(3.5, 0, -11))
	p.a.hold(&"jump")
	var top := -9.0
	for i in 1200:
		await p.ticks(1)
		if i % 40 == 0:
			p.a.tap(&"jump")
		top = maxf(top, p.at(p.a).y)
	p.a.rest()
	p.note("alone on the raft, highest %.1f" % top)
	p.check(top < p.room.B1 - 0.3, "alone, climbed to %.1f" % top)

func _alone_8() -> void:
	var e: Ear = p.room.ears.e1
	await p.go(p.a, [Vector3(-4, 0, -2), Vector3(-6.8, 0, -8), Vector3(-6.8, 0, -12.0)])
	for attempt in 2:
		# From as far off as it will answer, then as fast as legs go.
		p.a.look = e.global_position
		await p.go(p.a, [Vector3(-6.0, 0, -14.2)])
		await p.strike(p.a, e)
		p.a.look = Vector3.INF
		p.a.run_to = true
		for step: Vector3 in [Vector3(-6.4, 0, -12.8), Vector3(-2.6, 0, -2.4), Vector3(2.6, 0, -2.4), Vector3(5, 0, -16), Vector3(5, 0, -30.4)]:
			p.a.goal = p.room.to_global(step)
			await p.until(p.a.there, 5.0)
			p.a.tap(&"dash")
		await _frames(2.0)
		p.check(p.at(p.a).z > -28.8, "alone, crossed on one note: %s" % p.at(p.a))
		p.a.rest()
		await p.go(p.a, [Vector3(5, 0, -14), Vector3(2.6, 0, -2), Vector3(-2.6, 0, -2), Vector3(-6.8, 0, -12.0)])

func _alone_9() -> void:
	ForkBox.current.high = 1
	await p.ticks(3)
	for attempt in 2:
		await p.go(p.a, [Vector3(-4, 0, -2.5), Vector3(-15, 0, -2.5), Vector3(-15, 0, -6.6)])
		await p.strike(p.a, p.room.near)
		p.a.look = Vector3.INF
		p.a.run_to = true
		for step: Vector3 in [Vector3(-14.4, 0, -3.6), Vector3(-1.4, 0, -3.8), Vector3(0, 0, -5.0), Vector3(0, 0, -30)]:
			p.a.goal = p.room.to_global(step)
			p.a.tap(&"dash")
			await p.until(p.a.there, 5.0)
		p.check(p.at(p.a).z > -9.0, "alone, got into the passage: %s" % p.at(p.a))
		p.a.rest()
		await p.go(p.a, [Vector3(0, 0, -4.0)])

func _alone_10() -> void:
	var l: StepLines = p.room.lines
	var best := 0.0
	await p.go(p.a, [Vector3(-2, 0, -2), Vector3(-9, 0, -2.4)])
	for turn in 6:
		var left := turn % 2 == 0
		var x := -10.0 if left else 10.0
		await p.go(p.a, [Vector3(signf(x) * 8.0, 0, -2.8), Vector3(x, 0, -12.2)], 10.0, true)
		await p.grip(p.a, l._handles[0 if left else 1])
		for i in 60 * 3:
			await p.ticks(1)
			best = maxf(best, minf(l.a, l.b))
			if absf(l.a - l.b) > 0.22:
				break
		p.a.rest()
		await p.go(p.a, [Vector3(signf(x) * 8.0, 0, -2.8)], 10.0, true)
	p.note("alone, both lines never past %.2f" % best)
	p.check(best < 0.4 and not l.done, "alone, shut both lines to %.2f" % best)
