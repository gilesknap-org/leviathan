extends SceneTree

const Clock = preload("res://clock.gd")
const STEP := 4.4/60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	controls()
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
	assert(absf(game.move(players[role],Vector2(-p.x,0)*-1,role).x) > 5)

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
	var poses := {}
	while not queue.is_empty():
		var state: PackedInt32Array = queue.pop_back()
		game.apply(state)
		if game.stage == 2:
			poses[game.pose] = true
		if game.arrived == 3:
			won[state] = true
			continue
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
	queue = won.keys()
	while not queue.is_empty():
		for prev in incoming[queue.pop_back()]:
			if not won.has(prev):
				won[prev] = true
				queue.append(prev)
	print("Clock recovery ",won.size(),"/",incoming.size()," fixed states, ",poses.size()," coupled poses")
	assert(won.size() == incoming.size() and poses.size() == 16)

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
