extends SceneTree

const Springs = preload("res://springs.gd")
const View = preload("res://springs_view.gd")
const STEP := 4.4/60.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			push_error(message)

func run() -> void:
	check(controls(),"Controls did not finish")
	check(recovery(),"Recovery did not finish")
	check(views(),"Views did not finish")
	if failures == 0:
		print("Two Springs passed")
	quit(int(failures != 0))

func controls() -> bool:
	var game := Springs.new()
	var players := game.checkpoint()
	var start := players[1]
	check(game.move(start,Vector2(0,-20),0).y >= 3,"Human entered the low gallery")
	check(game.move(start,Vector2(0,-20),1).y < -10,"Robot failed to pass under the throat")
	check(game.move(Springs.MOUTH,Vector2(12,0),1).x <= 4.66,"Crossed a folded bridge")
	players[0] = game.grip()
	players[1] = Springs.YOUNG
	for i in 12:
		check(game.interact(1,players),"Valve failed to reverse")
	check(not game.learned and not game.valves,"Robot alone woke a chamber")
	check(game.interact(0,players),"Take cuff")
	players[0] = game.move(players[0],Vector2(0,-24),0)
	game.tick(players)
	check(game.interact(0,players) and game.cuff==240,"Set cuff at far end")
	check(not game.stage and not game.learned,"Human alone woke a chamber")
	for i in 2:
		players[1] = Springs.YOUNG if not i else Springs.OLD
		check(game.interact(1,players),"Open valve")
	check(game.interact(0,players),"Return cuff")
	players[0] = game.move(players[0],Vector2(0,6),0)
	game.tick(players)
	check(game.interact(0,players) and not game.learned,"Split pressure woke a chamber")
	check(game.interact(1,players) and game.learned==2,"Could not start with the far bud")
	for i in 600:
		game.tick(players)
	check(game.learned==2 and not game.stage,"Waiting solved the room")
	# Take the shared branch, abandon the little one, overdraw the old
	# wall, return to the child and reverse the route without a reset.
	game.apply(PackedInt32Array([2,0,3,3,180,0,0,0,0]))
	players = game.checkpoint()
	check(game.move(Springs.MOUTH,Vector2(9,0),1).x > 11.9,"No raised bridge")
	check(game.interact(1,players),"Offer hand")
	var safe := game.progress()
	for i in 120:
		players[1] = Springs.bow(-18.+.1*i)
		game.tick(players)
	check(game.child==Springs.REACH,"Ran beyond the warmth")
	check(safe != game.progress(),"No progress at the first refuge")
	check(game.interact(0,players),"Overdraw")
	players[0].y = -24
	game.tick(players)
	check(game.interact(0,players) and game.sheltered() and game.stage==2,"Premature transfer")
	var wire := game.snapshot()
	var copy := game.save_state()
	check(game.snapshot()==wire and not copy[7] and copy[6]==game.child,"Saving disturbed the escort")
	check(game.interact(0,players),"Recover cuff")
	players[0].y = -18
	game.tick(players)
	check(game.child==Springs.REACH,"Child jumped to a distant hand")
	for i in 120:
		players[1] = Springs.bow(-6.-.1*i)
		game.tick(players)
	check(game.child<=2,"Could not backtrack")
	check(solve(game,players),"Could not recover after the detour")
	return true

# Normal inputs on the same cooldown as the two network clients. Both
# decisions precede either move. A saved game starts with empty hands.
func solve(game: Springs, players: PackedVector2Array, slow := -1) -> bool:
	var cooldown := [0,0]
	for t in 7200:
		var actions := [game.probe(0,players),game.probe(1,players)]
		for role in 2:
			var action: Vector3 = actions[role]
			var speed := STEP*(.5 if slow==role else 1.)
			players[role] = game.move(players[role],Vector2(action.x,action.y)*speed,role)
			if not game.valid(players[role],role):
				return false
			if action.z and t >= cooldown[role]:
				game.interact(role,players)
				cooldown[role] = t+24
		game.tick(players)
		if game.victory:
			return game.stage==3 and game.learned==3 and game.nested
	return false

func recovery() -> bool:
	var game := Springs.new()
	for slow in 2:
		game = Springs.new()
		check(solve(game,game.checkpoint(),slow),"Half speed role %d" % slow)
	var starts := []
	for learned in 4:
		for valves in 4:
			for dock in 5:
				starts.append(PackedInt32Array([int(learned==3),0,valves,learned,dock*60,1,0,0,0]))
	for distance in [0,17,38,60,84,113,120]:
		for cuff in [0,60,117,180,240]:
			starts.append(PackedInt32Array([2,0,3,3,cuff,1,distance,1,0]))
	for cuff in [60,120,180,240]:
		starts.append(PackedInt32Array([2,0,3,3,cuff,1,120,0,1]))
	starts.append(PackedInt32Array([3,0,3,3,240,0,120,0,1]))
	for start in starts:
		game.apply(start)
		check(game.snapshot()==start,"Wire roundtrip")
		game.apply(game.save_state())
		check(not game.held and not game.leading,"Grip survived host exit")
		check(solve(game,game.checkpoint()),"Stranded from %s" % str(start))
	print("Checked %d interrupted states" % starts.size())
	return true

func views() -> bool:
	for role in 2:
		var game := Springs.new()
		var view := View.new()
		root.add_child(view)
		view.build(game,role)
		var players := game.checkpoint()
		check(view.prompt(players,"Pad").is_empty(),"Travel prompt")
		players[0] = game.grip()
		players[1] = Springs.OLD
		view.update(.1,players)
		check(view.prompt(players,"Pad").contains("Pad"),"No binding")
		for tier in 3:
			view.request_hint()
			check(view.caption().begins_with("HINT"),"Missing hint")
		check(view.caption().contains("open"),"No precise step")
		game.interact(1,players)
		view.update(.1,players)
		check(not view.caption().begins_with("HINT"),"Stale guidance")
		view.request_hint()
		check(view.caption().contains("take"),"Next legal step")
		game.apply(PackedInt32Array([2,0,3,3,60,0,118,1,0]))
		view.update(0,game.checkpoint())
		var z := view.art.little.position.z
		check(is_equal_approx(z,game.cradle().y),"Rejoin on bow")
		game.child = 120
		for frame in 3:
			view.update(1./60.,game.checkpoint())
			var next := view.art.little.position.z
			check(next > z and next-z < .06,"Stepped escort")
			check(is_equal_approx(next,view.art.shadows[2].position.z),"Detached shadow")
			z = next
		players = game.checkpoint()
		view.update(.1,players)
		check(view.art.bridge.visible and view.art.little.visible,"Missing return")
		check(view.prompt(players,"Use").contains("Settle") if role else view.prompt(players,"Use").contains("Take"),"Nest prompt")
		game.apply(PackedInt32Array([3,1,3,3,240,0,120,0,1]))
		view.update(.1,game.checkpoint())
		view.request_hint()
		check(not view.art.gate.visible and not view.caption().begins_with("HINT"),"Ending obscured")
		view.free()
	return true
