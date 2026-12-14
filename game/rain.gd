extends RefCounted

# North is -z. The root fan has three floors side by side, with moving
# branches stopping flush against fixed lips. Feet stay on their own floor
# when the join parts. Only crossing a seam needs a settled graft.
enum { NONE, TAKE, PARK, LET_GO, SPLICE, UNDO, LIFT, DROP, TIE, UNTIE, FREE, FEED, WATER, SOCK }
const RISE := 150
const BEND := 90
const FRUIT := Vector2(0,-7.8)
const LOST := Vector2(0,-36)
const POOL := Vector2(0,-62)
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var lean := 0
var tug := false
var graft := 0
var spring := 0
var feed := 1
var lift := PackedInt32Array([0,RISE])
var hauling := 0
var tied := 0
var sock := false

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),lean,int(tug),graft,spring,feed,
		lift[0],lift[1],hauling,tied,int(sock)])

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	lean = state[2]
	tug = bool(state[3])
	graft = state[4]
	spring = state[5]
	feed = state[6]
	lift = state.slice(7,9)
	hauling = state[9]
	tied = state[10]
	sock = bool(state[11])

static func index(s: int) -> int:
	return int(s > 0)

func raised(s: int) -> bool:
	return feed == s or stage == 3

# Release anything still in hand. Parked knots stay, even if the server
# stopped while the wood was bending or neither garden had a water supply.
func save_state() -> PackedInt32Array:
	var state := snapshot()
	state[2] = 0 if tug else lean
	state[3] = 0
	state[5] = RISE if graft else 0
	for s: int in [-1,1]:
		state[7+index(s)] = RISE if raised(s) else 0
	state[9] = 0
	return state

func progress() -> Array:
	return [stage,victory]

func checkpoint() -> PackedVector2Array:
	var result := PackedVector2Array()
	for r in 2:
		var p := Vector2(-1+2*r,6)
		if victory:
			p = POOL+Vector2(-1+2*r,0)
		elif stage == 3:
			p = Vector2(7*tied-1+2*r,-49)
		elif graft:
			p = Vector2(7*feed if not r else 0,-23)
		result.append(p)
	return result

static func splice(s: int) -> Vector2:
	return Vector2(6.6*s,-8)

static func hook(s: int) -> Vector2:
	return Vector2(3.6*s,-40)

static func well(s: int) -> Vector2:
	return Vector2(7*s,-42.9)

static func vine(s: int) -> Vector2:
	return Vector2(7*s,-51.8)

static func rim(s: int) -> Vector2:
	return Vector2(7*s,-46)

func fruit() -> Vector2:
	return FRUIT+Vector2(3.5*lean/BEND,0)

func arc(z: float) -> float:
	return 3.5*graft*(1.-smoothstep(10,20,-z))

func height(p: Vector2) -> float:
	var d := -p.y
	if d < 20:
		var growth := smoothstep(0,RISE,spring)
		return 2.8*growth*smoothstep(-1,7,d)+(4.2*growth-2.)*smoothstep(10,20,d)
	if d <= 28:
		return 5.
	if d <= 44.5:
		if absf(p.x) < 5:
			return 5.-5.*smoothstep(28,38.7,d)
		var top := 10.*smoothstep(0,RISE,lift[index(1 if p.x > 0 else -1)])
		return lerpf(5,top,smoothstep(28,40,d))
	return 10.-6.*smoothstep(53,62,d)

func valid(p: Vector2, role: int) -> bool:
	var d := -p.y
	var x := absf(p.x)
	if d < -9 or d > 65:
		return false
	if d <= -2:
		return x <= 8.4
	if d <= 10:
		if role and absf(x-7) <= 1.2:
			return true
		if d >= 6.6 and d <= 9.5 and role and graft*p.x > 0 and x <= 7:
			return true
		return x <= (4.6 if d >= 5 else 1.85)
	if d < 20:
		return graft != 0 and spring == RISE and absf(p.x-arc(p.y)) <= 1.65
	if d <= 28:
		return x <= 10.5
	if d <= 44.5:
		return absf(x-7) <= 2 or (role and (x <= 1.25 and d <= 41.25 or absf(d-40) <= 1.25 and x < 5))
	if d <= 53:
		return absf(x-7) <= 3.45
	if stage != 3 or lift[0] != RISE or lift[1] != RISE:
		return false
	return absf(x-7) <= 2.15 if d < 60 else x <= 10

