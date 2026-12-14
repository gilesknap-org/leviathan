extends SceneTree

const Berth = preload("res://berth.gd")
const View = preload("res://berth_view.gd")
const STEP := 4.4/60.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

# A Godot assertion alone can return success to the test runner.
func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(reason)

func run() -> void:
	clearance()
	for role in 2:
		investigate(role)
		views(role)
		solve(Berth.new(),role,true)
	# Each carriage may be left at any hole. Both investigations can be
	# incomplete, either one finished, or both impressions already taken.
	var aligned := []
	for a in range(-2,3):
		for b in range(-2,3):
			for clues in 4:
				var game := Berth.new()
				game.apply(PackedInt32Array([0,0,a,b,0,clues,0,0]))
				if not clues and game.aligned():
					aligned.append([a,b])
				solve(game,clues%2,false)
	check(aligned == [[-1,-2],[1,2]],"Exactly two departures must fit the wake")
	print("Berth recovery from 100 parked states and both interrupted runs. Failures ",failures)
	quit(1 if failures else 0)

func clearance() -> void:
	for role in 2:
		var game := Berth.new()
		var end := game.move(Vector2(0,8),Vector2(0,-44),role)
		check(game.valid(end,role) and (end.y<0 if role else end.y>=2.2),"Pier clearance")
		var p := game.move(Vector2(7.5,8),Vector2(0,-44),role)
		check(p.y >= -1.6 and p.y < -1.4,"Shut gate")
		var players := game.checkpoint()
		players[1-role] = Vector2(0,Berth.TRACK[role])
		check(not game.interact(1-role,players),"Cannot use partner's rail")
		for i in 360:
			var a := game.probe(role,players)
			players[role] = game.move(players[role],Vector2(a.x,a.y)*STEP,role)
			if a.z:
				game.interact(role,players)
			game.tick(players)
		check(game.stage == 0,"Solo discovery")
		var edge := game.move(players[role],Vector2(0,10),role)
		check(edge.y>9.8,"Back out of the pier")

func walk(game: Berth, players: PackedVector2Array, role: int, target: Vector2) -> void:
	players[role] = game.move(players[role],target-players[role],role)
	check(players[role].distance_to(target)<.01,"Walk to "+str(target))
	game.tick(players)

func slide(game: Berth, players: PackedVector2Array, role: int, dest: int) -> void:
	walk(game,players,role,Vector2(game.slots[role]*Berth.PITCH,Berth.TRACK[role]))
	check(game.interact(role,players),"Take")
	walk(game,players,role,Vector2(dest*Berth.PITCH,Berth.TRACK[role]))
	check(game.interact(role,players),"Park")
	game.tick(players)

func investigate(first: int) -> void:
	var game := Berth.new()
	var players := game.checkpoint()
	var other := 1-first
	for role in 2:
		walk(game,players,role,Vector2(0,Berth.TRACK[role]))
		check(game.interact(role,players),"Independent handles")
	var progress := game.progress()
	for role in [first,other]:
		walk(game,players,role,Vector2(-4.4,Berth.TRACK[role]))
		check(game.progress() == progress and game.held == 3,"Sliding is transient")
		var copy := Berth.new()
		copy.apply(game.snapshot())
		check(copy.snapshot()==game.snapshot(),"Prediction during a slide")
		copy.apply(game.save_state())
		check(not copy.held and copy.slots==game.slots,"Restore parks carriages")
	# Leaving the track parks a carriage, even on the last hole.
	for role in [first,other]:
		walk(game,players,role,Vector2(-4.4,4.6 if role==0 else 2.4))
	check(game.evidence == Berth.SCAR and game.stage == 1,"Raking light before wake")
	for trial in 4:
		slide(game,players,0,-1)
		check(game.stage == 2 and game.aligned(),"Reflection is a plausible departure")
		walk(game,players,first,Vector2(0,Berth.TRACK[first]))
		check(not game.interact(first,players),"Wait for partner at viewing glass")
		walk(game,players,other,Vector2(0,Berth.TRACK[other]))
		check(game.interact(first,players) and game.reflected and game.stage==2,"False replay")
		check(not game.interact(other,players),"Double activation must not skip")
		game.apply(game.save_state())
		check(game.reflected,"Retain failed theory")
		players = game.checkpoint()
		slide(game,players,0,0)
		check(not game.reflected and game.evidence == 3,"Retain both impressions")
	for role in [first,other]:
		slide(game,players,role,role+1)
	for role in 2:
		walk(game,players,role,Vector2(0,Berth.TRACK[role]))
	check(game.interact(first,players) and game.stage == 3,"Both roles can replay")
	for i in 420:
		game.tick(players)
	var replica := Berth.new()
	replica.apply(game.snapshot())
	check(replica.elapsed == 420,"Network replay position")
	game.apply(game.save_state())
	check(game.elapsed == 0 and game.stage==3,"Restart interrupted slide show")
	for i in Berth.REPLAY:
		game.tick(players)
	check(game.valid(Berth.EXIT,first),"Gate open")
	game.apply(game.save_state())
	check(game.elapsed == Berth.REPLAY,"Keep an open gate")
	for role in [first,other]:
		walk(game,players,role,Vector2(0,3))
		walk(game,players,role,Vector2(7.45,3))
		walk(game,players,role,Berth.EXIT)
		check(game.victory == (role==other),"Both must reach the hatch")

