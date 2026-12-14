extends RefCounted

# Chart coordinates in metres. Positive helm is clockwise, in three degree
# divisions. The ship carries its heading and actual landfall into the next reach.
const DIV := PI/60
const REACH := 48.
const MARKS := [[10],[26],[6,32],[-1],[-13],[5],[29]]
const FLOW := [[0,0,0],[0,0,0],[1,2,-3],[-1,-2,-3],[3,2,1],[-3,0,2],[2,1,-2]]
const STROKE := 540
const SOUND := 300
const ANSWER := 660
const LIMIT := 14
const ROOST := Vector2(0,-3)
const HATCH := 1.34
const SPLIT := .57
const BOW := Vector2(0,-5)
const LENGTH := 16.
const TOLERANCE := 4
const Body = preload("res://body.gd")

var stage := 0
var health := PackedInt32Array([4,4])
var victory := false
var reach := 0
var east := 0
var heading := 0
var edge := 0
var fan := 2
var set_mask := 0
var ticks := 0
var missed := false
var fork := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),reach,east,heading,edge,fan,set_mask,ticks,int(missed),fork])

func apply(s: PackedInt32Array) -> void:
	reach = clampi(s[2],0,MARKS.size())
	stage = phase()
	victory = stage == 3 and bool(s[1])
	east = 0
	if reach:
		# A restored crossing must be within one of its arrival windows.
		var previous: Array = MARKS[reach-1]
		var mark: int = previous.back() if s[3] >= 19 else previous.front()
		east = clampi(s[3],mark-TOLERANCE,mark+TOLERANCE)
	heading = clampi(s[4],-LIMIT,LIMIT)
	edge = clampi(s[5],-2,2)
	fan = clampi(s[6],1,3)
	set_mask = 0 if stage == 3 else s[7]&3
	missed = bool(s[9])
	fork = clampi(s[10],-1,1)
	ticks = clampi(s[8],0,duration()) if set_mask == 3 or stage == 3 and not victory else 0
	if set_mask == 3 and not ticks:
		set_mask = 0

func phase() -> int:
	if reach == MARKS.size():
		return 3
	return 2 if reach >= 5 else (1 if reach >= 2 else 0)

func progress() -> Array:
	return [reach,east,heading,set_mask,ticks > 0,victory]

func checkpoint() -> PackedVector2Array:
	if victory or stage == 3 and ticks:
		return PackedVector2Array([ROOST+Vector2.LEFT,ROOST+Vector2.RIGHT])
	if reach or missed or set_mask:
		return PackedVector2Array([station(0,edge),station(1,fan)])
	return PackedVector2Array([Vector2(-2,16),Vector2(2,16)])

static func height(p: Vector2) -> float:
	return -.11*maxf(0,p.y-8)

func valid(p: Vector2, role: int) -> bool:
	var x := absf(p.x)
	if victory and p.y < -4.6:
		var local := (Vector2(x,p.y)-BOW).rotated(-SPLIT)
		return absf(local.x) <= 1.44 and local.y >= -LENGTH+.36
	if p.y >= 8:
		return x <= 4.6 and p.y <= 17.6
	if p.y >= 4:
		return x <= 11.6
	if x <= 1.65:
		return p.y >= -4.6
	if p.x > 0 and Body.HEIGHT[role] > HATCH:
		return false
	if p.y >= .5:
		return absf(x-8) <= 1.66
	return p.y >= -2.65 and absf(x-8) <= 5.37

func move(p: Vector2, motion: Vector2, role: int) -> Vector2:
	var count := maxi(1,ceili(motion.length()/.14))
	var step := motion/count
	for i in count:
		var q := p+Vector2(step.x,0)
		if valid(q,role):
			p = q
		q = p+Vector2(0,step.y)
		if valid(q,role):
			p = q
	return p

static func station(role: int, value: int) -> Vector2:
	return Vector2(-8+value*2.2 if role == 0 else 8+(value-2)*4,-1)

static func on_rail(p: Vector2, role: int) -> bool:
	return p.y <= .25 and p.x*(role*2-1) >= 2.63

static func trim(p: Vector2, role: int) -> int:
	if role == 0:
		return clampi(roundi((p.x+8)/2.2),-2,2)
	return clampi(2+roundi((p.x-8)/4),1,3)