func step(p: Vector2, q: Vector2, role: int) -> Vector2:
	if not valid(q,role):
		return p
	if minf(p.y,q.y) < -28 and maxf(p.y,q.y) >= -53:
		var level := lift[index(1 if q.x > 0 else -1)]
		if (p.y < -44.5) != (q.y < -44.5) and level != RISE:
			return p
		if p.y >= -44.5 and (absf(p.x) < 5) != (absf(q.x) < 5) and level != 0:
			return p
	return q

func move(p: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.12))
	var delta := motion/steps
	for i in steps:
		p = step(p,p+Vector2(delta.x,0),role)
		p = step(p,p+Vector2(0,delta.y),role)
	return p

func action(role: int, players: PackedVector2Array) -> int:
	if victory:
		return NONE
	var p := players[role]
	var s := 1 if p.x > 0 else -1
	if role and not sock and p.distance_to(LOST) < 1.4:
		return SOCK
	if stage >= 3:
		return NONE
	if not role:
		if tug:
			return PARK if absf(p.x) >= 3.2 else LET_GO
		if not graft and not spring and p.distance_to(fruit()) < 1.6:
			return TAKE
		if hauling:
			return TIE if p.y < -44.5 and p.distance_to(rim(hauling)) < 1.6 else DROP
		if p.y < -44.5 and p.distance_to(rim(s)) < 1.6 and tied == s:
			return UNTIE
		if p.distance_to(vine(s)) < 1.6 and not tied:
			return LIFT
	elif p.distance_to(splice(s)) < 1.4:
		if not graft and not spring and lean == BEND*s and not tug:
			return SPLICE
		# The short joining twig and the upper span must both be clear.
		var h := players[0]
		if stage == 1 and graft == s and spring == RISE and h.y >= -10 and absf(p.x) >= 5.8:
			return UNDO
	elif p.distance_to(hook(s)) < 1.25:
		if feed == s:
			return FREE
		if not feed:
			return FEED
	elif p.distance_to(well(s)) < 1.4 and p.y >= -44.5 and not lift[index(s)] and tied == s and feed == -s:
		return WATER
	return NONE

func interact(role: int, players: PackedVector2Array) -> bool:
	var s := 1 if players[role].x > 0 else -1
	match action(role,players):
		TAKE: tug = true
		PARK, LET_GO:
			lean = s*BEND if absf(players[role].x) >= 3.2 else 0
			tug = false
		SPLICE:
			graft = s
			feed = s
			stage = 1
		UNDO:
			stage = 0
			graft = 0
			feed = 1
		LIFT:
			hauling = s
			stage = 2
		TIE:
			tied = hauling
			hauling = 0
		DROP: hauling = 0
		UNTIE: tied = 0
		FREE:
			stage = 2
			feed = 0
		FEED: feed = s
		WATER: stage = 3
		SOCK: sock = true
		_: return false
	return true

func tick(players: PackedVector2Array) -> void:
	if tug:
		var h := players[0]
		if h.y > -5:
			tug = false
			lean = 0
		else:
			lean = roundi(clampf(h.x/3.5,-1,1)*BEND)
	if hauling and players[0].y >= -44.5:
		hauling = 0
	spring += signi((RISE if graft else 0)-spring)
	for s: int in [-1,1]:
		var i := index(s)
		lift[i] += signi((RISE if raised(s) else 0)-lift[i])
	if stage == 3 and players[0].distance_to(POOL) < 3 and players[1].distance_to(POOL) < 3:
		victory = true

# One local walk or action at a time. The probe and precise hints share
# these decisions, including the way back from the other side of a fork.
func walk(point: Vector2, line: String, use := false) -> Array:
	return [point,line,use]

func approach(p: Vector2, lane: float, line: String) -> Array:
	if p.y >= 2 and absf(p.x-lane) > 1.:
		return walk(Vector2(lane,3.),"Cross the starting leaf to the "+side(1 if lane>0 else -1)+" arch.")
	if p.y < 2 and absf(p.x-lane) > 1.2:
		if absf(p.x) < 5.8 and p.y <= -5:
			return walk(Vector2(0,0),"Return along the thick middle stem.")
		return walk(Vector2(p.x,4),"Go back to the broad starting leaf.")
	return walk(Vector2(lane,-8),line)

