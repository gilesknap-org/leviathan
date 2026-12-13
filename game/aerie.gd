extends RefCounted

# Each shelf spans 16 metres. Its last four metres are a harp, then a
# twenty-metre updraft to the landing above. Distances increase northwards.
const PITCH := 36.0
const RISE := 10.0
const CALLS := [[2,0],[1,2]]
const LOADS := [[2,4,6],[1,2,3]]
const TOTAL := [7,5]
const JAMMED := [2,0]
const PARTS := ["HRRH","RHRHH","HRRHRH"]
const MELODY := ["1321","32132","231312"]
const NOTES := ["Low","Mid","High"]
var stage := 0:
	set(value):
		stage = value
		# Preview mode sets just the stage, outside a checkpoint restore.
		if shelf < [0,2,4,7][stage] or shelf >= [2,4,7,8][stage]:
			shelf = [0,2,4,7][stage]
			beat = 0
var victory := false
var health := PackedInt32Array([4,4])
var shelf := 0
var selected := PackedInt32Array([-1,-1])
var beat := 0
var released := 0
var records := 0
var last_record := -1
var pages := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),shelf,selected[0],selected[1],beat,released,records,last_record,pages])

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	shelf = data[2]
	selected = data.slice(3,5)
	beat = data[5]
	released = data[6]
	records = data[7]
	last_record = data[8]
	pages = data[9]

static func center(role: int) -> float:
	return -7.0 if role == 0 else 7.0

static func throat(i: int, role: int) -> float:
	return center(role) + (3.0 if (i+role)%2 else -3.0)

static func string_at(i: int, role: int, n: int) -> Vector2:
	return Vector2(center(role)+(n-1)*3.5,-i*PITCH-13)

static func nest(i: int, role: int) -> Vector2:
	return Vector2(center(role)*1.75,-i*PITCH-9.5)

static func perch(role: int) -> Vector2:
	return Vector2(-1.7+3.4*role,-7*PITCH-11)

func checkpoint() -> PackedVector2Array:
	var z := -shelf*PITCH
	if shelf == 7:
		return PackedVector2Array([Vector2(-7,z),Vector2(7,z)])
	return PackedVector2Array([Vector2(throat(shelf,0),z),Vector2(throat(shelf,1),z)])

func height(p: Vector2) -> float:
	var distance := maxf(0,-p.y)
	return RISE*(floorf(distance/PITCH)+smoothstep(16,PITCH,fmod(distance,PITCH)))

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var p := pos+motion
	p.y = clampf(p.y,-shelf*PITCH-15.6,1.9)
	# A narrow rib leads to each harp. The small robot passes inside its
	# hollow vein. Walk either way through any unlocked current.
	var x := center(role)
	p.x = clampf(p.x,x-6.35,x+6.35)
	if -p.y >= 7*PITCH-2:
		p.x = clampf(pos.x+motion.x,-13.35,13.35)
	for i in 8:
		var d := -p.y-i*PITCH
		var old := -pos.y-i*PITCH
		if i == 7:
			if d < -2 and old >= -2 and absf(pos.x-x)>1.6:
				p.y = pos.y
				p.x = clampf(pos.x+motion.x,-13.35,13.35)
			break
		var rib := d > 2 and d < 8
		var wind := d > 16 and d < PITCH-2
		if rib or wind:
			var mid := throat(i,role) if rib else x
			var width := (1.28 if role == 0 else .86) if rib else 1.6
			if absf(pos.x-mid) > width:
				p.y = pos.y
			else:
				p.x = clampf(p.x,mid-width,mid+width)
			break
	return p

func nearest(role: int, p: Vector2) -> int:
	for n in 3:
		if p.distance_to(string_at(shelf,role,n)) < 1.48:
			return n
	return -1

func turn() -> int:
	return 0 if PARTS[shelf-4][beat] == "H" else 1

func answer(role: int) -> int:
	match stage:
		0: return CALLS[shelf][role]
		1:
			for a in 3:
				for b in 3:
					if b != JAMMED[shelf-2] and LOADS[0][a]+LOADS[1][b] == TOTAL[shelf-2]:
						return a if role == 0 else b
		2: return int(MELODY[shelf-4][beat])-1
	return -1

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	for i in mini(shelf+1,7):
		if i%3 == 0 and p.distance_to(nest(i,role)) < 1.5:
			var index := 2*floori(i/3.0)+role
			if records & (1<<index):
				return false # The listener can replay it locally.
			last_record = index
			records |= 1<<last_record
			pages += 1
			return true
	if stage == 3:
		if p.distance_to(perch(role)) > 1.6 or released & (1<<role):
			return false
		released |= 1<<role
		victory = released == 3
		return true
	var n := nearest(role,p)
	if n < 0:
		return false
	if stage == 2:
		if turn() != role or n != answer(role):
			return false
		beat += 1
		if beat < PARTS[shelf-4].length():
			return true
	else:
		if stage == 1 and role == 1 and n == JAMMED[shelf-2]:
			return false
		if selected[role] == n:
			return false
		selected[role] = n
		if selected[0] != answer(0) or selected[1] != answer(1):
			return true
	selected.fill(-1)
	beat = 0
	shelf += 1
	stage = 3 if shelf == 7 else mini(2,floori(shelf/2.0))
	return true

func tick(_players: PackedVector2Array) -> void:
	pass

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := perch(role)
	# Aim across each landing before pushing against its lip. Keep aiming
	# beyond the exit until clear, even if the other player is far ahead.
	for i in 7:
		var d := -p.y-i*PITCH
		if d < 8.15:
			target = Vector2(throat(i,role),-i*PITCH-9)
			break
		if i == shelf:
			if (stage == 2 and turn() != role) or (stage < 2 and selected[role] == answer(role)):
				return Vector3.ZERO
			target = string_at(i,role,answer(role))
			break
		if d < PITCH-1.85:
			target = Vector2(center(role),-(i+1)*PITCH)
			break
	if stage == 3 and released & (1<<role):
		return Vector3.ZERO
	var dir := p.direction_to(target)
	return Vector3(0,0,1) if p.distance_to(target)<.5 else Vector3(dir.x,dir.y,0)
