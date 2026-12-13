extends "res://../tests/city.gd"

const High = preload("res://highstreet.gd")

const View = preload("res://highstreet_view.gd")

func run() -> bool:
	var g := High.new()
	var players := PackedVector2Array([High.HINGE+Vector2.RIGHT*2,High.CLEWS[0]])
	assert(g.valid(High.LINE,1) and not g.valid(High.LINE,0))
	assert(g.valid(High.PIPE,1) and not g.valid(High.PIPE,0))
	assert(not g.interact(1,players))
	assert(g.interact(0,players))
	for i in 60:
		g.tick(players)
	assert(not g.interact(1,players))
	players[0].x -= 4
	assert(g.interact(0,players))
	assert(not g.interact(1,players))
	g.apply(g.save_state())
	assert(g.interact(1,players))
	assert(g.valid(High.HINGE.lerp(High.CLEWS[0],.5),0))
	players[0] = High.DRUM+Vector2.RIGHT*1.8
	players[1] = High.PIPE
	assert(not g.interact(0,players))
	assert(g.interact(1,players))
	for i in 12:
		assert(not g.interact(0,players))
	assert(g.blocked and g.pose==Vector3i(-4,0,0))
	assert(graph(g,30))
	assert(solve(High.new(),false,View))
	var right := High.new()
	right.angle = 1
	assert(solve(right,true,View))
	return true
