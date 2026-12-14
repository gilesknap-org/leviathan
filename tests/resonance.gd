extends SceneTree

const Game = preload("res://resonance.gd")
const View = preload("res://resonance_view.gd")

func _initialize() -> void:
	run.call_deferred()

func restored(game: Game) -> Game:
	var copy := Game.new()
	copy.apply(game.snapshot())
	assert(copy.snapshot() == game.snapshot())
	return copy

func render() -> void:
	var game := Game.new()
	var view := View.new()
	root.add_child(view)
	view.build(game,0)
	var camera := Camera3D.new()
	camera.fov = 76
	root.add_child(camera)
	for stage in 4:
		game.stage = stage
		var p := game.checkpoint()
		camera.position = Vector3(p[0].x,1.62,p[0].y)
		view.update(2,p)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/resonance-%d.png" % stage)
	view.queue_free()
	camera.queue_free()
	# Allow the mixer to release its last positional playback.
	await create_timer(.4).timeout
	quit()

func resume_previous() -> bool:
	# Old saves used all four call / fever indices. Resume partial deliveries,
	# half-drunk springs, wards and active lures without discarding a choice.
	var states: Array[PackedInt32Array] = []
	for i in 4:
		states.append(PackedInt32Array([0,0,i,3,1,0,21,0,0,-1,-1,0,0,0]))
		var strikes: Array = Game.THREATS[i]
		for step in [[-1,-1,1],[strikes[0],-1,0],[strikes[1],strikes[0],0]]:
			states.append(PackedInt32Array([2,0,4,0,0,0,11,2,i,step[0],step[1],step[2],1,0]))
	states.append(PackedInt32Array([1,0,4,0,0,0,266,1,0,-1,-1,0,0,0]))
	states.append(PackedInt32Array([3,0,4,0,0,0,11,2,4,-1,-1,0,0,1]))
	for state in states:
		var game := Game.new()
		game.apply(state)
		if game.snapshot() != state:
			return false
		var players := game.checkpoint()
		for frame in 9000:
			for role in 2:
				var a := game.probe(role,players)
				players[role] = game.move(players[role],Vector2(a.x,a.y)*4.4/60,role)
				if a.z and not game.interact(role,players):
					return false
			game.tick(players)
			if game.victory:
				break
		if not game.victory:
			printerr("Stuck after legacy save ",state)
			return false
	print("Resumed ",states.size()," previous checkpoints")
	return true

# At either end of the crossing a single player is insufficient, even
# with the right flowers already chosen. No progress while disconnected.
func escort(game: Game, players: PackedVector2Array, slow: int) -> bool:
	var start := game.snapshot()
	var replica := restored(game)
	var view := View.new()
	root.add_child(view)
	view.build(replica,slow)
	assert(view.art.haloes[0].visible)
	for i in 2:
		players.clear()
		players.append_array(game.checkpoint())
		for frame in 800:
			players[i] = game.move(players[i],players[i].direction_to(Game.CENTER)*4.4/60.,i)
			game.tick(players)
			assert(not game.interact(i,players))
		assert(not game.cooled and game.cell.distance_to(Game.nest(game.lure)) <= Game.REACH+.1)
		game.apply(start)
	# Lose the nearer ring. The other player should be able to recover the
	# escort even if both have wandered back to a different part of the room.
	players.fill(Game.RELIC)
	for frame in 180:
		players[slow] = game.move(players[slow],Vector2.UP*4.4/60.,slow)
	assert(game.snapshot() == start)
	game.tick(players)
	assert(game.snapshot() == start)
	var lead := 0
	var restarts := 0
	var peak := 0.
	var between := 0.
	for frame in 4500:
		lead |= 1<<game.leader()
		for i in 2:
			var a := game.probe(i,players)
			var speed := 2.2 if slow == i else 4.4
			players[i] = game.move(players[i],Vector2(a.x,a.y)*speed/60.,i)
		var prior := game.progress()
		game.tick(players)
		if prior != game.progress():
			assert(game.cell.distance_to(restored(game).cell) < .008)
			restarts += 1
		if frame%3 == 0:
			replica.apply(game.snapshot())
		var old := view.art.keeper.position
		var point := view.art.flyer
		view.update(1./60.,players)
		var step := old.distance_to(view.art.keeper.position)
		peak = maxf(peak,maxf(step,point.distance_to(view.art.flyer)))
		if frame%3:
			between = maxf(between,point.distance_to(view.art.flyer))
		if game.can_mend(players):
			break
	assert(lead == 3 and restarts >= 12 and game.can_mend(players))
	assert(between > .026 and peak < .19)
	view.update(0,players)
	assert(view.art.flyer == replica.cell)
	print("Escort, half speed ",slow," saves ",restarts," peak frame step ",peak)
	view.free()
	return true

