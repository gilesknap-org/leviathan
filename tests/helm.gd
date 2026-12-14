extends SceneTree

const Helm = preload("res://helm.gd")
const View = preload("res://helm_view.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(message)

func run() -> void:
	footing()
	orders()
	release_locks()
	chart()
	fork_routes()
	for role in 2:
		views(role)
		sail(role)
	print("HELM complete, failures ",failures)
	quit(int(failures != 0))

func footing() -> void:
	var game := Helm.new()
	var entry := Vector2(8,6)
	check(Helm.Body.HEIGHT[1] < Helm.HATCH and Helm.HATCH < Helm.Body.HEIGHT[0],"arch scale")
	check(game.move(entry,Vector2.UP*8,0).y >= 4,"human entered the fine rays")
	check(game.move(entry,Vector2.UP*8,1).y < 0,"robot blocked")
	check(game.move(Vector2(-8,-1),Vector2.RIGHT*16,0).x < -2,"skipped gap")
	for role in 2:
		var p := game.checkpoint()[role]
		for q in [Vector2(p.x,6),Vector2(16*role-8,6),Vector2(16*role-8,-1)]:
			p = game.move(p,q-p,role)
			check(p.distance_to(q) < .001,"blocked walk")
		for n in range(-2,3) if role == 0 else range(1,4):
			var stop := Helm.station(role,n)
			p = game.move(p,stop-p,role)
			check(Helm.trim(p,role) == n and Helm.on_rail(p,role),"inaccessible setting")

func restore(game: Helm) -> Helm:
	var copy := Helm.new()
	copy.apply(game.snapshot())
	check(copy.snapshot() == game.snapshot(),"changed on restore")
	for i in 2:
		check(copy.valid(copy.checkpoint()[i],i),"unsafe checkpoint")
	return copy

func release_locks() -> void:
	for role in 2:
		for value in range(-2,3) if role == 0 else range(1,4):
			var game := Helm.new()
			var p := game.checkpoint()
			p[role] = Helm.station(role,value)
			check(game.interact(role,p),"lock rail")
			if game.suggest()[role] == value:
				continue
			p[role] = game.move(p[role],Vector2.DOWN*7,role)
			check(not Helm.on_rail(p[role],role),"leave rail")
			for frame in 300:
				var a := game.probe(role,p)
				if a.z:
					check(game.interact(role,p),"release from rail")
					break
				p[role] = game.move(p[role],Vector2(a.x,a.y)*4.4/60.,role)
			check(not game.set_mask,"stranded away from locked rail")

func orders() -> void:
	var game := Helm.new()
	var p := game.checkpoint()
	check(not game.interact(0,p) and not game.interact(1,p),"remote use")
	p[0] = Helm.station(0,-2)
	p[1] = Helm.station(1,3)
	check(game.interact(0,p),"cannot set")
	game = restore(game)
	p[0] = Helm.station(0,2)
	for i in 1000:
		game.tick(p)
	check(game.heading == 0 and game.setting(0,p[0]) == -2 and not game.ticks,"solo launch or slipped lock")
	check(game.interact(0,p) and game.set_mask == 0,"cannot release")
	p[0] = Helm.station(0,-2)
	for i in 5:
		check(game.interact(1,p) and game.interact(0,p),"stroke refused")
		check(not game.interact(0,p),"overlapping strokes")
		var before := game.progress()
		game.tick(p)
		check(before == game.progress(),"per-frame save")
		game = restore(game)
		for j in Helm.SOUND-1:
			game.tick(p)
	check(game.missed and game.reach == 0 and game.heading == -Helm.LIMIT,"wrong strokes lost")
	check(game.course(1,1) != game.course(1,3),"trailing edge has no effect")
	check(game.course(1,2) != game.course(2,2),"leading edge has no effect")

# Test every metre of both arrival windows, including the extremes, and
# every heading after a bad turn. Following live advice must never cycle.
func chart() -> void:
	var game := Helm.new()
	var count := 0
	for r in Helm.MARKS.size():
		game.reach = r
		game.stage = game.phase()
		for origin in [0] if r == 0 else Helm.MARKS[r-1]:
			for offset in [0] if r == 0 else range(-4,5):
				game.east = origin+offset
				for angle in range(-Helm.LIMIT,Helm.LIMIT+1):
					count += 1
					game.heading = angle
					var seen := {}
					while not seen.has(game.heading):
						seen[game.heading] = true
						var move := game.suggest()
						game.heading = game.course(move.x,move.y)
						if game.error(game.heading) <= 4:
							break
					check(game.error(game.heading) <= 4,"steering cycle at "+str(game.snapshot()))
	print("Recoverable chart positions checked ",count)

# A course correction can accidentally sail through the nearer light.
# From every possible inlet exit there must be a route to either light
# without first crossing the other one.
func fork_routes() -> void:
	var game := Helm.new()
	game.reach = 2
	game.stage = 1
	var arrivals := 0
	for start in range(6,15):
		for initial in range(-Helm.LIMIT,Helm.LIMIT+1):
			game.east = start
			game.east = game.landing(initial)
			if absi(game.east-26) > Helm.TOLERANCE:
				continue
			arrivals += 1
			var queue := [initial]
			var visited := {}
			var exits := {}
			while not queue.is_empty() and exits.size() < 2:
				game.heading = queue.pop_back()
				if visited.has(game.heading):
					continue
				visited[game.heading] = true
				for pull in range(-2,3):
					for width in range(1,4):
						var angle := game.course(pull,width)
						if game.error(angle) > Helm.TOLERANCE:
							queue.append(angle)
							continue
						var copy := restore(game)
						var p := PackedVector2Array([Helm.station(0,pull),Helm.station(1,width)])
						check(copy.interact(0,p) and copy.interact(1,p),"fork input")
						for i in Helm.STROKE:
							copy.tick(p)
						check(copy.reach == 3 and copy.fork != 0,"fork not saved")
						exits[restore(copy).fork] = true
			check(exits.has(-1) and exits.has(1),"forced route from "+str([game.east,initial]))
	check(arrivals == 31,"fork coverage")
	print("Both channels reachable from ",arrivals," approach states")

func views(role: int) -> void:
	var game := Helm.new()
	var view := View.new()
	root.add_child(view)
	view.build(game,role)
	var p := PackedVector2Array([Helm.station(0,2),Helm.station(1,2)])
	view.update(.1,p)
	check("Use" in view.prompt(p,"Use") and ("Light" if role == 0 else "Drift") in view.prompt(p,"Use"),"private bearing")
	var lines := {}
	for i in 3:
		view.request_hint()
		lines[view.caption()] = true
	check(lines.size() == 3,"repeated hint")
	game.interact(role,p)
	view.update(.1,p)
	check("HINT" not in view.caption() and "Release" in view.prompt(p,"Use"),"stale hint")
	game.interact(1-role,p)
	view.update(.1,p)
	view.request_hint()
	check("HINT" not in view.caption(),"interrupted stroke")
	game.apply(PackedInt32Array([0,0,1,10,4,0,2,0,0,0,0]))
	view.update(.1,p)
	view.request_hint()
	check("What happens" in view.caption(),"new reach revealed the previous hint level")
	game.apply(PackedInt32Array([3,0,7,30,9,0,2,0,0,0,1]))
	p[0] = Helm.ROOST
	game.tick(p)
	check(not game.ticks,"one player started the last turn")
	p[1] = Helm.ROOST
	game.tick(p)
	game = restore(game)
	for i in Helm.ANSWER:
		game.tick(p)
	check(game.victory,"no answer")
	var outward := Vector2.UP.rotated((2*role-1)*Helm.SPLIT)
	var tip := game.move(Helm.ROOST,Vector2.UP*2,role)
	tip = game.move(tip,outward*22,role)
	check(tip.distance_to(Helm.BOW+outward*15.6) < .16,"raised bridge does not match footing")
	check(game.move(tip,-outward*15.6,role).distance_to(Helm.BOW) < .16,"bridge return blocked")
	view.data = game
	view.update(.1,p)
	view.request_hint()
	check("HINT" not in view.caption() and view.prompt(p,"Use").is_empty(),"ending obscured")
	view.free()

func sail(slow: int) -> void:
	var game := Helm.new()
	var p := game.checkpoint()
	var delay := [0,0]
	var resumed := {}
	for i in 220*60:
		var actions := [game.probe(0,p),game.probe(1,p)]
		for role in 2:
			var action: Vector3 = actions[role]
			var speed := 2.2 if role == slow else 4.4
			p[role] = game.move(p[role],Vector2(action.x,action.y)*speed/60.,role)
			check(game.valid(p[role],role),"off deck")
			if action.z and delay[role] <= i:
				check(game.interact(role,p),"probe used outside rail")
				delay[role] = i+24
		game.tick(p)
		if game.ticks == 90 and not resumed.has(game.reach):
			resumed[game.reach] = true
			game = restore(game)
			p = game.checkpoint()
		if game.victory:
			check(resumed.size() == 8,"missed a checkpoint")
			print("Slow role ",slow," home in ",i/60.,"s")
			return
	check(false,"voyage timeout "+str(game.snapshot()))