func solve(game: Berth, slow: int, reload: bool) -> void:
	var players := game.checkpoint()
	var cooldown := [0,0]
	var stages := 0
	for frame in 3600:
		var before := game.progress()
		var used := false
		for role in 2:
			if role == slow and frame%3==0:
				continue
			var a := game.probe(role,players)
			var p := players[role]
			players[role] = game.move(p,Vector2(a.x,a.y)*STEP,role)
			if not game.valid(players[role],role) or absf(game.height(players[role])-game.height(p))>.03:
				check(false,"Invalid walk")
				return
			if a.z and frame >= cooldown[role]:
				check(game.interact(role,players),"Unreachable action")
				cooldown[role] = frame+24
				used = true
		game.tick(players)
		stages |= 1<<game.stage
		if reload and (before != game.progress() or used):
			var copy := Berth.new()
			copy.apply(game.snapshot())
			check(copy.snapshot()==game.snapshot(),"Snapshot roundtrip")
			# Restart on each settled change. A grabbed handle is transient.
			if not game.held:
				game.apply(game.save_state())
				players = game.checkpoint()
		if game.victory:
			if reload:
				check(stages == 15,"Each stage visited")
				print("Berth slow role ",slow," with reloads finished frame ",frame)
			return
	check(false,"Stalled at "+str(game.snapshot())+" "+str(players))

func views(role: int) -> void:
	var game := Berth.new()
	var players := game.checkpoint()
	var view := View.new()
	root.add_child(view)
	view.build(game,role)
	# Ambient movement must leave the projected story and server clock alone.
	var before := game.snapshot()
	var angle := view.art.iris.rotation.z
	view.update(.5,players)
	check(view.art.iris.rotation.z > angle and game.snapshot() == before,"Ambient motion while parked")
	check(not view.art.shoal[0].visible and view.art.school.visible,"Separate the two schools")
	var hull := view.art.planks.get_aabb()
	check(hull.size.x < Berth.PITCH and hull.size.x > 1.5,"Hull fits one bay")
	check(view.art.cloth.get_aabb().position.y > .4,"Cloth above both sets of studs")
	for tier in 3:
		view.request_hint()
		check(view.caption().begins_with("HINT"),"Hint request")
		if tier < 2:
			check(not view.caption().contains("Stair"),"Early hint")
	walk(game,players,role,Vector2(0,Berth.TRACK[role]))
	check(view.prompt(players,"Grip").contains("Grip"),"Remapped key")
	check(game.interact(role,players),"Take for feedback")
	view.update(.1,players)
	check(not view.caption().begins_with("HINT"),"Drop stale hint")
	view.request_hint()
	check(view.caption().contains("slide"),"Live third hint")
	game.apply(PackedInt32Array([2,0,1,2,0,3,0,0]))
	players = PackedVector2Array([Vector2(0,3),Vector2(0,.6)])
	view.update(.1,players)
	check(view.art.eyes.visible and view.art.scar.visible and view.art.copies.visible,"Visible evidence")
	check(view.prompt(players,"A").contains("Replay"),"Shared replay")
	check(game.interact(role,players),"Begin slide show")
	view.update(.1,players)
	view.request_hint()
	check(view.caption().begins_with("IRI"),"Protected story")
	for frame in Berth.REPLAY:
		game.tick(players)
		if frame == 419:
			view.update(0.,players)
			check(view.art.shoal[0].visible and not view.art.marks[role].visible,"Resume projected scene")
			check(view.art.sails[role].is_visible_in_tree() and not view.art.landing.visible,"Midpoint on both decks")
			var x := view.art.sails[role].position.x
			view.update(.25,players)
			check(view.art.sails[role].position.x == x and view.art.replay_ticks == 420.,"Hold on missing packet")
	view.update(.1,players)
	check(view.art.gate.position.y>3 and view.art.landing.visible,"Landing after replay")
	check(view.art.sails[role].is_visible_in_tree(),"Visible from both decks")
	view.free()
