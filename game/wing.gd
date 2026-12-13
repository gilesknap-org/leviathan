extends RefCounted

# The landing occupies -2..16 m of each 36 m pitch. Positive depth is north.
# Tips are indexed by physical side, even above the crossed pulley.
enum { NONE, CHANNEL, CLEFT, OUTSIDE, CROWN }
const PITCH := 36.
const RISE := 10.
const RAIL := 8.
const FLIGHT := 240
const WIDTH := 1.48
const NEST := Vector2(-11,-73)
const NOTCH := [2.,6.,10.]
const GOAL := [Vector2(-10,6),Vector2(-6,2),Vector2(-6,10)]
const SILL := [0.,-3.,-2.,10.,2.]
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var caught := 0
var tips := PackedInt32Array([6,6,6,6,6,6])
var route := PackedInt32Array([0,0,0])
var camp := 0
var remaining := 0
var brushed := 0
var on_lip := 0
var heard := false
var released := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),caught,camp,released,int(heard),
		route[0],route[1],route[2],tips[0],tips[1],tips[2],tips[3],tips[4],tips[5],
		remaining,brushed,on_lip])

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	caught = state[2]
	camp = state[3]
	released = state[4]
	heard = bool(state[5])
	route = state.slice(6,9)
	tips = state.slice(9,15)
	remaining = state[15]
	brushed = state[16]
	on_lip = state[17]

func progress() -> Array:
	return [stage,victory,caught,camp,released,heard,route[0],route[1],route[2],
		tips[0],tips[1],tips[2],tips[3],tips[4],tips[5]]

func save_state() -> PackedInt32Array:
	# A committed flight is permanent. Reload on the last shared landing,
	# with its wake already walkable even if we quit during takeoff.
	var state := snapshot()
	if remaining:
		state[0] += 1
		state[2] = 0
	state[15] = 0
	state[16] = 0
	state[17] = 0
	return state

static func side(i: int, role: int) -> int:
	return 1-role if i == 2 else role

static func point(i: int, x: float, depth: float) -> Vector2:
	return Vector2(x,-i*PITCH-depth)

static func cleat(i: int, role: int) -> Vector2:
	return point(i,side(i,role)*12-6,RAIL)

static func perch(role: int) -> Vector2:
	return point(3,role*4-2,10)

func checkpoint() -> PackedVector2Array:
	var i := camp
	var x := 2.8 if i == 2 else -2.8
	var players := PackedVector2Array([point(i,x,0),point(i,-x,0)])
	# Approach an already parked tip straight on after taking a break.
	if i == stage and i < 3:
		for role in 2:
			if caught & (1<<role):
				players[role] = point(i,ends(i)[side(i,role)],5.25)
	return players

static func height(p: Vector2) -> float:
	var d := maxf(0,-p.y)
	return RISE*(floorf(d/PITCH)+smoothstep(16,34,fmod(d,PITCH)))

func ends(i: int) -> Vector2:
	return Vector2(-tips[2*i],tips[2*i+1])

# The illuminated mouths and shadow use these same clearances. The first
# throat admits several spans. At the fork width alone cannot centre the nose.
static func fits(path: int, wing: Vector2) -> bool:
	var nose := (wing.x+wing.y)*.5
	var span := wing.y-wing.x
	match path:
		CHANNEL: return absf(nose+3) <= 1.1 and wing.y < 7
		CLEFT: return absf(nose+2) < 1 and span <= 9
		OUTSIDE: return wing.x <= -9 and wing.y >= 5
		CROWN: return absf(nose-2) < 1 and span >= 15
	return false

# The robot can read the air at its feet before the other line is caught.
static func updraft(i: int, notch: int) -> bool:
	for x: float in NOTCH:
		var pair := Vector2(-NOTCH[notch],x) if i == 2 else Vector2(-x,NOTCH[notch])
		for path: int in paths(i):
			if fits(path,pair):
				return true
	return false

static func paths(i: int) -> Array:
	return [[CHANNEL],[CLEFT,OUTSIDE],[CROWN],[]][i]

static func lip(i: int, p: Vector2) -> int:
	var d := -p.y-i*PITCH
	if d >= 14.25 and d <= 16:
		for path: int in paths(i):
			var x := absf(p.x) if path == OUTSIDE else p.x
			if absf(x-SILL[path]) <= (2.5 if path == OUTSIDE else 3.):
				return path
	return NONE

func groove(role: int, p: Vector2) -> bool:
	if stage == 3:
		return false
	var x := p.x*(side(stage,role)*2-1)
	return x >= 1 and x <= 11.6 and absf(-p.y-stage*PITCH-RAIL) <= 1.22

static func quill(i: int, p: Vector2) -> bool:
	var q := p-cleat(i,1)
	return absf(q.x)<2.55 and absf(q.y)<1.66

