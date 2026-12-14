extends SceneTree

const Wake = preload("res://wake.gd")
const View = preload("res://wake_view.gd")
const STEP := 4.4/60.
var failures := 0
var checkpoints := {}
var w: Wake
var players: PackedVector2Array

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			printerr(reason," ",w.snapshot()," ",players)

func start(stage: int) -> void:
	w = Wake.new()
	w.stage = stage
	players = w.checkpoint()

func save() -> void:
	var wire := w.snapshot()
	var copy := Wake.new()
	copy.apply(wire)
	check(copy.snapshot() == wire,"Snapshot round trip")
	var disk := w.save_state()
	check(w.snapshot() == wire,"Saving changed live state")
	copy.apply(disk)
	check(copy.snapshot() == disk and not copy.run and not copy.flooded,"Unsafe checkpoint")
	for role in 2:
		check(copy.valid(copy.checkpoint()[role],role),"Invalid resume point")
	checkpoints[disk] = true

func walk(role: int, point: Vector2) -> void:
	var dest := w.side(w.stage,point) if w.stage < Wake.PROW else point
	for frame in 800:
		var delta := dest-players[role]
		if delta.length() < .01:
			break
		var old := players[role]
		players[role] = w.move(old,delta.limit_length(STEP),role)
		if players[role] == old:
			break
		w.tick(players)
	check(players[role].distance_to(dest) < .02,"Blocked en route to "+str(dest))

func use(role: int) -> void:
	check(w.interact(role,players),"Could not use as "+str(role))
	save()

func path(role: int, from: int, to: int) -> void:
	for i in range(from,to+signi(to-from),signi(to-from)):
		if i == Wake.FORK or absf(players[role].x) == 16.:
			walk(role,Vector2(absf(players[role].x),-4))
		if i in [Wake.INNER,Wake.OUTER] and players[role].y > -5:
			walk(role,Vector2(Wake.NODES[i].x,-4))
		walk(role,Wake.NODES[i])
		if not w.parked and w.first >= 0:
			check(w.last == i,"Missed or skipped trail node")
			save()

func route(wing: int, lane: int, bed: int) -> void:
	start(wing)
	var operator := 1-wing
	walk(operator,Vector2(25,3))
	if wing == Wake.DUSK:
		walk(operator,Wake.PIVOT)
		use(operator)
		check(w.hauling and not w.ready(),"Baffle fitted early")
	walk(operator,Wake.BEDS[bed])
	use(operator)
	walk(operator,Vector2(25,3))
	check(not w.ready(),"Solo operator")
	walk(wing,Vector2(16,3))
	walk(wing,Wake.NODES[Wake.FORK])
	if wing == Wake.DUSK:
		path(wing,Wake.FORK,4-lane)
	use(wing)
	var start_node := Wake.FORK if wing == Wake.DAWN else 4-lane
	path(wing,start_node,lane)
	path(wing,lane,lane+signi(start_node-lane))
	path(wing,lane+signi(start_node-lane),lane)
	use(wing)
	check(w.ready() and not w.interact(operator,players),"Released outside shelter")
	path(wing,lane,Wake.FORK)
	walk(wing,Vector2(16,3))

func release(role: int, success: bool) -> void:
	var before := w.stage
	check(w.fits() == success,"Preview disagrees")
	use(role)
	check(not w.interact(1-role,players),"Double release")
	for frame in Wake.RUN-1:
		w.tick(players)
	check(w.stage == before and w.run == 1,"Premature breach")
	save()
	w.tick(players)
	check(w.stage == before+int(success),"Wrong impact")
	check(w.health == PackedInt32Array([5,5]),"Lost health")
	save()
	var idle := w.snapshot()
	for frame in 600:
		w.tick(players)
	check(w.snapshot() == idle,"Repeated without release")

