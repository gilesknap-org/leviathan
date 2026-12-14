extends SceneTree

const Clock = preload("res://clock.gd")
const STEP := 4.4/60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	controls()
	views()
	interruptions()
	reachable()
	for side in 2:
		assert(solve(Clock.new(),side,true))
	quit()

func walk(game: Clock, players: PackedVector2Array, role: int, target: Vector2) -> void:
	players[role] = game.move(players[role],target-players[role],role)
	assert(players[role].distance_to(target) < .001)
	game.tick(players)
	assert(game.valid(players[role],role))

func grip(game: Clock, players: PackedVector2Array, role: int, direction: int) -> void:
	var node := game.refuge[role]
	var w := game.wheel(role)
	var p := Clock.stop(w,node).lerp(Clock.handle(w,node,direction),.68)
	walk(game,players,role,p)
	assert(game.chain(players[role],role) == direction)

func cross_lane(game: Clock, players: PackedVector2Array, role: int) -> void:
	var p := Clock.stop(role,Clock.INNER[role])
	p.y = Clock.TRACK[role]
	walk(game,players,role,p)
	walk(game,players,role,Vector2(0,p.y))
	assert(game.checkpoint()[role] == Clock.stop(role,Clock.INNER[role]))
	walk(game,players,role,Vector2(signf(-p.x)*5.5,p.y))
	assert(game.crossed & (1<<role))
	assert(absf(game.move(players[role],Vector2(p.x,0),role).x) > 5)

func catch_outer(game: Clock, players: PackedVector2Array, role: int) -> void:
	for i in range(1,9):
		walk(game,players,role,Clock.groove(role,i))
	assert(game.catches & (1<<role))

# Enumerate actual walks, chain interactions and permanent transitions. Collapse
# each fixed floor to its checkpoint. The two arrival bits are separate nodes
# beyond the crowns. Reverse the edges to prove recovery, including detours.
func reachable() -> void:
	var game := Clock.new()
	game.refuge.fill(Clock.SOUTH)
	var queue := [game.snapshot()]
	var incoming := {queue[0]:[]}
	var won := {}
	var guided := {}
	var poses := {}
	while not queue.is_empty():
		var state: PackedInt32Array = queue.pop_back()
		game.apply(state)
		if game.stage == 2:
			poses[game.pose] = true
		if game.arrived == 3:
			won[state] = true
			continue
		var stops := game.checkpoint()
		for side in 2:
			if game.arrived & (1<<side):
				stops[side] = Vector2(0,Clock.EXIT)
		var step := game.suggest(stops)
		var suggested: int = step.get("node",7)
		if step.has("pull"):
			suggested = -1 if step.pull == 1 else -2
		elif step.has("catch"):
			suggested = 5
		elif step.has("cross"):
			suggested = 6
		for role in 2:
			game.apply(state)
			var w := game.wheel(role)
			var node := game.refuge[role]
			if game.arrived & (1<<role):
				continue
			for action in range(-2,8):
				game.apply(state)
				var players := game.checkpoint()
				if action < 0:
					if game.stage == 3:
						continue
					grip(game,players,role,1 if action == -1 else -1)
					assert(game.interact(role,players))
					game.apply(game.save_state())
					game.tick(players)
				elif action < 5:
					if (node == Clock.HUB) == (action == Clock.HUB):
						continue
					var dock := mini(node,action)
					var target := Clock.stop(w,action)
					if not game.open(w,dock):
						assert(game.move(players[role],target-players[role],role).distance_to(target) > 6)
						continue
					walk(game,players,role,target)
				elif action == 5 and node == Clock.OUTER[w] and not game.catches & (1<<role):
					catch_outer(game,players,role)
				elif action == 6 and node == Clock.INNER[w] and game.catches == 3 and role == w:
					cross_lane(game,players,role)
				elif action == 7 and node == Clock.NORTH and game.stage == 3:
					walk(game,players,role,Vector2(players[role].x,-15))
				else:
					continue
				var next := game.snapshot()
				if not incoming.has(next):
					queue.append(next)
					incoming[next] = []
				incoming[next].append(state)
				if action == suggested and role == step.role:
					guided[state] = next
	# Also follow only the third-level hint. A legal turn that keeps sending
	# the two players back to opposite stops would pass plain reachability.
	for start in incoming:
		var path := {}
		var current: PackedInt32Array = start
		while not won.has(current):
			assert(not path.has(current) and guided.has(current))
			path[current] = true
			current = guided[current]
	queue = won.keys()
	while not queue.is_empty():
		for prev in incoming[queue.pop_back()]:
			if not won.has(prev):
				won[prev] = true
				queue.append(prev)
	print("Clock recovery ",won.size(),"/",incoming.size()," fixed states, ",poses.size()," coupled poses")
	assert(won.size() == incoming.size() and won.size() == 2815 and poses.size() == 16)

