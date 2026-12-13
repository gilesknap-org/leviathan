extends SceneTree

const City = preload("res://city.gd")
const STEP := 4.4/60.

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	# A failed assertion unwinds its function without setting the exit code.
	quit(0 if run() else 1)

func run() -> bool:
	var upper := preload("res://highstreet.gd").new()
	var lower := preload("res://lowstreet.gd").new()
	assert(City.center(upper.goal)==City.center(lower.pose))
	assert(upper.PUMP==City.stair(0))
	assert(is_equal_approx(upper.height(upper.PUMP),lower.height(City.stair(0))))
	return true

# Every edge must be invertible, including at dead ends. Following successive
# requests for a precise hint must lead out of every reachable cul-de-sac.
func graph(g: City, count: int) -> bool:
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

	return true

func solve(g: City, restart: bool, scenery: Script) -> bool:
	var view := scenery.new() as Node3D
	root.add_child(view)
	view.build(g,int(restart))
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
		if tick%60==0 or g.victory:
			view.update(1.,players)
			view.prompt(players,"Use")
			view.request_hint()
			if g.victory:
				assert(not view.caption().begins_with("HINT"))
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
			view.free()
			return true
	assert(false,"Timed out at %s %s" % [g.snapshot(),players])
	return false
