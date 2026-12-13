extends SceneTree

const Sea = preload("res://horizon.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var state := Sea.new()
	var saves: Array = []
	var world := preload("res://horizon_view.gd").new()
	root.add_child(world)
	world.build(state,0)
	if not finish(state,world,saves):
		quit(1)
		return
	for data in saves:
		var new_state := Sea.new()
		new_state.apply(data)
		if new_state.snapshot()!=data or not finish(new_state):
			quit(1)
			return
	state = Sea.new()
	state.stage = 2
	var pair := state.checkpoint()
	state.health[0] = 0
	pair[1] = pair[0]
	assert(state.interact(1,pair) and state.health[0] == 4)
	state.health.fill(0)
	for i in 170:
		state.tick(pair)
	assert(state.retries==1 and state.health[1]==5)
	print("Finale complete. Restored ",saves.size()," checkpoints.")
	quit()

func finish(state: Sea, world: Node = null, saves := []) -> bool:
	var players := state.checkpoint()
	var ready := [0,0]
	var last: Array = []
	for frame in 11000:
		for role in 2:
			var action := state.probe(role,players)
			players[role] = state.move(players[role],Vector2(action.x,action.y)*4.4/60,role)
			if action.z and frame>=ready[role]:
				state.interact(role,players)
				ready[role] = frame+24
		state.tick(players)
		if world and frame%10==0:
			world.update(.16,players)
			world.prompt(players,"A")
			world.request_hint()
			world.caption()
			var current := [state.stage,state.pair,state.shield,state.song]
			if current!=last:
				saves.append(state.save_state())
				last = current
		if state.victory:
			return true
	printerr("Stuck ",state.snapshot(),players)
	return false
