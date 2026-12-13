extends SceneTree

const Passage = preload("res://passage.gd")
var failed := false

func check(condition: bool, reason: String) -> void:
	if not condition:
		failed = true
		push_error(reason)

func _initialize() -> void:
	var p := Passage.new()
	var players := p.checkpoint()
	players[0] = p.key_position(0,2)
	p.interact(0,players)
	players[0] = p.key_position(0,3)
	p.interact(0,players)
	check(p.counts[0]==0, "Incorrect input must allow a fresh attempt")
	for role in 2:
		check(p.stage==0,"One role unlocked the gate alone")
		for key in p.KEYS[role]:
			players[role] = p.key_position(role,key)
			p.interact(role,players)
	check(p.stage==1,"Both inputs did not unlock the crossing")
	var test_pos := Vector2(0,-16.65)
	check(p.move(test_pos,Vector2(0,-0.07),0).y >= -16.66,"Human entered low passage")
	check(p.move(test_pos,Vector2(0,-0.07),1).y < -16.66,"Robot blocked by low passage")
	players[1] = p.LIFTS[1]
	p.tick(players)
	check(not p.lifted,"Robot lifted arch alone")
	players[0] = p.LIFTS[0]
	p.tick(players)
	check(p.lifted and p.move(test_pos,Vector2(0,-0.07),0).y < -16.66,"Arch did not clear")
	for i in 4:
		var visitor := 1-i%2
		var pos := Vector2(1 if visitor else -1,p.CROSS[i]+0.55)
		check(p.move(pos,Vector2(0,-0.06),visitor).y >= pos.y-0.001,"Closed gate bypass")
		players[i%2] = p.PLATES[i]
		p.tick(players)
		check(p.move(pos,Vector2(0,-0.06),visitor).y < pos.y,"Gate still locked")
	check(p.stage==2,"Crossing failed")
	players.fill(p.NESTS[0])
	p.tick(players)
	check(not p.interact(1,players),"Wrong role marked")
	check(p.interact(0,players) and not p.interact(0,players),"Solo combat completion")
	check(p.interact(1,players),"Co-op strike failed")
	p.health[1] = 0
	p.countdown = 1
	check(p.victim()==0,"Pulse warning points at downed player")
	p.tick(players)
	check(p.health[0]==3 and p.health[1]==0,"Pulse hit wrong player")
	p.health[1] = 3
	p.health[0] = 0
	check(p.interact(1,players) and p.health[0]>0,"Rescue failed")
	for tick in 4500:
		p.tick(players)
	check(p.epoch==1 and players==p.checkpoint(),"Wipe did not reset positions")
	check(p.defeated==1 and p.opened==4 and p.health[0]==4 and p.health[1]==4,"Lost shared progress")
	var restored := Passage.new()
	restored.apply(p.snapshot())
	check(restored.snapshot()==p.snapshot(),"State round trip failed")
	if not failed:
		print("Recovery checks passed")
	quit(1 if failed else 0)
