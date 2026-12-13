extends SceneTree

const Ear = preload("res://cochlea.gd")
const View = preload("res://cochlea_view.gd")

var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok and not failed:
		failed = true
		printerr("COCHLEA FAILED ",what)

func solve(game: Ear, players: PackedVector2Array, slow := -1) -> void:
	var ready := [0,0]
	for frame in 13200:
		if game.victory:
			return
		var actions := [game.probe(0,players),game.probe(1,players)]
		for role in 2:
			var a: Vector3 = actions[role]
			var speed := 2.2 if slow==role else 4.4
			players[role] = game.move(players[role],Vector2(a.x,a.y).limit_length()*speed/60,role)
			check(game.valid(players[role],role),"left path")
			if a.z>0 and frame>=ready[role]:
				game.interact(role,players)
				ready[role] = frame+24
		game.tick(players)
	check(false,"stuck %s %s" % [game.snapshot(),players])

func resume(game: Ear) -> void:
	var copy := Ear.new()
	copy.apply(game.snapshot())
	check(copy.snapshot()==game.snapshot(),"snapshot round trip")
	var start := copy.checkpoint()
	for r in 2:
		check(copy.valid(start[r],r),"bad checkpoint")
	solve(copy,start)

func recovery() -> void:
	var game := Ear.new()
	resume(game)
	for role in 2:
		var fresh := Ear.new()
		solve(fresh,fresh.checkpoint(),role)
	# Restore every pairing of parked and unset tools, including wrong
	# acoustic spaces and the two complete but misleading soundings.
	for felt in range(-2,3):
		for x in range(-1,3):
			for z in range(-1,3):
				var stage := int(felt>=-1)
				if (not stage and Vector2i(x,z)==Ear.ECHO) or (felt==Ear.ECHO.x and Vector2i(x,z)==Ear.TAPE):
					continue
				game.apply(PackedInt32Array([stage,0,x,z,maxi(felt,-1)]))
				resume(game)
	game.apply(PackedInt32Array([1,1,99,-55,8]))
	check(game.pins==PackedInt32Array([-1,-1]) and game.felt==-1 and not game.victory,"malformed reload")
	for stage in [2,3]:
		game.stage = stage
		game.apply(game.snapshot())
		resume(game)
		solve(game,PackedVector2Array([Ear.stop(0,0),Ear.stop(2,0)]))
		resume(game)

func investigation() -> void:
	var game := Ear.new()
	var players := game.checkpoint()
	check(not game.valid(Ear.FOLD,0) and not game.valid(Ear.stop(2,0),1),"early entry")
	for i in 3:
		check(game.valid(Ear.stop(1,i),1) and not game.valid(Ear.stop(1,i),0),"low tunnel")
	players[0] = Ear.rail(0,11)
	var end := game.move(players[0],Vector2(2,-25),0)
	check(end.y>=10.4,"human passed low arch")
	check(game.move(Ear.stop(1,0),Vector2(0,-10),1).y>=-9.2,"walked through closed gate")
	players[1] = Ear.stop(0,1)
	check(not game.interact(1,players),"robot reached horn")
	players[0] = Ear.stop(0,0)
	players[1] = Ear.stop(1,2)
	for i in 9:
		check(game.interact(1,players),"adjust ripple")
	check(game.interact(0,players) and game.stage==0,"wrong crossing")
	var prior := game.snapshot()
	for i in 300:
		game.tick(players)
	check(prior==game.snapshot(),"timeout on misses")
	players[1] = Ear.stop(1,1)
	check(game.interact(1,players) and game.stage==1,"empty fold")
	check(not game.valid(Ear.stop(2,1),0),"human bypass")
	for i in [1,2,2,1,0]:
		players[1] = Ear.stop(2,i)
		check(game.interact(1,players),"move felt")
		for role in 2:
			check((game.count_at(role,Ear.ECHO[role])==0)==(game.felt==0),"echo shutter")
			check((game.count_at(role,Ear.BIRD[role])==0)==(game.felt==1),"bird shutter")
			check((game.count_at(role,Ear.TAPE[role])==0)==(game.felt==2),"tape shutter")
		players[0] = Ear.stop(0,2)
		players[1] = Ear.stop(1,0)
		check(game.interact(0,players) and game.interact(1,players),"new bearings")
		check(game.stage==(2 if i==0 else 1),"false solution")
	players[1] = Ear.FOLD
	game.tick(players)
	check(game.stage==2 and not game.valid(Ear.EXIT,0),"partner missing")
	players[0] = Ear.FOLD+Vector2.DOWN
	game.tick(players)
	check(game.stage==3,"reunion")
	players[0] = Ear.EXIT
	game.tick(players)
	check(not game.victory,"left alone")
	players[1] = Ear.EXIT
	game.tick(players)
	check(game.victory and not game.interact(1,players),"finish")

func presentation(role: int) -> void:
	var game := Ear.new()
	var view := View.new()
	root.add_child(view)
	view.build(game,role)
	var players := game.checkpoint()
	for r in 2:
		players[r] = Ear.stop(r,Ear.ECHO[r])
	view.update(.1,players)
	check(view.prompt(players,"A").contains("Three heavy knocks") and view.prompt(players,"A").contains("[ A ]"),"initial bearing")
	for i in 3:
		view.request_hint()
		check(view.caption().begins_with("HINT"),"on demand")
	game.interact(role,players)
	view.update(.1,players)
	check(not view.caption().begins_with("HINT"),"stale hint")
	game.interact(1-role,players)
	view.update(.1,players)
	check(view.art.empty.visible and not view.art.door.visible,"reflection")
	players[1] = Ear.stop(2,0)
	view.update(7.,players)
	if role:
		check(view.caption().contains("two nicks") and view.prompt(players,"X").contains("felt"),"spool evidence")
	game.interact(1,players)
	view.update(1.,players)
	check(view.emitters[3].volume_db < -60 and view.emitters[2].volume_db > -15,"muffled echo")
	for i in 3:
		var reading := 0 if i==Ear.ECHO[role] else (2 if i==Ear.TAPE[role] else 1)
		players[role] = Ear.stop(role,i)
		view.update(.1,players)
		check(view.prompt(players,"Use").contains(view.READINGS[reading]),"caption")
		for j in 3:
			check(view.art.glints[9*role+i*3+j].visible==(j<reading),"muted signal")
			check(not view.art.glints[9*(1-role)+i*3+j].visible,"private view")
	for r in 2:
		players[r] = Ear.stop(r,Ear.TAPE[r])
		game.interact(r,players)
	view.update(1.,players)
	check(view.art.bridge.visible and not view.art.path.visible,"new route")
	view.request_hint()
	players.fill(Ear.FOLD)
	game.tick(players)
	view.update(1.,players)
	check(view.art.path.visible and view.caption().begins_with("IRI"),"recording")
	view.update(6.,players)
	check(view.caption().contains("little voice"),"answer")
	players.fill(Ear.EXIT)
	game.tick(players)
	view.update(.1,players)
	view.request_hint()
	check(not view.caption().begins_with("HINT") and view.prompt(players,"A").is_empty(),"ending")
	view.free()

func run() -> void:
	investigation()
	recovery()
	for role in 2:
		presentation(role)
	await process_frame
	if not failed:
		print("COCHLEA PASSED")
	quit(int(failed))
