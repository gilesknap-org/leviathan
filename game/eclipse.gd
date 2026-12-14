extends RefCounted

# One unit around the shaft is one flower. The two terraces meet at the lip
# of the spiral. Its last roof stops short of passing underneath the start.
const ARC := .24
const HUMAN := 8.
const ROBOT := 12.6
const WIDTH := 1.8
const CLEAR := .28
const RISE := .648
const ARCH := 1.34
const POCKET := 16.6
const START := -1.55
const END := 23.
const ROOF := 21.
const LIMIT := 660
const HALF := 1.18
const BUDS := [0,1,3,4,6,7,8]
const WELLS := [2,5]
const LIP := 9.
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var mirror := 0 # hundredths of a flower
var towing := false
var caps := 0
var held := 0

static func point(u: float, radius: float) -> Vector2:
	return -Vector2.from_angle(u*ARC)*radius

static func unit(p: Vector2) -> float:
	return fposmod((-p).angle()+.4,TAU)/ARC-.4/ARC

static func spine(u: float) -> float:
	return (HUMAN+ROBOT)*.5-4.*smoothstep(10,21,u)

static func width(u: float) -> float:
	return lerpf(4.1,1.9,smoothstep(10,13,u))+1.2*smoothstep(19,21,u)

static func level(u: float, r: float) -> float:
	var step := smoothstep(7.,8.2,u)*(1.-smoothstep(9.,10.,u))
	return RISE*step*smoothstep(9.8,10.8,r)-1.08*clampf(u-10,0,11)

static func height(p: Vector2) -> float:
	return level(unit(p),p.length())

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),mirror,int(towing),caps,held])

func apply(s: PackedInt32Array) -> void:
	stage = clampi(s[0],0,3)
	victory = stage == 3 and s[1] != 0
	mirror = clampi(s[2],0,LIMIT)
	towing = stage < 3 and s[3] != 0
	caps = s[4] & 3
	held = s[5]

func progress() -> Array:
	return [stage,victory]

func save_state() -> PackedInt32Array:
	# Restart at a fixed rim or well. No foot is still holding a flower.
	var s := snapshot()
	s[3] = 0
	s[5] = 0
	return s

func checkpoint() -> PackedVector2Array:
	if stage == 3:
		var u := ROOF+1 if victory else 9.4
		return PackedVector2Array([point(u,spine(u)-.88),point(u,spine(u)+.88)])
	var refuge: float = -1.18 if stage == 0 else WELLS[stage-1]+.5
	return PackedVector2Array([point(-1.24 if stage == 0 and mirror == 0 else mirror*.01-.44,HUMAN),point(refuge,ROBOT)])

# The chart has vertical pinholes and two side-fed pairs. The reflector
# intercepts only the vertical shafts. The last bud sees only the wall.
func overhead(i: int) -> bool:
	return stage < 3 and i != 8 and absi(100*i+50-mirror) > roundi(HALF*100)

func stray(i: int) -> bool:
	if stage == 3:
		return false
	match i:
		1: return (caps & 1) != 0
		3: return (caps & 1) == 0
		4: return (caps & 2) != 0
		7,8: return (caps & 2) == 0
	return false

func open(i: int) -> bool:
	return stage == 3 or held & (1<<i) or not (overhead(i) or stray(i))

func valid(p: Vector2, role: int) -> bool:
	var u := unit(p)
	var r := p.length()
	if u < START+.11 or u > END-.17:
		return false
	if u >= LIP:
		return stage == 3 and absf(r-spine(u)) <= width(u)-CLEAR
	if u < -.28 and not (role == 0 and towing):
		return r >= HUMAN-WIDTH+CLEAR and r <= ROBOT+WIDTH-CLEAR
	var i := floori(u)
	if absf(r-HUMAN) <= WIDTH-CLEAR:
		if role == 0 and towing and u > LIMIT*.01+.08:
			return false
		return u < 7 or open(7)
	if absf(r-ROBOT) <= WIDTH-CLEAR:
		if role == 0 and u < .12:
			return false
		return u < 0 or i in WELLS or open(i)
	return role == 1 and i in WELLS and absf(u-i-.5) <= .32 and r >= ROBOT and r <= POCKET-CLEAR

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.11))
	var d := motion/steps
	for n in steps:
		var next := pos+d
		if valid(next,role):
			pos = next
			continue
		# Slide round either edge of the curved walks and into the galleries.
		var radial := next.normalized()*pos.length()
		if valid(radial,role):
			pos = radial
		var along := pos.normalized()*next.length()
		if valid(along,role):
			pos = along
	return pos

