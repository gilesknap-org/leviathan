extends SceneTree

const Tide = preload("res://tide.gd")
const View = preload("res://tide_view.gd")
var failed := false

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var state := Tide.new()
	var players := state.checkpoint()
	for r in 2:
		players[r] = Tide.TOOLS[1-r]
		check(not state.interact(r,players),"A diver took the wrong tool")
		players[r] = Tide.TOOLS[r]
		check(state.interact(r,players),"Cannot collect tool")
	players.fill(Tide.PORTS[0][0])
	check(not state.interact(1,players),"Repair started out of sequence")
	check(state.interact(0,players) and not state.interact(0,players),"Solo repair")
	check(state.interact(1,players) and state.stage == 1,"First seal")
	players[0] = state.pump()
	state.tick(players)
	check(not state.running,"Started without both players")
	players[1] = state.pump()
	for frame in 950:
		state.tick(players)
	check(state.count() == 4 and state.water > 0,"Pressure pulse")
	check(state.interact(1,players) and not state.interact(1,players),"Solo pump")
	check(state.interact(0,players) and state.water == 0 and not state.interact(1,players),"Pump or cooldown")
	players.fill(Tide.PORTS[1][0])
	state.interact(0,players)
	state.interact(1,players)
	players.fill(Tide.PORTS[1][1])
	state.interact(1,players)
	var saved := state.save_state()
	check(state.running and state.cooldown > 0,"Saving changed live state")
	for frame in 7000:
		state.tick(players)
	check(state.retries == 1 and players == state.checkpoint(),"Flood recovery")
	check(state.primed == 3 and state.sealed == 1 and state.equipment == 3,"Lost repairs")
	var restored := Tide.new()
	restored.apply(saved)
	check(not restored.running and restored.water == 0 and restored.primed == 3 and restored.sealed == 1,"Reload")
	# A log cannot be skipped by sprinting to the barrier or playing both at once.
	var final := Tide.new()
	final.stage = 3
	players.fill(Vector2(0,-171))
	final.tick(players)
	check(not final.victory,"Skipped logs")
	players = PackedVector2Array(Tide.RECORDS)
	check(final.interact(0,players) and not final.interact(1,players),"Overlapping logs")
	for frame in 480:
		final.tick(players)
	check(final.interact(1,players),"Return signal")
	players[0] = Vector2(0,-171)
	for frame in 480:
		final.tick(players)
	check(not final.victory,"Left partner behind")
	players[1] = Vector2(1,-171)
	final.tick(players)
	check(final.victory,"Barrier entrance")
	_route(restored,1)
	_route(Tide.new(),0)
	if not failed:
		print("Tide construction, shared repairs, flood recovery and probes passed")
	quit(int(failed))

func _route(state: Tide, role: int) -> void:
	var view := View.new()
	root.add_child(view)
	view.build(state,role)
	var players := state.checkpoint()
	var ready := [0,0]
	var copy := Tide.new()
	var stages := 0
	for frame in 14000:
		for r in 2:
			var action := state.probe(r,players)
			var direction := Vector2(action.x,action.y)
			players[r] = state.move(players[r],direction*4.4/60,r)
			if action.z > 0 and frame >= ready[r]:
				state.interact(r,players)
				ready[r] = frame+24
		state.tick(players)
		if frame%12 == 0:
			copy.apply(state.snapshot())
			check(copy.snapshot() == state.snapshot() and state.snapshot().size()*4 < 300,"Round trip")
			view.update(.2,players)
			check(not view.prompt(players,"A").is_empty(),"No prompt")
			if not (stages & (1<<state.stage)):
				stages |= 1<<state.stage
				view.request_hint()
				check(not view.caption().is_empty(),"No hint")
		if state.victory:
			print("Tide route ",role," in ",frame," frames")
			break
	check(state.victory and state.stage == 3 and state.records == 2 and state.retries == 0,"Probe route stalled: "+str(state.snapshot()))
	view.free()