func solve(game: Clock, side: int, reload := false) -> bool:
	var players := game.checkpoint()
	var cooldown := [0,0]
	var stages := 0
	var saves := 0
	for frame in 12000:
		var before := game.progress()
		var used := false
		for role in 2:
			if role == side and frame%5 == 0:
				continue
			var action := game.probe(role,players)
			var p := players[role]
			players[role] = game.move(p,Vector2(action.x,action.y)*STEP,role)
			assert(absf(game.height(p)-game.height(players[role])) < .035)
			assert(game.valid(players[role],role))
			if action.z and frame >= cooldown[role]:
				assert(game.interact(role,players))
				used = true
				cooldown[role] = frame+24
		game.tick(players)
		stages |= 1<<game.stage
		if before != game.progress() or used:
			var state := game.snapshot()
			var mirror := Clock.new()
			mirror.apply(state)
			assert(mirror.snapshot() == state)
			var saved := game.save_state()
			assert(game.snapshot() == state and saved.size()*4 < 300)
			saves += 1
			if reload:
				game.apply(saved)
				players = game.checkpoint()
				for role in 2:
					assert(game.valid(players[role],role))
		if game.victory:
			print("Clock role ",side," frames ",frame," saves ",saves)
			return not reload or stages == 15
	push_error("Clock stalled ",game.snapshot(),players,game.suggest(players))
	return false

func controls() -> void:
	for side in 2:
		var game := Clock.new()
		var players := game.checkpoint()
		for i in range(side,6,2):
			players[side] = Clock.RECORDS[i].move_toward(Clock.stop(side,Clock.OUTER[side] if i>=4 else Clock.SOUTH),1.1)
			assert(game.valid(players[side],side))
			assert(game.interact(side,players))
			assert(not game.interact(side,players))
		game.refuge.fill(Clock.SOUTH)
		players = game.checkpoint()
		var peer := 1-side
		# Both roles can send the other bridge first, but neither can operate
		# both catches or reach the middle alone.
		var solo := Clock.new()
		var idle := solo.checkpoint()
		for frame in 550:
			var intent := solo.probe(side,idle)
			idle[side] = solo.move(idle[side],Vector2(intent.x,intent.y)*STEP,side)
			if intent.z:
				solo.interact(side,idle)
			solo.tick(idle)
		assert(solo.stage == 0 and solo.catches == 0 and solo.crossed == 0)
		grip(game,players,peer,1)
		for z in [2.4,6,10.55]:
			players[side] = Clock.center(side)+Vector2(0,z)
			assert(not game.interact(peer,players) and game.rattle[side])
			assert(not game.turning[side])
		players[side] = game.checkpoint()[side]
		grip(game,players,side,-1)
		assert(game.interact(peer,players) and game.interact(side,players))
		assert(not game.interact(peer,players))
		var saved := game.save_state()
		for i in Clock.TURN:
			var replica := Clock.new()
			replica.apply(game.snapshot())
			assert(replica.snapshot() == game.snapshot())
			assert(replica.save_state() == saved)
			for w in 2:
				assert(not game.valid(Clock.center(w)+Vector2(0,6),w))
				assert(game.valid(players[w],w))
			game.tick(players)
		assert(game.snapshot() == saved)
		assert(solve(game,side))

		# Tune too early, isolate both inner docks and try overlapping pulls.
		game = Clock.new()
		game.catches = 3
		game.crossed = 3
		game.stage = 2
		game.refuge = PackedInt32Array([Clock.WEST,Clock.EAST])
		game.pose = PackedInt32Array(Clock.LIGHT)
		players = game.checkpoint()
		game.tick(players)
		assert(game.stage == 2)
		for role in 2:
			grip(game,players,role,-1)
		assert(game.interact(side,players))
		var target := game.save_state()
		assert(not game.interact(peer,players) and game.save_state() == target)
		assert(solve(game,side))