func near_yoke(p: Vector2) -> bool:
	return p.distance_to(point(mirror*.01,HUMAN+WIDTH)) <= 2.35 \
		and p.length() <= HUMAN+WIDTH-CLEAR and unit(p) <= LIMIT*.01+.08

func well(p: Vector2) -> int:
	for j in 2:
		if p.distance_to(point(WELLS[j]+.5,POCKET)) < 1.65:
			return j
	return -1

func support(players: PackedVector2Array) -> void:
	held = 0
	for p in players:
		var u := unit(p)
		if p.length() < ROBOT-WIDTH and u >= 7 and u < LIP:
			held |= 1<<7
		elif p.length() >= ROBOT-WIDTH and floori(u) in BUDS:
			held |= 1<<floori(u)

func interact(role: int, players: PackedVector2Array) -> bool:
	if stage == 3:
		return false
	if role == 0:
		if not towing and not near_yoke(players[0]):
			return false
		towing = not towing
	else:
		var j := well(players[1])
		if j < 0:
			return false
		caps ^= 1<<j
	support(players)
	return true

func tick(players: PackedVector2Array) -> void:
	if stage == 3:
		if unit(players[0]) >= ROOF and unit(players[1]) >= ROOF:
			victory = true
		return
	support(players)
	var h := unit(players[0])
	var r := unit(players[1])
	if towing:
		mirror = clampi(roundi(h*100.),0,LIMIT)
	if r >= 2 and players[1].length() > ROBOT-WIDTH:
		stage = maxi(stage,1)
	if r >= 5 and players[1].length() > ROBOT-WIDTH:
		stage = 2
	if h >= 7.45 and r >= 8.2 and not overhead(7) and not stray(7) \
			and players[0].length() < HUMAN+WIDTH and players[1].length() > ROBOT-WIDTH:
		stage = 3
		held = 0
		towing = false

# The same immediate destinations drive requested help and ordinary input.
func goal(role: int, players: PackedVector2Array) -> Vector2:
	var p := players[role]
	var r := unit(players[1])
	if stage == 3:
		return Vector2(ROOF+.5,spine(unit(p))+(2*role-1)*.68)
	if role == 0:
		if not towing and (overhead(7) or r < 5):
			return Vector2(mirror*.01,HUMAN)
		if r >= 5 and not overhead(7) and not towing:
			return Vector2(8.35,HUMAN)
		return Vector2(clampf(r+.87,.52,LIMIT*.01),HUMAN)
	for j in 2:
		var u: float = WELLS[j]+.5
		if not (caps & (1<<j)) and (j == 1 or r < u+1.):
			return Vector2(u,POCKET-.68)
	return Vector2(8.55,ROBOT)

func use_now(role: int, players: PackedVector2Array) -> bool:
	if stage == 3:
		return false
	var p := players[role]
	if role == 0:
		if towing:
			return unit(players[1]) >= 5 and not overhead(7)
		return near_yoke(p) and (unit(players[1]) < 5 or overhead(7))
	var j := well(p)
	return j >= 0 and not (caps & (1<<j))

func probe(role: int, players: PackedVector2Array) -> Vector3:
	if victory:
		return Vector3.ZERO
	if use_now(role,players):
		return Vector3(0,0,1)
	var p := players[role]
	var u := unit(p)
	var target := goal(role,players)
	var radius := HUMAN if p.length() < spine(0) else ROBOT
	if stage == 3:
		if u >= 9.25:
			radius = target.y
	elif (role == 0 and p.length() > HUMAN+WIDTH-CLEAR) or (role == 1 and p.length() < ROBOT-WIDTH+CLEAR):
		# Back out along the borrowed terrace before crossing the arrival shelf.
		target = Vector2(-.8,HUMAN if role == 0 else ROBOT)
		if u < -.48:
			radius = target.y
	if floori(u) in WELLS and p.length() > ROBOT+WIDTH-.5 and target.y < POCKET-1.:
		target.x = floorf(u)+.5
		target.y = ROBOT
	if absf(u-target.x) < .16:
		radius = target.y
	var to := point(move_toward(u,target.x,.36),radius)-p
	if to.length() < .08:
		return Vector3.ZERO
	return Vector3(to.x,to.y,0).normalized()