func breaks() -> void:
	for wing in 2:
		for lane in [Wake.SHELL,Wake.POOL]:
			for bed in 2:
				route(wing,lane,bed)
				var hit: bool = lane == 4*bed and (wing == 0 or lane == Wake.POOL)
				release(wing,hit)
				if not hit:
					check(w.flooded and w.parked,"Missing evidence")
					release(1-wing,false)
					check(not w.valid(w.side(wing,Vector2(16,-11)),wing),"Flooded shortcut accessible")
	# Changing both choices cancels out. Keep the second path and move just
	# the diverter. Both corrections can be made with the shortcut flooded.
	route(0,0,1)
	release(0,false)
	walk(0,Wake.NODES[2])
	path(0,2,0)
	use(0)
	path(0,0,4)
	use(0)
	path(0,4,2)
	walk(0,Vector2(16,3))
	walk(1,Wake.BEDS[0])
	use(1)
	walk(1,Vector2(25,3))
	release(1,false)
	walk(1,Wake.BEDS[1])
	use(1)
	walk(1,Vector2(25,3))
	release(1,true)
	route(0,4,0)
	use(0)
	# Even if an occupant is present at impact, never remove their footing.
	players[0] = Vector2(16,-11)
	for frame in Wake.RUN:
		w.tick(players)
	check(not w.flooded and w.valid(players[0],0),"Flood underfoot")

func mark(role: int, site: int) -> void:
	var point := w.footprint(role,site)
	walk(role,Vector2(point.x,-14))
	walk(role,point)
	use(role)
	check(w.prints[role] == site,"Unexpected footprint")
	check(not w.interact(1-role,players),"Moved partner footprint")
	walk(role,Vector2(point.x,-14))

func hinges() -> void:
	# Each of the four left sockets has a different partner. Read independently
	# of aim() so a broken hint can't certify its own solution.
	var mates := [2,0,3,1]
	for left in 4:
		for right in 4:
			start(Wake.PROW)
			mark(0,left)
			check(not w.ready() and w.aim(1) == mates[left],"Solo print or wrong reply")
			mark(1,right)
			release(right%2,right == mates[left])
			if w.stage == Wake.PROW:
				release(0,false)
				for i in 2:
					if w.prints[i] != w.aim(i):
						mark(i,w.aim(i))
				release(1,true)
	# Pre-change save, one missed release. Changing only the left rail
	# moves the right target but preserves both reach and the right print.
	start(Wake.PROW)
	var legacy := PackedInt32Array([2,0,-1,-1,0,-1,0,0,1,1,0,0,0,0,0])
	w.apply(legacy)
	check(w.snapshot() == legacy,"Legacy prow")
	save()
	var prior := w.aim(1)
	mark(0,1)
	check(prior != w.aim(1) and w.prints[1] == 1,"No cross-coupling")

func previews() -> void:
	# The drawn route ends where the authoritative impact lands, including
	# after backtracking, a missed release, or a disk restart.
	start(0)
	var view := View.new()
	root.add_child(view)
	view.build(w,1)
	for data: PackedInt32Array in checkpoints:
		if data[0] == Wake.HOME:
			continue
		w.apply(data)
		players = w.checkpoint()
		view.update(.1,players)
		for level in 3:
			view.request_hint()
			check(not view.caption().is_empty(),"No live suggestion")
		if w.ready():
			if w.stage < Wake.PROW:
				var path := view.art.route(w)
				var dest := w.side(w.stage,Wake.NODES[w.outlet()])
				check(Vector2(path[-1].x,path[-1].z) == dest,"Preview went to the wrong drain")
				if w.stage == Wake.DUSK:
					check(Vector2(path[0].x,path[0].z) == w.side(w.stage,Wake.NODES[w.last]),"Whistle played forwards")
			check(w.interact(0,players),"Prepared release did not re-arm")
			var before := w.progress()
			for frame in Wake.RUN:
				w.tick(players)
				if frame % 30 == 0:
					view.update(.5,players)
					check(before == w.progress(),"Playback dirtied the checkpoint")
			check(before != w.progress(),"Lost the impact on disk")
			view.update(.5,players)
	view.free()