func setting(role: int, p: Vector2) -> int:
	if stage < 3 and not (set_mask & (1<<role)) and on_rail(p,role):
		return trim(p,role)
	return edge if role == 0 else fan

# A tucked trailing edge dips below the surface current. Beyond the fork
# the undertow gains strength, then runs against the surface drift.
func current(width: int) -> int:
	return 0 if stage == 3 else FLOW[reach][width-1]

func course(pull: int, width: int) -> int:
	return clampi(heading+pull*width+current(width),-LIMIT,LIMIT)

func bearing(mark: int) -> int:
	return roundi(atan2(mark-east,REACH)/DIV)

func landing(angle: int) -> int:
	return east+roundi(tan(angle*DIV)*REACH)

func error(angle: int) -> int:
	var best := 100
	for x in MARKS[reach]:
		best = mini(best,absi(landing(angle)-x))
	return best

func through() -> bool:
	return stage == 3 or error(course(edge,fan)) <= TOLERANCE

func duration() -> int:
	if stage == 3:
		return ANSWER
	return STROKE if through() else SOUND

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	if stage == 3 or ticks or not on_rail(p,role):
		return false
	if role == 0:
		edge = trim(p,role)
	else:
		fan = trim(p,role)
	set_mask ^= 1<<role
	if set_mask == 3:
		ticks = duration()
	return true

func tick(players: PackedVector2Array) -> void:
	if victory:
		return
	if not ticks:
		if stage == 3 and players[0].y < -1 and players[1].y < -1 and \
				absf(players[0].x) < 2 and absf(players[1].x) < 2:
			ticks = ANSWER
		return
	ticks -= 1
	if ticks:
		return
	if stage == 3:
		victory = true
		return
	missed = not through()
	heading = course(edge,fan)
	set_mask = 0
	if not missed:
		east = landing(heading)
		if reach == 2:
			fork = -1 if east < 19 else 1
		reach += 1
		stage = phase()

# Prefer a clear passage, then a smaller miss. A tack can take more than
# one stroke. Keep an existing commitment when it leads to an equally good line.
func suggest() -> Vector2i:
	var best := Vector2i.ZERO
	var score := INF
	if stage == 3:
		return best
	for pull in range(-2,3):
		for width in range(1,4):
			var angle := course(pull,width)
			var cost := float(error(angle))
			if set_mask & 1 and edge != pull or set_mask & 2 and fan != width:
				cost += .6
			if cost < score:
				best = Vector2i(pull,width)
				score = cost
	return best

# Both the probe and the optional last hint can return from the opposite
# rail, the lookout or the ramp, including after a cancelled stroke.
func waypoint(role: int, p: Vector2, target: Vector2) -> Vector2:
	if p.y > 7.5:
		return Vector2(p.x,6)
	var lane := 0. if stage == 3 else -8.+16*role
	var here := 0. if absf(p.x) < 2 else signf(p.x)*8.
	if p.y < 4.5 and here != lane:
		if absf(p.x-here) > .4:
			return Vector2(here,p.y)
		return Vector2(here,6)
	if stage == 3 and p.y < 4.5:
		return target
	if p.y > -.6:
		if absf(p.x-lane) > .4:
			return Vector2(lane,p.y)
		return Vector2(lane,-1)
	return target

func probe(role: int, players: PackedVector2Array) -> Vector3:
	if ticks or victory:
		return Vector3.ZERO
	var p := players[role]
	var choice := suggest()
	var target := ROOST+Vector2(2*role-1,0) if stage == 3 else station(role,choice[role])
	var locked := 0 if stage == 3 else set_mask
	for i in 2:
		if locked & (1<<i) and choice[i] != setting(i,players[i]):
			if role != i:
				return Vector3.ZERO
			if on_rail(p,role):
				return Vector3(0,0,1)
			var back := p.direction_to(waypoint(role,p,target))
			return Vector3(back.x,back.y,0)
	if locked & (1<<role):
		return Vector3.ZERO
	if p.distance_to(target) < .25:
		return Vector3(0,0,int(stage < 3))
	var d := p.direction_to(waypoint(role,p,target))
	return Vector3(d.x,d.y,0)
