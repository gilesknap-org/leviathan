extends RefCounted

# Compass directions run clockwise from the seaward lip of the basin.
const POINTS := [Vector2(0,-10),Vector2(10,0),Vector2(0,10),Vector2(-10,0)]
const WINDS := ["Sea","Dawn","Land","Dusk"]
const CHORDS := [[3,1],[0,3],[2,0],[1,2]]
const POSTS := [Vector2(-6,6),Vector2(6,6),Vector2(-6,-6),Vector2(6,-6)]
const TARGET := [1,2,0,3]
const PAUSE := 270
const TELL := 210
var stage := 0
var victory := false
var health := PackedInt32Array([5,5])
var dials := PackedInt32Array([0,0,0,0])
var pair := 0
var held := 0
var shield := 0
var pulse := 0
var impact := PackedVector2Array([Vector2.ZERO,Vector2.ZERO])
var cycle := 0
var retries := 0
var song := 0
var home := 0
var ticks := 0

func snapshot() -> PackedInt32Array:
	var out := PackedInt32Array([stage,int(victory),health[0],health[1],pair,held,shield,pulse,cycle,retries,song,home,ticks])
	out.append_array(dials)
	for loc in impact:
		out.append(roundi(loc.x*100))
		out.append(roundi(loc.y*100))
	return out

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	health = data.slice(2,4)
	pair = data[4]
	held = data[5]
	shield = data[6]
	pulse = data[7]
	cycle = data[8]
	retries = data[9]
	song = data[10]
	home = data[11]
	ticks = data[12]
	dials = data.slice(13,17)
	for i in 2:
		impact[i] = Vector2(data[17+i*2],data[18+i*2])*0.01

func save_state() -> PackedInt32Array:
	var data := snapshot()
	data[2] = 5
	data[3] = 5
	data[5] = 0
	data[7] = 0
	return data

func checkpoint() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-1.7,8),Vector2(1.7,8)])

func height(_pos: Vector2) -> float:
	return 0.0

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	if health[role] <= 0:
		return pos
	return (pos+motion).limit_length(12.4)

func near_post(pos: Vector2) -> int:
	for i in 4:
		if pos.distance_to(POSTS[i]) < 2.1:
			return i
	return -1

func track(role: int) -> int:
	return CHORDS[pair][role]

func bait() -> int:
	return shield % 2

func vulnerable() -> int:
	return (shield+1)%4

func interact(role: int, players: PackedVector2Array) -> bool:
	var pos := players[role]
	match stage:
		0:
			var i := near_post(pos)
			if i < 0 or i%2 != role:
				return false
			dials[i] = (dials[i]+1)%4
			if Array(dials) == TARGET:
				stage = 1
			return true
		2:
			if health[role] <= 0:
				return false
			if health[1-role] <= 0 and pos.distance_to(players[1-role]) < 2.8:
				health[1-role] = 4
				return true
		3:
			if song < 6 and song%2 == role and pos.distance_to(POINTS[0]) < 3.0:
				song += 1
				return true
	return false

func tick(players: PackedVector2Array) -> void:
	ticks += 1
	match stage:
		1:
			if players[0].distance_to(POINTS[track(0)]) < 2.3 and players[1].distance_to(POINTS[track(1)]) < 2.3:
				held += 1
				if held == 110:
					held = 0
					pair += 1
					if pair == 4:
						stage = 2
			else:
				held = 0
		2:
			pulse += 1
			if health[0]+health[1] == 0:
				if pulse >= 165:
					retries += 1
					health.fill(5)
					players[0] = checkpoint()[0]
					players[1] = checkpoint()[1]
					pulse = 0
				return
			if pulse == PAUSE:
				impact = players.duplicate()
			elif pulse >= PAUSE + TELL:
				pulse = 0
				cycle += 1
				var lure := bait()
				var conductor := 1-lure
				var grounded := health[conductor]>0 and players[conductor].distance_to(POINTS[(vulnerable()+2)%4])<2.45
				var direct := impact[lure].distance_to(POINTS[vulnerable()])<2.45
				for i in 2:
					if health[i] and not (i == conductor and grounded):
						if players[i].distance_to(impact[lure])<3.3:
							health[i] -= 1
				if grounded and direct and health[lure]>0 and players[lure].distance_to(impact[lure])>=3.3:
					shield += 1
					if shield == 4:
						stage = 3
						health.fill(5)
		3:
			if song == 6:
				home = mini(2200,home+1)
				victory = home >= 2100

func goal(role: int) -> Vector2:
	if stage == 0:
		for i in [role,role+2]:
			if dials[i] != TARGET[i]:
				return POSTS[i]
	elif stage == 1:
		return POINTS[track(role)]
	elif stage == 2:
		if role == bait():
			return POINTS[vulnerable()] if pulse < PAUSE else Vector2.ZERO
		return POINTS[(vulnerable()+2)%4]
	elif stage == 3:
		return POINTS[0]+Vector2(-1.4 if role==0 else 1.4,0)
	return checkpoint()[role]

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var target := goal(role)
	var pos := players[role]
	var dir := pos.direction_to(target) if pos.distance_to(target)>0.3 else Vector2.ZERO
	var use := (stage == 0 and near_post(pos)>=0 and pos.distance_to(target)<0.7) or (stage == 3 and song%2==role)
	return Vector3(dir.x,dir.y,int(use))