func views() -> void:
	for role in 2:
		start(0)
		var view := View.new()
		root.add_child(view)
		view.build(w,role)
		for i in 3:
			view.request_hint()
			check(not view.caption().is_empty(),"Missing hint")
		var hint := view.caption()
		players[0] = Wake.NODES[2]
		check(view.prompt(players,"MyKey").contains("MyKey") == (role == 0),"Incorrect binding or role")
		use(0)
		view.update(.1,players)
		check(view.caption() != hint,"Stale hint")
		for stage in [1,2,3]:
			w.stage = stage
			w.first = -1
			w.last = -1
			players = w.checkpoint()
			view.update(.1,players)
			view.request_hint()
			if stage == Wake.PROW:
				check(view.caption() == view.OBSERVE[stage],"Prow hint skipped observation")
				view.request_hint()
				check(view.caption() == view.LINK[stage],"Prow hint skipped relationship")
				w.prints[1-role] = Wake.INSIDE
				view.update(.1,players)
				view.request_hint()
				var near_word := "near" if role else "far"
				check(view.caption().contains(near_word) and view.caption().contains("socket"),"Prow hint missed hinge")
				check(view.prompt(players,"Pad").contains(near_word),"Missing private hinge")
				check(view.art.hinge_pin.position.z == w.footprint(role,w.aim(role)).y,"Pin disagrees with hinge")
				w.prints[1-role] = Wake.OUTSIDE
				view.update(.1,players)
				check(not view.caption().contains("socket"),"Stale socket hint")
				view.request_hint()
				check(view.caption().contains("far" if role else "near"),"Rail change did not revise hint")
				players[role] = w.footprint(role,w.aim(role))
				check(view.prompt(players,"Pad").contains("Pad"),"Prow lost custom control")
		use(role)
		check(not w.interact(role,players),"One person sang twice")
		for frame in 1000:
			w.tick(players)
		check(not w.home,"Started too early")
		view.update(.1,players)
		view.request_hint()
		use(1-role)
		var lines := {}
		for frame in 2100:
			w.tick(players)
			if frame%330 == 0:
				view.update(5.5,players)
				view.request_hint()
				lines[view.caption()] = true
		view.update(.1,players)
		check(lines.size() == 7 and lines.has("Listen.") and lines.has(""),"Closing lines hidden")
		check(w.victory and view.prompt(players,"Q").ends_with("who found the way together."),"Missing dedication")
		save()
		view.free()

func shared_history() -> void:
	for mark in [0,1,2]:
		for role in 2:
			start(Wake.HOME)
			w.keepsake = mark
			w.voices = 3
			w.song = 6
			w.home = 1730
			var view := View.new()
			root.add_child(view)
			view.build(w,role)
			if mark:
				check(view.visitor != null and view.visitor.visible,"Missing return on rejoin")
				check(view.visitor.design == mark,"Wrong design on rejoin")
				check(view.caption().contains(["","moon","star"][mark]),"Wrong shared memory")
				w.home = 2050
				view.update(.2,players)
				check(not view.caption().is_empty(),"Reply missing")
			else:
				check(not view.visitor and view.caption().begins_with("IRI"),"Invented a past for an old save")
			view.free()

func finish(data: PackedInt32Array) -> int:
	w = Wake.new()
	w.apply(data)
	players = w.checkpoint()
	var next := [0,0]
	for frame in 13200:
		if w.victory:
			return frame
		for role in 2:
			var a := w.probe(role,players)
			players[role] = w.move(players[role],Vector2(a.x,a.y)*STEP,role)
			if a.z and frame >= next[role]:
				w.interact(role,players)
				next[role] = frame+24
		w.tick(players)
	check(false,"Stuck after loading "+str(data))
	return 13200

func run() -> void:
	start(0)
	save()
	for index in [0,2,3,5,7,8,11,14]:
		var corrupt := w.snapshot()
		corrupt[index] = 5000
		w.apply(corrupt)
		check(w.snapshot() != corrupt,"Invalid route data accepted")
	for wing in 2:
		w.stage = wing
		var x := 25. if wing == 0 else -16.
		var entry := Vector2(x,3)
		check(w.move(entry,Vector2.UP*7,0).y > 0 and w.move(entry,Vector2.UP*7,1).y < -3,"Low arch")
		check(not w.valid(Vector2(2,-26),wing),"Premature crossing")
		for role in 2:
			start(wing)
			for frame in 1500:
				var a := w.probe(role,players)
				players[role] = w.move(players[role],Vector2(a.x,a.y)*STEP,role)
				if a.z:
					w.interact(role,players)
				w.tick(players)
			check(w.stage == wing and not w.ready(),"Solo breach")
	breaks()
	hinges()
	previews()
	views()
	shared_history()
	var worst := 0
	for data: PackedInt32Array in checkpoints:
		worst = maxi(worst,finish(data))
		if failures >= 8:
			break
	print("Wake: ",checkpoints.size()," checkpoints, longest route ",worst," frames, ",failures," failures")
	quit(int(failures != 0))
