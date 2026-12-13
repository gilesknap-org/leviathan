extends SceneTree

const Aerie = preload("res://aerie.gd")
const View = preload("res://aerie_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for side in 2:
		var game := Aerie.new()
		var players := game.checkpoint()
		var view := View.new()
		root.add_child(view)
		view.build(game,side)
		view.request_hint()
		var peer := 1-side
		players[peer] = Aerie.nest(0,peer)
		assert(game.interact(peer,players))
		view.update(.1,players)
		assert(view.caption().begins_with("HINT"))
		assert(not game.interact(peer,players))
		players = game.checkpoint()
		var camera := Camera3D.new()
		view.add_child(camera)
		var cooldown := [0,0]
		var seen := 0
		var saves := 0
		for frame in 12000:
			var before := game.snapshot()
			for role in 2:
				if role == side and frame%5 == 0:
					continue
				var input := game.probe(role,players)
				var p := players[role]
				players[role] = game.move(p,Vector2(input.x,input.y)*4.4/60,role)
				assert(absf(game.height(p)-game.height(players[role])) < .07)
				if input.z and frame >= cooldown[role]:
					assert(game.interact(role,players))
					cooldown[role] = frame+24
			game.tick(players)
			if before != game.snapshot():
				saves += 1
				var state := game.snapshot()
				var restored := Aerie.new()
				restored.apply(state)
				assert(restored.snapshot() == state)
				assert(solve_from(restored))
				game.apply(state)
				if side == 1:
					players = game.checkpoint()
			if frame%60 == 0 or before != game.snapshot():
				view.update(1.,players)
				assert(not view.prompt(players,"Use").is_empty())
				for j in 3:
					view.request_hint()
					assert(view.caption().length()>10)
			if not seen & (1<<game.stage):
				seen |= 1<<game.stage
				var q := players[side]
				camera.position = Vector3(q.x,game.height(q)+[1.62,.972][side],q.y)
				await process_frame
				await process_frame
			if game.victory:
				print("Wind Harps role ",side," frames ",frame," saves ",saves)
				break
		if not game.victory or seen != 15:
			push_error("Stalled at %s %s" % [game.snapshot(),players])
			quit(1)
			return
		view.free()
	controls()
	# Let the audio mixer retire stopped playback before quitting.
	await create_timer(.15).timeout
	quit()

func solve_from(game: Aerie) -> bool:
	var players := game.checkpoint()
	for frame in 12000:
		if game.victory:
			return true
		for side in 2:
			var action := game.probe(side,players)
			players[side] = game.move(players[side],Vector2(action.x,action.y)*4.4/60,side)
			if action.z and not game.interact(side,players):
				return false
	return false

func controls() -> void:
	var game := Aerie.new()
	var players := game.checkpoint()
	for side in 2:
		var start := Vector2(Aerie.center(side),-2)
		assert(game.move(start,Vector2(0,-.06),side) == start)
		players[side] = Aerie.nest(0,side)
		assert(game.interact(side,players))
		players[side] = Aerie.string_at(0,side,1)
		assert(game.interact(side,players))
	assert(game.records == 3 and game.shelf == 0)
	assert(solve_from(game))
	game = Aerie.new()
	game.shelf = 2
	game.stage = 1
	players[1] = Aerie.string_at(2,1,2)
	assert(not game.interact(1,players))
	for i in [2,3]:
		game.shelf = i
		var count := 0
		for a in 3:
			for b in 3:
				if b != Aerie.JAMMED[i-2] and Aerie.LOADS[0][a]+Aerie.LOADS[1][b] == Aerie.TOTAL[i-2]:
					count += 1
					assert(game.answer(0) == a and game.answer(1) == b)
		assert(count == 1)
	game.shelf = 4
	game.stage = 2
	for role in 2:
		players[role] = Aerie.string_at(4,role,1)
		assert(not game.interact(role,players))
	assert(game.beat == 0 and solve_from(game))
	# Walk back down an open current, then let both probes rejoin the ascent.
	game = Aerie.new()
	game.stage = 1
	players = game.checkpoint()
	for side in 2:
		players[side].x = Aerie.center(side)
		for step in 300:
			players[side] = game.move(players[side],Vector2(0,.065),side)
		assert(game.height(players[side]) < 11)
		assert(game.move(players[side],Vector2(.07,0),side).x > players[side].x)
	for frame in 12000:
		for side in 2:
			var action := game.probe(side,players)
			players[side] = game.move(players[side],Vector2(action.x,action.y)*4.4/60,side)
			if action.z and not game.released:
				assert(game.interact(side,players))
		if game.released:
			break
	assert(not game.victory and game.released in [1,2])
	var first := 0 if game.released == 1 else 1
	assert(not game.interact(first,players))
	assert(solve_from(game))
