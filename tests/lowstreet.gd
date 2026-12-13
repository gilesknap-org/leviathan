extends "res://../tests/city.gd"

const Low = preload("res://lowstreet.gd")

const View = preload("res://lowstreet_view.gd")

# Check the mask independently against the turning corners and sides.
func sweep() -> bool:
	var cells := {}
	var pin := Low.pivot(Vector3i.ZERO,1)
	for i in 181:
		var a := PI*i/360.
		for j in 101:
			var t := 2.*j/100.-1.
			for side: int in [-1,1]:
				for point: Vector2 in [Vector2(side*1.32,t*4.32),Vector2(t*1.32,side*4.32)]:
					var p := pin+(City.LANDING+point-pin).rotated(a)
					var cell := Vector2i(((p-City.LANDING)/City.STEP).round())
					cells[cell] = true
	assert(cells.size()==Low.SWEEP.size())
	for cell in Low.SWEEP:
		assert(cells.has(cell))
	return true

func ride(role: int) -> bool:
	var g := Low.new()
	g.stage = 1
	var players := g.checkpoint()
	players[0].x -= .6
	assert(g.interact(1,players) and g.interact(0,players))
	assert(g.straight_end(1)==Vector3i(0,-5,0))
	for i in City.SLIDE*2+17:
		var before := g.origin()
		g.tick(players)
		assert(g.clock and g.move(players[role],Vector2.RIGHT,role)==players[role])
		if i>=City.SLIDE:
			assert(absf(before.distance_to(g.origin())-City.STEP/City.SLIDE)<.0001)
		for r in 2:
			assert(players[r].is_equal_approx(g.aboard(g.riders[r])))
	var here := g.origin()
	assert(g.interact(role,players) and not g.interact(1-role,players))
	assert(here==g.origin() and g.straight_end(1)==Vector3i(0,-3,0))
	var copy := Low.new()
	copy.apply(g.snapshot())
	assert(copy.origin()==here and copy.brake==g.clock)
	var saved := g.save_state()
	assert(saved.size()==15)
	g.apply(saved)
	assert(not g.clock and not g.rolling and not g.brake)
	assert(g.pose==Vector3i(0,-3,0) and g.stage==1)
	for i in copy.clock:
		copy.tick(players)
	assert(copy.pose==g.pose and not copy.clock)
	players[0].x += 1.2
	assert(copy.interact(0,players))
	for i in 3*City.SLIDE:
		copy.tick(players)
	assert(not copy.clock and copy.pose==Vector3i.ZERO)
	return true

# Play from every reachable save, including both headings at dead ends.
# A straight can only skip cells with no turning option in either direction.
func recover(g: Low) -> bool:
	for start: Vector3i in g.route:
		g.pose = start
		g.stage = 1
		g.victory = false
		g.helm = 0
		g.apply(g.save_state())
		var players := g.checkpoint()
		for role in 2:
			assert(g.valid(players[role],role))
		var pushes := 0
		var before := g.pose
		var direction := 0
		for tick in 13200:
			if not g.clock:
				for role in 2:
					var action := g.probe(role,players)
					players[role] = g.move(players[role],Vector2(action.x,action.y)*STEP,role)
					if action.z:
						g.interact(role,players)
				if g.clock:
					pushes += 1
					direction = g.stroke
			g.tick(players)
			if g.pose!=before:
				before = g.pose
				if g.clock:
					assert(not g.helm and g.stroke==direction and g.pose!=g.goal)
					for d: int in [-1,1]:
						for w: int in [-1,1]:
							assert(g.travel(g.pose,d,w)==City.INVALID)
			if g.victory:
				break
		assert(g.victory,"Stranded from %s at %s" % [start,g.pose])
		if start==Vector3i.ZERO:
			assert(pushes==8)
	return true

func run() -> bool:
	assert(sweep())
	var g := Low.new()
	for i in 101:
		var p := City.stair(i*.01)
		assert(g.valid(p,0) and g.valid(p,1))
		assert(absf(g.height(p)-(10.-i*.1))<.001)
	g.stage = 1
	var players := g.checkpoint()
	assert(g.valid(players[1],1) and not g.valid(players[1],0))
	players[0].x -= .6
	assert(not g.interact(0,players))
	players[1].y -= 1.5
	assert(g.interact(1,players))
	for i in 12:
		assert(not g.interact(0,players))
	assert(g.blocked and g.pose==Vector3i.ZERO)
	players[1].y += 1.5
	assert(g.interact(1,players))
	players[1] = Low.ENTRY
	assert(not g.interact(0,players))
	players[1] = City.LANDING
	assert(g.interact(0,players))
	assert(g.interact(1,players))
	for i in City.SLIDE:
		assert(not g.interact(1,players))
		assert(g.move(players[0],Vector2.RIGHT,0)==players[0])
		g.tick(players)
	assert(g.pose==Vector3i(0,-1,0))
	players[0].x += 1.2
	assert(g.interact(0,players))
	g.apply(g.save_state())
	assert(g.pose==Vector3i.ZERO)
	assert(graph(g,128))
	assert(ride(0) and ride(1))
	assert(recover(g))
	assert(solve(Low.new(),false,View))
	assert(solve(Low.new(),true,View))
	return true