func crossing(p: Vector2, role: int, robot: Vector2) -> Array:
	if not graft:
		if spring:
			return []
		if role:
			var s := signi(lean) if absi(lean) == BEND and not tug else (1 if p.x >= 0 else -1)
			if p.distance_to(splice(s)) < .55 and lean == BEND*s and not tug:
				return walk(splice(s),"Splice the two tips beside the fruit.",true)
			if absf(p.x-7*s) <= 1.2 and p.y < -5:
				return walk(splice(s),"Wait beside the split tip for the fruit.")
			return approach(p,7*s,"Go under the "+side(s)+" arch to the split tip.")
		if tug:
			var s := -1 if robot.x < 0 else 1
			return walk(Vector2(3.8*s,-8),"Walk the fruit to the "+side(s)+" edge and hook it there.",true)
		if absi(lean) == BEND:
			return []
		return walk(FRUIT,"Take the fruit sling on the middle stem.",true)
	if p.y > -6:
		if role and (absf(p.x) >= 5.8 or p.y >= 2):
			return approach(p,7*graft,"Follow the joined root through the "+side(graft)+" arch.")
		return walk(FRUIT,"Walk up the middle stem to the fruit.")
	if absf(p.x-3.5*graft) > 1.5 and p.y >= -10:
		if absf(p.x) >= 5.8 and p.x*graft < 0:
			return approach(p,7*graft,"Return to the joined root.")
		return walk(Vector2(3.5*graft,-8),"Walk across the join to the fruit.")
	if spring != RISE:
		return []
	return walk(Vector2(arc(p.y-2),p.y-2),"Follow the raised bough to the washing line.")

static func side(s: int) -> String:
	return "left" if s < 0 else "right"

func suggest(role: int, players: PackedVector2Array) -> Array:
	if victory:
		return []
	var p := players[role]
	var h := players[0]
	var s := 1 if p.x > 0 else -1
	if p.y > -20:
		return crossing(p,role,players[1])
	if stage == 3 and p.y < -44.5:
		if p.y > -60.4:
			return walk(Vector2(s*7,-62),"Go down the opened roots to the glass.")
		return walk(POOL,"Meet on the glass between the roots.")
	var garden := feed if feed else 1
	if h.y < -44.5:
		garden = 1 if h.x > 0 else -1
	if hauling or tied:
		garden = hauling if hauling else tied
	if stage == 3:
		garden = s if absf(p.x) >= 5 else tied
	var supply := -garden if tied or hauling else garden
	if not role and stage < 3 and tied:
		return []
	if not role and stage < 3 and p.y < -44.5:
		if hauling:
			return walk(rim(hauling),"Bring the aerial root to the lip and hitch it.",true)
		return walk(vine(s),"Take the hanging root at the back of the flower garden.",true)
	if role and stage < 3:
		if p.y >= -28 and absf(p.x) > 1.:
			return walk(Vector2(0,-24),"Go to the little shirt in the middle of the washing.")
		if p.y < -44.5:
			return walk(Vector2(7*s,-40),"Back down the bough towards the washing.")
		if absf(p.x) >= 5 and p.y < -28:
			if tied and s == tied and feed == -s and not lift[index(s)]:
				return walk(well(s),"Graft the hanging root beneath the balcony.",true)
			if not lift[index(s)] and p.y < -38.8 and p.y > -41.2:
				return walk(Vector2(0,-40),"Step onto the thin cross root.")
			return walk(Vector2(s*7,-24),"Go back to the washing on the thick branch.")
		if p.y > -34.5 or (sock and p.y > -38.8):
			return walk(Vector2(0,-40),"Go under the middle arch to the fork below.")
		if not sock and p.y > -38.8:
			return walk(LOST,"Catch the striped sock on the way down to the fork.",true)
		if feed != supply:
			if feed:
				return walk(hook(feed),"Free the shining feeder from the "+side(feed)+" fork.",true)
			return walk(hook(supply),"Graft the feeder to the "+side(supply)+" fork.",true)
		if not tied or lift[index(tied)]:
			return []
		return walk(Vector2(7*tied,-40),"Cross the thin root to the lowered "+side(tied)+" branch.")
	if p.y >= -28 and absf(p.x-7*garden) > 1.5:
		return walk(Vector2(7*garden,-24),"Cross the washing line to the "+side(garden)+" bough.")
	if p.y < -28 and (absf(p.x) < 5 or s != garden):
		return walk(Vector2(0 if absf(p.x) < 5 else 7*s,-24),"Return to the washing line.")
	return walk(Vector2(7*garden,-49),"Follow the "+side(garden)+" bough up to the flowers.")

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var goal := suggest(role,players)
	if goal.is_empty():
		return Vector3.ZERO
	var p := players[role]
	var point: Vector2 = goal[0]
	if p.distance_to(point) < .32:
		return Vector3(0,0,1 if goal[2] else 0)
	var dir := p.direction_to(point)
	return Vector3(dir.x,dir.y,0)
