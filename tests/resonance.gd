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

func run() -> void:
	if "--render" in OS.get_cmdline_user_args():
		await render()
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
	players[1] = Game.nest(0)
	assert(game.interact(0,players))
	assert(game.healed == 1)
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
		for level in range(1,4):
			sample.recovery = 3
			reader.update(.1,players)
			reader.hint = 0
			for press in level:
				reader.request_hint()
			assert("central spring" in reader.caption())
			sample.recovery = 0
			reader.update(.1,players)
			assert(reader.caption().is_empty())
		reader.data = game
		while not game.victory and ticks < 12000:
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
				players[role] = game.move(players[role],Vector2(action.x,action.y)*4.4/60,role)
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
			game.tick(players)
		for view in views:
			view.queue_free()
		await process_frame
		print("Restart each save ",restart," seconds ",ticks/60.0," saves ",saves," state ",game.snapshot())
		assert(game.victory)
	await create_timer(.4).timeout
	quit()