func views() -> void:
	for role in 2:
		var game := Clock.new()
		var view := preload("res://clock_view.gd").new()
		root.add_child(view)
		view.build(game,role)
		var players := game.checkpoint()
		assert(view.prompt(players,"Grip").is_empty())
		view.request_hint()
		assert(view.caption().begins_with("HINT"))
		var peer := 1-role
		players[peer] = Clock.RECORDS[peer].move_toward(Clock.stop(peer,Clock.SOUTH),1.)
		assert(game.interact(peer,players))
		view.update(.1,players)
		assert(view.caption().begins_with("HINT"))
		view.update(13,players)
		assert(view.caption() == view.LOGS[peer])
		game.refuge.fill(Clock.SOUTH)
		players = game.checkpoint()
		grip(game,players,role,1)
		view.update(.1,players)
		assert(view.prompt(players,"Grip").contains("Grip"))
		view.request_hint()
		players[peer] = Clock.center(peer)+Vector2(0,6)
		view.update(.1,players)
		assert(not view.caption().begins_with("HINT"))
		assert(not game.interact(role,players))
		view.attempted(players[role])
		assert(view.caption().contains("tight"))
		walk(game,players,peer,Clock.center(peer))
		assert(game.interact(role,players))
		for i in 33:
			game.tick(players)
		view.update(.55,players)
		assert(view.art.gates[4*peer].visible and not view.art.gates[4*role].visible)
		assert(game.valid(Clock.center(role)+Vector2(0,6),role))
		assert(game.source[peer] == Clock.grip_id(role,Clock.SOUTH,1))
		assert(view.art.chains[game.source[peer]].position.y < -.3)
		assert(not is_zero_approx(fmod(view.art.elbows[peer].rotation.y,PI/2)))
		var restored := game.save_state()
		game.apply(restored)
		view.update(0,game.checkpoint())
		assert(not view.art.gates[4*peer].visible)

		game.catches = 3
		game.crossed = 3
		game.stage = 2
		game.pose = PackedInt32Array([0,2])
		game.refuge.fill(Clock.HUB)
		players = game.checkpoint()
		view.update(0,players)
		assert(view.art.chart.visible and view.art.chart.scale.x == 1.)
		for i in 3:
			view.request_hint()
			assert(view.caption().begins_with("HINT"))
		assert(view.caption().contains("Human pull back once"))
		grip(game,players,0,-1)
		assert(game.interact(0,players))
		view.update(.1,players)
		assert(not view.caption().begins_with("HINT"))
		for i in Clock.TURN:
			game.tick(players)
		view.update(.1,players)
		view.request_hint()
		assert(view.caption().contains("Robot, pull back once"))
		grip(game,players,1,-1)
		assert(game.interact(1,players))
		for i in Clock.TURN:
			game.tick(players)
		assert(game.stage == 3 and not game.interact(0,players))
		view.update(0,players)
		assert(view.art.song.visible and view.prompt(players,"Grip").is_empty())
		view.free()

func interruptions() -> void:
	for role in 2:
		var game := Clock.new()
		var players := game.checkpoint()
		# No tick while disconnected. Even a long input cannot cross the
		# far threshold or commit a catch without a second live player.
		game.pose[role] = Clock.SOUTH if role == 0 else Clock.EAST
		players[role] = Clock.stop(role,Clock.OUTER[role])
		for i in range(1,9):
			players[role] = game.move(players[role],Clock.groove(role,i)-players[role],role)
		assert(game.catches == 0)
		game.tick(players)
		assert(game.catches == 1<<role)
		game.catches = 3
		game.stage = 1
		game.refuge = PackedInt32Array(Clock.INNER)
		players = game.checkpoint()
		players[role].y = Clock.TRACK[role]
		players[role] = game.move(players[role],Vector2((1-2*role)*44,0),role)
		assert(game.crossed == 0 and absf(players[role].x)<5.61)
		game.tick(players)
		assert(game.crossed == 1<<role and game.valid(players[role],role))
		assert(game.checkpoint()[role] == game.checkpoint()[1-role])
		# Both on the same wheel. Either walker can veto an unsafe rotation.
		players = game.checkpoint()
		grip(game,players,role,1)
		var w := game.wheel(role)
		players[1-role] = Clock.center(w)+Clock.DIR[game.pose[w]]*5
		assert(not game.interact(role,players))
		assert(not game.turning[w])
		assert(solve(game,role))
