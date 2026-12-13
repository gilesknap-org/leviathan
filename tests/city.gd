extends SceneTree

const City = preload("res://city.gd")
const STEP := 4.4/60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	quit(1)

# Every edge must be invertible, including at dead ends. Following successive
# requests for a precise hint must lead out of every reachable cul-de-sac.
func graph(g: City, count: int) -> void:
	g.plan()
	assert(g.route.size()==count)
	for start in g.route:
		for direction: int in [-1,1]:
			for wheel: int in [-1,0,1]:
				var next := g.travel(start,direction,wheel)
				if next!=City.INVALID:
					assert(g.route.has(next))
					assert(g.travel(next,-direction,wheel)==start)
		g.pose = start
		var seen := {}
		while g.pose!=g.goal:
			assert(not seen.has(g.pose))
			seen[g.pose] = true
			var action := g.plan()
			g.pose = g.travel(g.pose,action.x,action.y)

func solve(g: City, restart: bool) -> void:
	var players: PackedVector2Array = g.checkpoint()
	var cooldown := [0,0]
	var resumed := {}
	for tick in 13200:
		for role in 2:
			var action: Vector3 = g.probe(role,players)
			players[role] = g.move(players[role],Vector2(action.x,action.y)*STEP,role)
			if action.z and tick>=cooldown[role]:
				g.interact(role,players)
				cooldown[role] = tick+24
		g.tick(players)
		var state := g.snapshot()
		g.apply(state)
		assert(g.snapshot()==state)
		if restart and not resumed.has([g.pose,g.stage]) and g.clock:
			resumed[[g.pose,g.stage]] = true
			var saved := g.save_state()
			g.apply(saved)
			assert(not g.clock)
			players = g.checkpoint()
			for role in 2:
				assert(g.valid(players[role],role))
		if g.victory:
			assert(g.pose==g.goal and g.stage==3)
			print("City crossing in ",tick," ticks, ",resumed.size()," restarts")
			return
	assert(false,"Timed out at %s %s" % [g.snapshot(),players])
