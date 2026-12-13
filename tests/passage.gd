extends SceneTree

const Passage = preload("res://passage.gd")
const Echoes = preload("res://echoes.gd")
var failed := false
var game: Passage
var players: PackedVector2Array

func check(condition: bool, reason: String) -> void:
	if not condition:
		failed = true
		push_error(reason)

# Use the movement constraints at two different walking speeds. Each waypoint
# has a deadline so a blocked entrance or a stranded player fails this test.
func walk(a: Vector2, b: Vector2) -> void:
	for frame in 900:
		for i in 2:
			var motion := (a if i==0 else b) - players[i]
			players[i] = game.move(players[i],motion.limit_length(.073 if i == 0 else .042),i)
		game.tick(players)
		if players[0].distance_to(a)<.01 and players[1].distance_to(b)<.01:
			return
	check(false,"Blocked at %s en route to %s / %s" % [players,a,b])

func resume_from(data: PackedInt32Array) -> void:
	game = Passage.new()
	game.apply(data)
	players = game.checkpoint()
	check(game.snapshot().size()==13 and game.snapshot().slice(0,data.size())==data,"Checkpoint changed")
	if game.stage == 0:
		for i in 2:
			for j in range(game.counts[i],4):
				var targets := players.duplicate()
				targets[i] = game.key_position(i,game.KEYS[i][j])+Vector2(1-2*i,0)
				walk(targets[0],targets[1])
				check(game.interact(i,players),"Key unreachable")
		walk(Vector2(-1.5,-10),Vector2(1.5,-10))
	if game.stage == 1:
		walk(game.LIFTS[0],game.LIFTS[1])
		check(game.lifted,"Lift did not latch")
		walk(Vector2(-1.5,-26),Vector2(1.5,-26))
		for j in range(game.opened,4):
			var targets := players.duplicate()
			targets[j%2] = game.PLATES[j]
			walk(targets[0],targets[1])
			check(game.opened==j+1,"Crossing failed")
		walk(Vector2(-1.5,-44),Vector2(1.5,-44))
	if game.stage == 2:
		walk(Vector2(-1.5,-58),Vector2(1.5,-58))
		for j in range(game.defeated,4):
			var nest: Vector2 = game.NESTS[j]
			walk(nest-Vector2.RIGHT,nest+Vector2.RIGHT)
			var marker := game.attacker()
			check(game.interact(marker,players) and game.marked,"Mark failed")
			check(not game.interact(marker,players),"Solo dislodge")
			check(game.interact(1-marker,players) and game.defeated==j+1,"Lost a dislodge")
		walk(Vector2(-1.5,-76),Vector2(1.5,-76))
	walk(Vector2(-1.5,-85),Vector2(1.5,-82))
	check(not game.victory,"One walker crossed alone")
	walk(players[0],Vector2(1.5,-85))
	check(game.victory,"No way out from %s" % data)

func signals(role: int) -> void:
	var state := Passage.new()
	var view := Echoes.new()
	var pos := state.checkpoint()
	var other := 1-role
	state.counts[other] = 2
	view.build(state,role)
	view.update(1.,pos)
	var art := view.mechanism
	check(not art.sparks[other].visible and art.markers[1].visible,"Replayed saved input")
	for key in [state.KEYS[other][0],state.KEYS[other][2]]:
		pos[other] = state.key_position(other,key)
		state.interact(other,pos)
		view.update(.1,pos)
		check(art.sparks[other].visible==(state.counts[other]>0),"Stale glint on reset")
		view.update(1.,pos)
		check(not art.markers[1].visible and not art.sparks[other].visible,"Ghost note")
		check(art.markers[0].visible==(state.counts[other]==1),"Lost first note on reset")
	state.apply(PackedInt32Array([1,4,4,0,0,0,4,4,0,0,0,0,0]))
	pos = state.checkpoint()
	pos[0] = Vector2.ZERO
	pos[other] = state.LIFTS[other]
	view.update(1.,pos)
	check(absf(art.wedges[other].position.x)<1. and is_equal_approx(art.canopy.position.y,state.CLEARANCE),"False lift")
	pos[role] = state.LIFTS[role]
	state.tick(pos)
	view.update(1.,pos)
	check(art.canopy.position.y>state.Body.HEIGHT[0],"Blocked view after lift")
	for i in 4:
		pos[i%2] = state.PLATES[i]
		state.tick(pos)
		view.update(1.,pos)
		check(art.bars[i].position.y<0 and not view.runes[i].visible,"Stale gate")
		view.request_hint()
		check(not view.caption().is_empty(),"Missing guidance")
	view.free()

func exercise() -> void:
	game = Passage.new()
	players = game.checkpoint()
	var view := Echoes.new()
	view.build(game,0)
	view.update(.1,players)
	for i in 3:
		view.request_hint()
	check(view.caption().contains("Tide"),"No live clue")
	for attempt in 8:
		for key in [2,0,2]:
			players[0] = game.key_position(0,key)
			game.interact(0,players)
			view.update(.1,players)
		check(game.counts[0]==1 and not view.caption().contains("HINT"),"Wrong prefix recovery")
	game.apply(PackedInt32Array([2,4,4,4,0,0,4,4,0,0,0,0,1]))
	players.fill(game.NESTS[0])
	for frame in 7200:
		game.tick(players)
	check(game.countdown==0 and game.epoch==0,"Idle pair attacked before first mark")
	for i in 2:
		players.fill(game.NESTS[i])
		check(game.interact(i,players),"No mark")
		game.countdown = 1
		view.update(.1,players)
		check(view.burst.visible,"Missing exposed pulse")
		players[i] = Vector2(0,-65)
		for frame in 3600:
			game.tick(players)
		view.update(.1,players)
		check(game.marked and game.health[1-i]==4 and not view.burst.visible,"Shelter failed")
		check(game.countdown==game.PULSE and game.save_state()[4]==i,"Lost safe retry")
		players[i] = game.NESTS[i]
		game.health[i] = 0
		check(game.interact(1-i,players) and game.health[i]>0 and game.marked,"Revive lost mark")
		check(game.interact(1-i,players),"Could not finish after rescue")
		view.update(1.,players)
		check(view.mechanism.flowers[i].visible,"Wound failed to bloom")
	view.free()

func _initialize() -> void:
	for role in 2:
		signals(role)
	exercise()
	var runs := 0
	for size in [12,13]:
		for a in 5:
			for b in 5:
				if a+b < 8:
					resume_from(PackedInt32Array([0,a,b,0,0,0,4,4,0,0,0,0,0]).slice(0,size))
					runs += 1
		for n in range(-1,4):
			resume_from(PackedInt32Array([1,4,4,maxi(0,n),0,0,4,4,0,0,0,0,int(n>=0)]).slice(0,size))
			runs += 1
		for n in 5:
			resume_from(PackedInt32Array([3 if n==4 else 2,4,4,4,n,0,4,4,0,0,0,0,1]).slice(0,size))
			runs += 1
	if not failed:
		print("Passage completed from ",runs," current and legacy checkpoints")
	quit(1 if failed else 0)
