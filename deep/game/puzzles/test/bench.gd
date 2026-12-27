extends Node

const Hands := preload("res://puzzles/test/hands.gd")
const Slow := preload("res://puzzles/test/slow.gd")
const ByMouse := preload("res://puzzles/test/by_mouse.gd")
const Focus := preload("res://puzzles/test/focus.gd")

var opt := {}

func run(args: PackedStringArray) -> int:
	var words := PackedStringArray()
	for a in args:
		if "=" in a:
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			words.append(a)
	Settings.volatile = true
	SaveFile.path = "user://puzzle_bench.json"
	SaveFile.erase()
	if opt.has("quality"):
		Settings.put(&"quality", int(opt.quality))
	var broken := _compile()
	var bad := broken.size()
	if Array(broken).any(func(f: String) -> bool: return f.begins_with("res://puzzles/core") or f.begins_with("res://puzzles/test")):
		return bad
	var ids := words[0].split(",")
	var checks := words[1].split(",") if words.size() > 1 else PackedStringArray(["solve", "pad", "focus", "slow", "mouse", "hints", "tully", "save", "fuzz"])
	for id in ids:
		if Array(broken).any(func(f: String) -> bool: return f.begins_with("res://puzzles/%s/" % id)):
			continue
		for check in checks:
			var t := Time.get_ticks_msec()
			var problems := await _in_time(check, id)
			for p: String in problems:
				print("FAIL %s %s: %s" % [id, check, p])
			if problems:
				bad += 1
			else:
				print("ok   %s %s (%.0f s)" % [id, check, (Time.get_ticks_msec() - t) / 1000.0])
	print("FAILED %d" % bad if bad else "ALL PASSED")
	return bad

## A check that never comes back is a failure, not a wait. Seconds of the game.
func _in_time(check: String, id: String) -> Array:
	var done := []
	var go := func() -> void: done.append(await call("_" + check, id))
	go.call()
	var time := 0.0
	while done.is_empty() and time < float(opt.get("patience", "500")):
		await get_tree().process_frame
		time += get_process_delta_time()
	return done[0] if done else ["did not come to an end"]

## Every script of ours, first, so that one start finds everything.
func _compile() -> PackedStringArray:
	var bad := PackedStringArray()
	for folder in _folders("res://puzzles"):
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var s := load(folder + "/" + file) as GDScript
				if not s or not s.can_instantiate():
					print("FAIL does not compile: ", folder, "/", file)
					bad.append(folder + "/" + file)
	return bad

func _folders(from: String) -> PackedStringArray:
	var out := PackedStringArray([from])
	for d in DirAccess.get_directories_at(from):
		out.append_array(_folders(from + "/" + d))
	return out

