extends SceneTree

const Silk = preload("res://silk.gd")
const View = preload("res://silk_view.gd")
const STEP := 4.4/60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.is_debug_build() or not recovery() or not interruptions():
		quit(1)
		return
	for role in 2:
		if not solve(role) or not views(role) or not motion(role):
			quit(1)
			return
	print("Silk passed")
	quit()

# All free hands can reach the grips, released grips and far circle via
# the same permanent deck. Sample its connected component at half metres.
func deck(role: int) -> Dictionary:
	var start := Vector2i(-5,16)
	var queue := [start]
	var seen := {start:true}
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q: Vector2i = p+dir
			if not seen.has(q) and Silk.floor_at(Vector2(q)*.5,role):
				seen[q] = true
				queue.append(q)
	return seen

# Collapse only open-deck travel. Expand every take, release, clip, undo
# and adjacent walk via the real controller. Include both sling orientations,
# parallel misclips and independent rail parking. Work backwards from home.
func recovery() -> bool:
	var game := Silk.new()
	var connected := [deck(0),deck(1)]
	# Include old checkpoints with wraps past zero, an over-wound inner
	# reel or an unbalanced pull. These needn't be reachable from a new start.
	var queue := [game.snapshot()]
	for outer in range(-8,9):
		for inner in range(-8,9):
			queue.append(PackedInt32Array([0,0,outer,inner,1,1,0,0,0,0]))
			if absi(outer)+absi(inner) <= 12:
				queue.append(PackedInt32Array([1,0,outer,inner,1,1,0,0,0,0]))
	for x in 9:
		for y in 9:
			if absi(x-y) > Silk.TILT:
				queue.append(PackedInt32Array([2,0,8,-4,0,0,x,y,0,0]))
	var incoming := {}
	for seed in queue:
		incoming[seed] = []
	var finish := {}
	var handed := {}
	var counts := [0,0,0,0]
	while not queue.is_empty():
		var state: PackedInt32Array = queue.pop_back()
		game.apply(state)
		assert(game.save_state() == state)
		counts[game.stage] += 1
		if game.stage == 2:
			assert(game.crossed() and absi(game.turns[0]) == 8 and absi(game.turns[1]) == 4)
			handed[game.turns[0]] = true
			for role in 2:
				var point := game.checkpoint()[role]
				assert(point.y > game.grip(role).y+.6 and game.can_take(role,point))
				assert(game.move(point,Vector2.ZERO,role).is_equal_approx(point))
		if game.stage == 3:
			var together := PackedVector2Array([Silk.exit_point(0),Silk.exit_point(1)])
			for i in 2:
				assert(connected[i].has(Vector2i((together[i]*2).round())))
			game.tick(together)
			assert(game.victory)
			finish[state] = true
			continue
		for role in 2:
			game.apply(state)
			assert(Silk.floor_at(game.checkpoint()[role],role))
			assert(connected[role].has(Vector2i((game.grip(role)*2).round())))
			for action in [-1,0,1]:
				game.apply(state)
				var players := game.checkpoint()
				players[role] = game.grip(role)
				if action == 0:
					assert(game.interact(role,players))
				elif game.hands[role] == Silk.HELD:
					var goal := Silk.rail(role,game.spread[role]+action) if game.stage == 2 else game.stop(role,game.turns[role]+action)
					var old := game.progress()
					for frame in 80:
						var move := (goal-players[role]).limit_length(STEP)
						players[role] = game.move(players[role],move,role)
						assert(Silk.floor_at(players[role],role))
						game.tick(players)
						if game.progress() != old or game.snag[role]:
							break
					if game.stage < 2 and game.progress() == old:
						assert(game.snag[role] == action and not game.fits(role,game.turns[role]+action))
				else:
					continue
				assert(game.slack() >= 0)
				var next := game.save_state()
				if not incoming.has(next):
					incoming[next] = []
					queue.append(next)
				incoming[next].append(state)
	queue = finish.keys()
	while not queue.is_empty():
		var state: PackedInt32Array = queue.pop_back()
		for prior in incoming[state]:
			if not finish.has(prior):
				finish[prior] = true
				queue.append(prior)
	print("Silk recovery ",finish.size(),"/",incoming.size()," states by stage ",counts)
	assert(finish.size() == incoming.size() and handed.size() == 2)
	assert(counts == [1155,994,520,2])
	return true