# Both currents are freely reversible. Keep the lateral offset as a walker
# rounds a bend, including with a completely straight input on the stick.
static func lane(path: int, track: int, t: float) -> float:
	var bend := sin(PI*t)
	match path:
		CHANNEL: return -3.+(2*track-1)*2.35-1.4*bend
		CLEFT: return -2.+(2*track-1)*2.
		OUTSIDE: return (2*track-1)*(10.+3.*bend)
		CROWN: return -6.+16*track+(2*track-1)*1.8*bend
	return 0.

func valid(p: Vector2, role: int) -> bool:
	if p.y > 1.65 or -p.y > stage*PITCH+15.7:
		return false
	var i := floori((-p.y+2)/PITCH)
	var d := -p.y-i*PITCH
	if d <= 16:
		if i == stage and p.distance_squared_to(point(i,0,12)) < .96:
			return false
		if role == 0 and i < 3 and quill(i,p):
			return false
		return absf(p.x) <= 13.6
	var path := route[i]
	if not path:
		return false
	for track in 2:
		if absf(p.x-lane(path,track,(d-16)/18)) <= WIDTH:
			return true
	return false

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.085))
	var delta := motion/steps
	for step in steps:
		var p := pos+Vector2(0,delta.y)
		var i := floori((-p.y+2)/PITCH)
		var d := -p.y-i*PITCH
		if d > 16 and i >= 0 and i < stage:
			var t := (d-16)/18
			var old := clampf(t+delta.y/18,0,1)
			for track in 2:
				var x := lane(route[i],track,old)
				if absf(pos.x-x) <= WIDTH:
					p.x += lane(route[i],track,t)-x
					break
		if valid(p,role):
			pos = p
		p = pos+Vector2(delta.x,0)
		if valid(p,role):
			pos = p
	return pos

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	if stage >= 2 and not heard and p.distance_to(NEST) <= 1.75:
		heard = true
		return true
	var bit := 1<<role
	if stage == 3:
		if released & bit or p.distance_to(perch(role)) > 1.75:
			return false
		released |= bit
		victory = released == 3
		return true
	if remaining or caught & bit or p.distance_to(cleat(stage,role)) > 1.45:
		return false
	caught |= bit
	return true

func tick(players: PackedVector2Array) -> void:
	if remaining:
		remaining -= 1
		if not remaining:
			stage += 1
			caught = 0
			on_lip = 0
		return
	if camp < stage and -maxf(players[0].y,players[1].y) >= stage*PITCH-2:
		camp = stage
	if stage == 3:
		return
	brushed = maxi(0,brushed-1)
	for role in 2:
		var p := players[role]
		if caught & (1<<role) and groove(role,p):
			var index := 2*stage+side(stage,role)
			# 70 cm dead band across a notch boundary.
			if absf(absf(p.x)-tips[index]) > 2.35:
				tips[index] = clampi(roundi((absf(p.x)-2)/4),0,2)*4+2
	for role in 2:
		var path := lip(stage,players[role])
		var bit := 1<<role
		if not path:
			on_lip &= ~bit
		elif not on_lip & bit:
			on_lip |= bit
			if caught == 3 and fits(path,ends(stage)):
				route[stage] = path
				remaining = FLIGHT
				brushed = 0
				return
			brushed = 64

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var i := maxi(0,floori((-p.y+2)/PITCH))
	var d := -p.y-i*PITCH
	var target := perch(role)
	var use := false
	if i < stage:
		var path := route[i]
		var track := role
		if d > 16 and absf(p.x-lane(path,role,(d-16)/18)) > WIDTH:
			track = 1-role
		var x := lane(path,track,0)
		if d < 10 and role == 0 and absf(p.x-cleat(i,1).x)>2.55:
			target = point(i,cleat(i,0).x,11)
		elif d <= 16 and absf(p.x-x) > .45:
			target = point(i,x,14)
		else:
			return Vector3(0,-1,0)
	elif stage == 3:
		if released & (1<<role):
			return Vector3.ZERO
		use = true
	elif remaining:
		return Vector3.ZERO
	elif not caught & (1<<role):
		target = cleat(stage,role)
		use = true
	else:
		var path: int = [CHANNEL,CLEFT,CROWN][stage]
		var goal: Vector2 = GOAL[stage]
		var s := side(stage,role)
		if ends(stage)[s] != goal[s]:
			target = point(stage,goal[s],RAIL)
		elif d < 9.4:
			target = point(stage,goal[s],10)
		elif caught != 3 or not fits(path,ends(stage)):
			return Vector3.ZERO
		elif on_lip & (1<<role):
			target = point(stage,p.x,12)
		else:
			# Walk around the bird's nest, then converge on the sill.
			var x: float = SILL[path]+role-.5
			if d < 13.15:
				x = signf(goal[s])*maxf(1.55,absf(x))
			target = point(stage,x,15)
	if p.distance_to(target) < .32:
		return Vector3(0,0,int(use))
	var dir := p.direction_to(target)
	return Vector3(dir.x,dir.y,0)