func _open(id: String) -> QuietPuzzle:
	Game.flags.clear()
	Game.level_states.clear()
	Game.checkpoint_id = ""
	PuzzleStage.wanted = id
	# two=1: laid out for two, for looking at
	if opt.has("two"):
		(load("res://puzzles/%s/%s.gd" % [id, id]) as GDScript).set(&"for_two", true)
	get_tree().change_scene_to_file("res://puzzles/test/stage.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	for i in 20:
		await get_tree().physics_frame
	var stage := get_tree().current_scene as PuzzleStage
	return stage.puzzle()

func _by_hand(id: String, pad: bool) -> Array[String]:
	var p := await _open(id)
	var hands := Hands.new()
	add_child(hands)
	hands.setup(p.level_player(), p, pad)
	Controls.pad_active = pad
	if p.is_solved or p._is_right():
		hands.trouble.append("it begins solved")
	if not await hands.walk(p.to_global(p.call(&"way_in") if p.has_method(&"way_in") else Vector3(0, 0, -1.6))):
		hands.trouble.append("could not walk in: at %s" % hands.player.global_position)
	if not p.occupied():
		hands.trouble.append("the room does not know the player is in it")
	var moves := 0
	var idle := 0
	while not p.is_solved and moves < 160 and hands.trouble.size() < 4 and idle < 900:
		await p._until_still()
		if p.is_solved:
			break
		var move := p.next_move()
		if move.is_empty():
			idle += 1
			await hands.tick()
			continue
		idle = 0
		moves += 1
		if not await hands.make(move, moves % 2 == 0):
			hands.trouble.append("move %d: %s to %d ended at %d" % [moves, move[0].name, move[1], move[0].value])
	if not p.is_solved:
		hands.trouble.append("not solved after %d moves" % moves)
	elif not Game.flag("puzzle_" + id):
		hands.trouble.append("solved but no flag")
	else:
		await hands.tick(300)
	print("     %s: %d moves by %s" % [id, moves, "controller" if pad else "mouse"])
	hands.still()
	var bad := hands.trouble
	hands.queue_free()
	Controls.pad_active = false
	return bad

## Looking from pipe to pipe: see focus.gd. Only the boiler has a wall of pieces side by side.
func _focus(id: String) -> Array[String]:
	if id != "boiler":
		return []
	var p := await _open(id)
	var hands := Hands.new()
	add_child(hands)
	hands.setup(p.level_player(), p, false)
	await hands.walk(p.to_global(Vector3(0, 0, -5)))
	var focus := Focus.new()
	add_child(focus)
	var bad: Array[String] = await focus.go(hands, opt.has("say"),
		[opt.hand == "pad"] if opt.has("hand") else [true, false], Array(opt.stands.split(",")) if opt.has("stands") else Focus.STANDS.keys())
	focus.queue_free()
	hands.queue_free()
	Controls.pad_active = false
	return bad

## Notes struck far apart: see slow.gd. Only where a run of notes is the answer.
func _slow(id: String) -> Array[String]:
	var slow := Slow.new()
	add_child(slow)
	slow.open = _open
	var bad: Array[String] = await slow.go(id)
	slow.queue_free()
	return bad

## Asked for at the lamp, every hint can be read, with subtitles and without. What is said unasked keeps to the setting.
func _hints(id: String) -> Array[String]:
	var bad: Array[String] = []
	for on: bool in [false, true]:
		var p := await _open(id)
		Settings.values.subtitles = on
		var lamp: PuzzleLamp = p.lamps()[0]
		for i in 4:
			lamp.use(p.level_player())
			await get_tree().create_timer(0.4).timeout
			if p.hints != i + 1 or not _reads(p.say("offer" if i == 3 else "hint_%d" % (i + 1)), p.say("hint_%d%s" % [i + 1, p._hint_branch()])):
				bad.append("subtitles %s: hint %d shows '%s'" % [on, i + 1, _caption()])
		for line: Dictionary in [Story.line("direct", &"d1_hub").merged({id = "d1_hub"}), {id = "nobody_spoke_this", who = "tully", text = "Not asked for."}]:
			Story.stop()
			await get_tree().create_timer(0.5).timeout
			Story.say_line(line)
			await get_tree().create_timer(0.4).timeout
			if (_caption() != "") != on:
				bad.append("subtitles %s: '%s' shows '%s'" % [on, line.id, _caption()])
		Story.stop()
	Settings.values.subtitles = Settings.DEFAULTS.subtitles
	return bad

func _caption() -> String:
	return Story._captions._text.text.replace("\n", " ") if Story._captions._back.modulate.a > 0.5 else ""

## The caption is the first page of one of these.
func _reads(one: String, other: String) -> bool:
	return _caption() != "" and (one.begins_with(_caption()) or other.begins_with(_caption()))

## The first post with a mouse, as a person plays it: see by_mouse.gd.
func _mouse(id: String) -> Array[String]:
	if id != "post_1":
		return []
	var one := ByMouse.new()
	add_child(one)
	one.open = _open
	one.make_hands = func(p: QuietPuzzle) -> Node:
		var hands := Hands.new()
		add_child(hands)
		hands.setup(p.level_player(), p, false)
		return hands
	one.again = _again
	one.loud = opt.has("say")
	if opt.has("saved"):
		one.saves = [opt.saved == "1"]
	if opt.has("gaps"):
		one.gaps = Array(opt.gaps.split(",")).map(func(t: String) -> float: return float(t))
	var bad: Array[String] = await one.go()
	one.queue_free()
	return bad

func _solve(id: String) -> Array[String]:
	return await _by_hand(id, false)

func _pad(id: String) -> Array[String]:
	return await _by_hand(id, true)

## Ask at the lamp five times: three hints, an offer, and then it does it.
func _tully(id: String) -> Array[String]:
	var bad: Array[String] = []
	var p := await _open(id)
	for i in 3:
		p.ask()
		if p.hints != i + 1:
			bad.append("hint %d not given" % (i + 1))
		var text := p.say("hint_%d" % (i + 1))
		if not text:
			bad.append("hint %d has no words" % (i + 1))
		for word: String in ["n't", "'ll", "'re", "'m ", "'ve"]:
			if word in text:
				bad.append("a contraction in hint %d" % (i + 1))
	p.ask()
	if p.is_solved or p.helping:
		bad.append("it was done without the offer being taken")
	p.ask()
	var t := 0.0
	while not p.is_solved and t < 240.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not p.is_solved:
		bad.append("Tully could not do it in four minutes")
	else:
		print("     %s: Tully took %.0f s" % [id, t])
	await get_tree().create_timer(2.0).timeout
	return bad

## Half way, through JSON, into a new room; and once more when it is finished.
func _save(id: String) -> Array[String]:
	var bad: Array[String] = []
	var p := await _open(id)
	p.helping = true
	for i in int(opt.get("half", "4")):
		var move := []
		for k in 900:
			await p._until_still()
			move = p.next_move()
			if move or p.is_solved:
				break
			await get_tree().process_frame
		if move and not p.is_solved:
			await p.make_move(move)
	p.helping = false
	p.hints = 2
	await p._until_still()
	var level := Game.level
	var state: Variant = JSON.parse_string(JSON.stringify(level.save_state()))
	var before := JSON.stringify(p.save_state())
	for last in 2:
		var flags := Game.flags.duplicate()
		var q := await _again(id, state, flags)
		var after := JSON.stringify(q.save_state())
		if after != before:
			bad.append("changed by saving: %s became %s" % [before, after])
		if last == 1:
			if not q.is_solved or not Game.flag("puzzle_" + id):
				bad.append("a finished room opened unfinished")
			break
		q.solve()
		var t := 0.0
		while not q.is_solved and t < 240.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		if not q.is_solved:
			bad.append("could not be finished after loading")
			break
		await q._until_still()
		await get_tree().create_timer(3.0).timeout
		before = JSON.stringify(q.save_state())
		state = JSON.parse_string(JSON.stringify(Game.level.save_state()))
	return bad

func _again(id: String, state: Dictionary, flags: Dictionary) -> QuietPuzzle:
	PuzzleStage.wanted = id
	# two=1: laid out for two, for looking at
	if opt.has("two"):
		(load("res://puzzles/%s/%s.gd" % [id, id]) as GDScript).set(&"for_two", true)
	Game.level_states = {puzzle_stage = state}
	Game.level_id = &"puzzle_stage"
	Game.flags = flags
	get_tree().change_scene_to_file("res://puzzles/test/stage.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	for i in 5:
		await get_tree().physics_frame
	return (get_tree().current_scene as PuzzleStage).puzzle()

## Thousands of moves at random; again and again, from wherever that led, the way out must still be there.
func _fuzz(id: String) -> Array[String]:
	var bad: Array[String] = []
	var p := await _open(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opt.get("seed", "1"))
	var rounds := int(opt.get("rounds", "120"))
	var moves := 0
	var most := 0
	var solved := 0
	if p.has_method(&"fuzz"):
		# Puzzles whose moves take time have a quick model of themselves.
		return await p.call(&"fuzz", rng, rounds * 20)
	for r in rounds:
		for i in 25:
			var piece: PuzzlePiece = p.pieces[rng.randi() % p.pieces.size()]
			if piece is KeyPiece:
				continue
			piece.try_value(rng.randi() % piece.count)
			moves += 1
			if p.is_solved:
				break
		var state: Variant = JSON.parse_string(JSON.stringify(p.save_state()))
		var steps := 0
		while not p.is_solved and steps < 200:
			var move := p.next_move()
			if move.is_empty():
				bad.append("no way on after %d random moves: %s" % [moves, state])
				return bad
			if not p.walk_to(move[0], move[1]):
				bad.append("the way out was blocked after %d random moves: %s to %d in %s" % [moves, move[0].name, move[1], state])
				return bad
			steps += 1
		most = maxi(most, steps)
		if not p.is_solved:
			bad.append("still not solved after 200 good moves from %s" % [state])
			return bad
		solved += 1
		p.is_solved = false
		p.helping = false
		for piece in p.pieces:
			piece.enabled = true
		p.load_state(state)
		if p.is_solved:
			p.is_solved = false
			p.reset()
		if r % 40 == 0:
			await get_tree().process_frame
	print("     %s: %d random moves, solvable at all %d stops, never more than %d moves away" % [id, moves, solved, most])
	return bad

# ---- pictures ----------------------------------------------------------

func _shots(id: String) -> Array[String]:
	var p := await _open(id)
	var player := p.level_player()
	player.invulnerable = true
	var out: String = opt.get("out", "/tmp")
	var views: Array = p.call(&"views") if p.has_method(&"views") else []
	views = [["door", Vector3(0, 0, -0.6), 0.0, -4.0, ""]] + views
	var only := String(opt.get("views", ""))
	for v: Array in views:
		if only and v[0] not in only.split(","):
			continue
		if v[4]:
			match v[4]:
				"half":
					for i in 4:
						var move := p.next_move()
						if move:
							p.walk_to(move[0], move[1])
				"solve":
					p.solve()
					while not p.is_solved:
						await get_tree().process_frame
				_:
					p.call(v[4])
			await get_tree().create_timer(float(v[5]) if v.size() > 5 else 2.5).timeout
		player.global_position = p.to_global(v[1] as Vector3)
		player.reset_physics_interpolation()
		player.view.set_facing(deg_to_rad(v[2]), deg_to_rad(v[3]))
		for i in int(opt.get("settle", "14")):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, v[0]])
		print("SHOT %s/%s_%s.png" % [out, id, v[0]])
	return []