func blocked() -> bool:
	var game := Game.new()
	game.apply(PackedInt32Array([2,0,4,0,0,3,11,2,2,1,3,0,0,0]))
	for frame in 240:
		var p := game.cell.move_toward(Game.CENTER,2)
		game.tick(PackedVector2Array([Game.mirror(p),p]))
		assert(game.cell.distance_to(Game.vent(3)) >= Game.PLUME-.001)
	assert(game.brushing() and not game.cooled)
	game = restored(game)
	var players := game.checkpoint()
	for frame in 1600:
		for i in 2:
			var a := game.probe(i,players)
			players[i] = game.move(players[i],Vector2(a.x,a.y)*4.4/60.,i)
		game.tick(players)
		if game.can_mend(players):
			return true
	return false

func run() -> void:
	if "--render" in OS.get_cmdline_user_args():
		await render()
		return
	if not resume_previous() or not blocked():
		quit(1)
		return
	var game := Game.new()
	for circuit in 2:
		game.circuit = circuit
		game.suggestion()
		assert(game.routes[circuit].size() == 84)
		for mask: int in game.routes[circuit]:
			game.board = mask
			var steps := 0
			while game.board != Game.GOALS[circuit]:
				game.board = Game.shift(game.board,game.suggestion())
				steps += 1
				assert(steps < 12)
	print("All 84 placements recoverable for each current")
	game = Game.new()
	var players := game.checkpoint()
	players[0] = Game.bed(0,0)
	assert(not game.interact(0,players))
	players.fill(Game.RELIC)
	for role in 2:
		assert(game.interact(role,players))
		game = restored(game)
		assert(not game.interact(role,players))
	assert(game.memory == 3)
	game.stage = 2
	players[1] = Game.nest(1)
	players[0] = Game.nest(0)
	assert(not game.interact(0,players))
	assert(game.interact(1,players))
	assert(game.interact(0,players))
	assert(game.recovery == 3)
	players.fill(Game.CENTER)
	assert(game.interact(1,players))
	game = restored(game)
	assert(not game.interact(1,players))
	assert(game.interact(0,players))
	assert(game.recovery == 0)
	players[1] = Game.nest(0)
	players[0] = Game.nest(2)
	assert(game.interact(1,players))
	assert(game.interact(0,players))
	game = restored(game)
	players[1] = Game.CENTER
	players[0] = Game.nest(1)
	assert(not game.interact(0,players))
	players[1] = Game.nest(3)
	assert(not game.interact(0,players))
	assert(escort(game,players,0))
	assert(game.interact(0,players))
	assert(game.healed == 2 and game.warder() == 0)
	for attempt in 3:
		players[0] = Game.nest(0)
		players[1] = Game.nest(1)
		assert(not game.interact(1,players))
		assert(game.interact(0,players) and game.interact(1,players))
		assert(game.recovery == 3 and game.healed == 2)
		players.fill(Game.CENTER)
		assert(game.interact(0,players) and game.interact(1,players))
	players[0] = Game.nest(1)
	players[1] = Game.nest(3)
	assert(game.interact(0,players) and game.interact(1,players))
	players[1] = Game.nest(0)
	assert(not game.interact(1,players))
	players[0] = Game.nest(2)
	assert(not game.interact(0,players))
	assert(not game.interact(1,players))
	assert(escort(game,players,1))
	assert(game.interact(1,players) and game.stage == 3)
	assert(game.health == PackedInt32Array([4,4]))
	print("Discovery, recovery, alternate ward and interrupted protection passed")
	for restart in [false,true]:
		game = Game.new()
		players = game.checkpoint()
		var ticks := 0
		var saves := 0
		var cooldown := [0,0]
		var seen := -1
		var views: Array[View] = []
		for role in 2:
			var view := View.new()
			root.add_child(view)
			view.build(game,role)
			views.append(view)
		var sample := Game.new()
		var reader := views[0]
		reader.data = sample
		reader.request_hint()
		sample.carrying = 2
		reader.update(.1,players)
		assert(reader.caption().begins_with("HINT"))
		reader.request_hint()
		reader.request_hint()
		assert(reader.caption().contains("collect Fork"))
		sample.carrying = 3
		reader.update(.1,players)
		assert(reader.caption().is_empty())
		reader.request_hint()
		assert(reader.caption().contains("plant"))
		sample.stage = 1
		reader.update(.1,players)
		for j in 3:
			reader.request_hint()
		sample.board = Game.shift(sample.board,sample.suggestion())
		reader.update(.1,players)
		assert(reader.caption().is_empty())
		reader.request_hint()
		assert(reader.caption().contains("use "))
		sample.stage = 2
		sample.healed = 2
		reader.update(.1,players)
		assert(reader.caption().contains("ward"))
		for j in 3:
			reader.request_hint()
		assert(reader.caption().contains("Human, ward Rose. Robot, lure at Lily"))
		sample.shield = 1
		reader.update(.1,players)
		reader.request_hint()
		assert(reader.caption().contains("Robot, lure at Rose"))
		sample.lure = 3
		sample.cell = Game.nest(3)
		reader.update(.1,sample.checkpoint())
		assert(reader.art.flyer == sample.cell)
		reader.request_hint()
		assert(reader.caption().contains("Robot, walk the cell"))
		sample.cell = sample.cell.move_toward(Game.CENTER,.3)
		reader.update(.1,sample.checkpoint())
		assert(reader.caption().contains("Robot, walk the cell"))
		reader.update(.1,players)
		reader.request_hint()
		assert(reader.caption().contains("dotted line"))
		reader.update(.1,sample.checkpoint())
		assert(reader.caption().is_empty())
		sample.cooled = true
		sample.cell = Game.CENTER
		assert(sample.checkpoint()[0].distance_to(sample.checkpoint()[1]) > 1.4)
		reader.update(.1,sample.checkpoint())
		assert(reader.caption().contains("drinks"))
		reader.request_hint()
		assert(reader.caption().contains("Human, walk to Bell") and reader.caption().contains("mend at Iris"))
		sample.cooled = false
		# Regrouping can end before the twelve-second hint expires.
		var spring := PackedVector2Array([Game.CENTER,Game.CENTER])
		sample.shield = -1
		sample.lure = -1
		for tier in range(1,4):
			sample.recovery = 3
			reader.update(.1,players)
			reader.hint = 0
			for press in tier:
				reader.request_hint()
			assert("spring" in reader.caption())
			assert(sample.interact(1,spring))
			reader.update(.1,players)
			if tier == 3:
				assert(reader.caption().is_empty())
				reader.request_hint()
				assert("Human, drink" in reader.caption())
			assert(sample.interact(0,spring))
			reader.update(.1,players)
			assert(reader.caption().is_empty())
		reader.data = game
		while not game.victory and ticks < 18000:
			if seen != game.stage:
				seen = game.stage
				print("Stage ",seen," at ",ticks/60.0)
				for view in views:
					view.data = game
					view.update(.1,players)
					for i in 3:
						view.request_hint()
						assert(view.caption().begins_with("HINT"))
					assert(not view.prompt(players,"E").is_empty())
				await process_frame
			ticks += 1
			for role in 2:
				var action := game.probe(role,players)
				var speed := 2.2 if role == int(restart) else 4.4
				players[role] = game.move(players[role],Vector2(action.x,action.y)*speed/60,role)
				if action.z and ticks >= cooldown[role]:
					cooldown[role] = ticks+24
					assert(game.interact(role,players))
					game = restored(game)
					if restart:
						players = game.checkpoint()
					for view in views:
						view.data = game
						view.update(.07,players)
						view.attempted(players[view.role])
						assert(not view.prompt(players,"E").is_empty())
					saves += 1
			var before := game.progress()
			game.tick(players)
			if restart and before != game.progress():
				game = restored(game)
				players = game.checkpoint()
		for view in views:
			view.queue_free()
		await process_frame
		print("Restart each save ",restart," seconds ",ticks/60.0," saves ",saves," state ",game.snapshot())
		assert(game.victory and game.memory == 3 and saves == 21)
	await create_timer(.4).timeout
	quit()
