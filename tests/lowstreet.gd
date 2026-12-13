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
	assert(solve(Low.new(),false,View))
	assert(solve(Low.new(),true,View))
	return true