func interruptions() -> bool:
	for role in 2:
		var game := Silk.new()
		var players := game.checkpoint()
		var peer := 1-role
		var opening := Silk.AXLES[1]+Vector2.DOWN*2.3
		assert(not game.floor_at(opening,0) and game.floor_at(opening,1))
		assert(not game.floor_at(Silk.HARP+Vector2.RIGHT*2.3,0))
		assert(game.floor_at(Silk.HARP+Vector2.RIGHT*2.3,1))
		assert(not game.interact(role,players))
		players[role] = game.grip(role)
		assert(game.interact(role,players))
		var saved := game.save_state()
		for j in 300:
			var target := game.stop(role,game.turns[role]+Silk.SIDE[role])
			players[role] = game.move(players[role],target-players[role],role)
		assert(game.snapshot() == saved and absf(game.offset(role,players[role])) < .9)
		game.tick(players)
		assert(absi(game.turns[role]) == 7)
		for j in 80:
			game.tick(players)
		assert(absi(game.turns[role]) == 7)
		assert(game.interact(role,players) and game.hands[role] == Silk.FREE)
		for j in 900:
			var move := game.probe(role,players)
			if move.z and j%24 == 0:
				game.interact(role,players)
			players[role] = game.move(players[role],Vector2(move.x,move.y)*STEP,role)
			game.tick(players)
		assert(game.stage == 0 and game.hands[role] == Silk.HELD and game.hands[peer] == Silk.FREE)
		# Merely operating one axis cannot even get past the first comb.
		for stage in 2:
			game = Silk.new()
			game.stage = stage
			if stage:
				game.turns.fill(0)
			game.hands[role] = Silk.HELD
			players = game.checkpoint()
			for j in 1800:
				var target := game.stop(role,game.turns[role]+(1 if stage else Silk.SIDE[role]))
				players[role] = game.move(players[role],target-players[role],role)
				game.tick(players)
			assert(game.shuttle().y < Silk.BARS[stage][0].x and game.hands[peer] == Silk.FREE)
		game.apply(PackedInt32Array([1,0,8,4,2,2,0,0,0,0]))
		players = game.checkpoint()
		assert(game.interact(role,players))
		for j in 35:
			var change := game.stop(role,game.turns[role]+1)-players[role]
			players[role] = game.move(players[role],change,role)
			game.tick(players)
			assert(game.stage == 1)
		assert(game.snag[role] and game.slack() == 0)
		assert(game.save_state()[8+role] == 0)
		var stuck := game.snapshot()
		game.apply(stuck)
		assert(game.snapshot() == stuck)
		for j in 12:
			var change := game.stop(role,game.turns[role]-1)-players[role]
			players[role] = game.move(players[role],change,role)
			game.tick(players)
			if game.slack():
				break
		assert(game.slack() == 1 and not game.snag[role])
		var parked := game.shuttle()
		assert(game.interact(role,players))
		assert(game.shuttle() == parked and game.hands[peer] == Silk.CLIPPED)
		var point := game.checkpoint()[role]
		assert(game.can_take(role,point) and point.distance_to(game.grip(role)) > .6)
	return true

func solve(slow: int) -> bool:
	var game := Silk.new()
	var players := game.checkpoint()
	var stages := 0
	var last := []
	var saves := 0
	for frame in 13200:
		for i in 2:
			var role := (i+slow)%2
			var move := game.probe(role,players)
			var speed := STEP*(.5 if slow == role else 1.)
			players[role] = game.move(players[role],Vector2(move.x,move.y)*speed,role)
			if move.z and frame%24 == 0:
				game.interact(role,players)
		game.tick(players)
		if last != game.progress():
			last = game.progress()
			var fresh := Silk.new()
			fresh.apply(game.save_state())
			assert(fresh.progress() == last)
			if frame > 0 and saves%4 == 0:
				game = fresh
				players = game.checkpoint()
			saves += 1
		stages |= 1<<game.stage
		if game.victory:
			print("Silk slower role ",slow," finished with reloads in ",frame/60.,"s")
			return stages == 15 and saves >= 40
	return false

func views(role: int) -> bool:
	var game := Silk.new()
	var players := game.checkpoint()
	var view := View.new()
	root.add_child(view)
	view.build(game,role)
	assert(view.prompt(players,"Grip").is_empty())
	players[role] = game.grip(role)
	assert(view.prompt(players,"Grip").contains("Grip"))
	for tier in 3:
		view.request_hint()
		assert(view.caption().begins_with("HINT"))
	assert(game.interact(role,players))
	view.update(.1,players)
	assert(not view.caption().begins_with("HINT"))
	for j in 8:
		var target := game.stop(role,game.turns[role]-Silk.SIDE[role])
		players[role] = game.move(players[role],target-players[role],role)
		game.tick(players)
	view.update(.1,players)
	assert(view.prompt(players,"Grip").contains("stop"))
	assert(view.art.guides[role].visible)
	game.apply(PackedInt32Array([1,0,-8,-4,2,2,0,0,0,0]))
	players = game.checkpoint()
	view.update(.1,players)
	assert(view.prompt(players,"Grip").contains("Unclip"))
	for i in 3:
		view.request_hint()
	assert(view.caption().contains("unclip"))
	game.apply(PackedInt32Array([2,0,8,-4,0,0,4,5,0,0]))
	players = game.checkpoint()
	view.update(0,players)
	assert(is_equal_approx(view.art.lift,.5))
	assert(view.prompt(players,"Grip").contains("Take") and game.interact(role,players))
	game.apply(PackedInt32Array([3,1,8,-4,0,0,8,8,0,0]))
	view.update(0,game.checkpoint())
	view.request_hint()
	assert(not view.caption().begins_with("HINT") and view.art.lift == 1.)
	view.free()
	return true

# Run the view at 60 Hz from a 20 Hz replica. The shuttle must travel
# between packets, but settle exactly on the right seam on a fresh join.
func motion(stage: int) -> bool:
	var host := Silk.new()
	host.stage = stage
	if stage:
		host.turns.fill(0)
	var steer := 1-stage
	host.hands.fill(Silk.HELD)
	var game := Silk.new()
	game.apply(host.snapshot())
	var view := View.new()
	root.add_child(view)
	view.build(game,stage)
	var players := host.checkpoint()
	var peak := 0.
	var between := 0.
	for frame in 150:
		var role := steer if host.shuttle().x < 2 else stage
		var direction := 1 if role == steer else -1
		var target := host.stop(role,host.turns[role]+direction)
		players[role] = host.move(players[role],(target-players[role]).limit_length(STEP),role)
		host.tick(players)
		if frame%3 == 0:
			game.apply(host.snapshot())
		var old := view.art.shuttle.position
		view.update(1./60,players)
		var step := old.distance_to(view.art.shuttle.position)
		peak = maxf(peak,step)
		if frame%3:
			between = maxf(between,step)
	assert(game.shuttle().x == 2 and game.shuttle().y > 0)
	assert(between > .07 and peak < .21)
	view.update(0,players)
	assert(view.art.cursor == Vector2(game.shuttle()))
	print("Shuttle max frame step ",peak)
	view.free()
	return true
