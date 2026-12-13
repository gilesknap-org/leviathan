extends SceneTree

const Loom = preload("res://loom.gd")

const View = preload("res://loom_view.gd")

func _initialize() -> void:
	call_deferred("check_chapter")

func check_chapter() -> void:
	controls()
	run(0)
	run(1)
	for flight in range(2,7):
		run(1,flight)
	quit()

func run(reload_mode: int, legacy := -1) -> void:
	var data := Loom.new()
	if legacy >= 0:
		data.apply(PackedInt32Array([legacy>>1,legacy,0,0,3,0,4,4]))
		assert(data.flights == 6 and data.records == 3)
	var players := data.checkpoint()
	var view := View.new()
	root.add_child(view)
	view.build(data,reload_mode)
	print("Constructed ",view.get_child_count()," roots for role ",reload_mode)
	assert(view.bridges.size() == data.flights*6 and not view.spinners.is_empty())
	var cooldown := [0,0]
	var seen := 0
	for frame in 24000:
		var old := data.snapshot()
		for role in 2:
			if role == 1 and frame % 5 == 0:
				continue
			var input := data.probe(role,players)
			players[role] = data.move(players[role],Vector2(input.x,input.y)*4.4/60,role)
			assert(data.valid(players[role],role))
			if input.z > 0 and frame >= cooldown[role]:
				assert(data.interact(role,players))
				cooldown[role] = frame+24
		data.tick(players)
		if frame%60 == 0 or old != data.snapshot():
			view.update(1.0,players)
			assert(not view.prompt(players,"Use").is_empty())
			view.request_hint()
			assert(not view.caption().is_empty())
		if data.victory:
			view.free()
			assert(data.stage == 3 and data.flight == data.flights)
			assert(legacy >= 0 or seen == 9)
			print("Loom complete in ",frame," ticks, reload mode ",reload_mode)
			return
		seen |= 1<<data.stage
		if reload_mode and old != data.snapshot():
			var saved := data.snapshot()
			assert(saved.size()*4 < 300)
			data = Loom.new()
			data.apply(saved)
			view.data = data
			assert(saved == data.snapshot())
			players = data.checkpoint()
	push_error("Loom stalled: ",data.snapshot(),players)
	quit(1)

func controls() -> void:
	var data := Loom.new()
	var players := data.checkpoint()
	data.flights = 6
	for f in 6:
		data.flight = f
		data.stage = f>>1
		var patterns := {}
		for state in 64:
			data.pressed = state
			patterns[data.tuning(f)] = true
			assert((data.tuning(f)==63) == data.locked())
			if state & 7 == 0 or state & 56 == 0:
				assert(not data.locked())
		assert(patterns.size() == 64)
		data.pressed = 0
		for role in 2:
			players[role] = data.recorder(f,role)
			assert(data.interact(role,players) == (role == 0))
			for i in 3:
				players[role] = data.console(f,role,i)
				assert(data.interact(role,players))
				assert(data.interact(role,players))
				assert(data.pressed == 0)
			var p := Vector2(data.track(f,role,0),-f*Loom.RUN)
			assert(data.move(p,Vector2(0,-9),role).y > p.y-4)
			assert(absf(data.move(p,Vector2(50 if role==0 else -50,0),role).x)>1.0)
	assert(data.records == 63)
