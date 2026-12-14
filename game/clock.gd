extends RefCounted

# Positions are in metres on the chart. The second coordinate increases south.
# Pose i joins dock i to dock (i+1)%4. Only the elbow turns.
enum { NORTH, EAST, SOUTH, WEST, HUB, APPROACH, SPAN }
const DIR := [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.ZERO]
const INNER := [EAST,WEST]
const OUTER := [WEST,EAST]
const LIGHT := [WEST,NORTH]
const RADIUS := 13.
const OFFSET := 21.
const APRON := 3.
const EDGE := .36
const WIDTH := 1.9
const BEARING := 2.25
const THRESHOLD := OFFSET-RADIUS-APRON+EDGE
const TURN := 66
const EXIT := -36.
const START := 25.
const TRACK := [1.35,-1.35]
const RECORDS := [Vector2(-23.9,24),Vector2(23.9,24),Vector2(-18.1,18),
	Vector2(18.1,18),Vector2(-35.8,2.8),Vector2(35.8,2.8)]
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var pose := PackedInt32Array([EAST,SOUTH])
# Signed ticks left, including direction. Both drives can be running at once.
var turning := PackedInt32Array([0,0])
var source := PackedInt32Array([-1,-1])
var rattle := PackedInt32Array([0,0])
var refuge := PackedInt32Array([APPROACH,APPROACH])
var catches := 0
var crossed := 0
var arrived := 0
var records := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),catches,crossed,arrived,records,
		refuge[0],refuge[1],pose[0],pose[1],turning[0],turning[1],rattle[0],rattle[1],source[0],source[1]])

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	catches = state[2]
	crossed = state[3]
	arrived = state[4]
	records = state[5]
	refuge = state.slice(6,8)
	pose = state.slice(8,10)
	turning = state.slice(10,12)
	rattle = state.slice(12,14)
	source = state.slice(14,16)

func destination(w: int) -> int:
	return (pose[w]+signi(turning[w])) & 3

func save_state() -> PackedInt32Array:
	var state := snapshot()
	for w in 2:
		state[8+w] = destination(w)
		state[10+w] = 0
		state[12+w] = 0
		state[14+w] = -1
	return state

func progress() -> Array:
	return [stage,victory,catches,crossed,arrived,records,refuge[0],refuge[1],pose[0],pose[1]]

static func center(w: int) -> Vector2:
	return Vector2((2*w-1)*OFFSET,0)

static func stop(w: int, node: int) -> Vector2:
	if node == APPROACH:
		return Vector2(center(w).x,START)
	return center(w)+DIR[node]*RADIUS

static func handle(w: int, node: int, direction: int) -> Vector2:
	if node == HUB:
		return center(w)+Vector2(direction*2.18,2.18)
	return stop(w,node)+DIR[node].orthogonal()*direction*APRON

static func grip_id(w: int, node: int, direction: int) -> int:
	return w*10+node*2+int(direction>0)

static func groove(w: int, distance: float) -> Vector2:
	return stop(w,OUTER[w])+Vector2((2*w-1)*distance,1.55*sin(PI*clampf((distance-2)/6,0,1)))

static func connected(index: int, dock: int) -> bool:
	return dock == index or dock == ((index+1)&3)

func open(w: int, dock: int) -> bool:
	return not turning[w] and connected(pose[w],dock)

func wheel(role: int) -> int:
	return 1-role if crossed & (1<<role) else role

func checkpoint() -> PackedVector2Array:
	var points := PackedVector2Array()
	for role in 2:
		var w := wheel(role)
		if victory:
			points.append(Vector2(2*w-1,EXIT))
		elif arrived & (1<<role):
			points.append(Vector2(center(w).x,-15))
		else:
			points.append(stop(w,refuge[role]))
	return points

# The inspection trench is cut into the left apron. Neither lane passes under
# another floor. A shallow ramp at the far end lifts the human above the chart.
static func height(p: Vector2) -> float:
	if absf(p.y) <= APRON and absf(p.x) <= 10:
		return -1.28*smoothstep(-10,-5,p.x)*(1.-smoothstep(-5,5,p.x)) + .6*smoothstep(-5,5,p.x)*(1.-smoothstep(5,10,p.x))
	return .23*maxf(0,p.y-16)+.17*minf(0,p.y+16)

# Use the same strips and discs for prediction, the interlock and save points.
# A half metre of each mouth stays clear of feet before the teeth can close.
static func fixed(p: Vector2, w: int) -> int:
	var d := p-center(w)
	if d.length_squared() <= BEARING*BEARING:
		return HUB
	if maxf(absf(d.x),absf(d.y)) < 10.85:
		return SPAN
	return bearing(d)

static func bearing(d: Vector2) -> int:
	if absf(d.x) > absf(d.y):
		return EAST if d.x > 0 else WEST
	return SOUTH if d.y > 0 else NORTH

static func deck_width(z: float) -> float:
	return OFFSET+APRON-1.6*clampf(-z-24,0,12)

func valid(p: Vector2, role: int) -> bool:
	var w := wheel(role)
	var d := p-center(w)
	var x := absf(d.x)
	if arrived & (1<<role):
		return p.y <= -13 and (x <= APRON-EDGE and p.y >= -24 or
			(p.y <= -22 and p.y >= EXIT-2 and absf(p.x) <= deck_width(p.y)-EDGE))
	if d.length_squared() <= BEARING*BEARING:
		return true
	var dock := bearing(d)
	var along := maxf(x,absf(d.y))
	var across := minf(x,absf(d.y))
	if along < RADIUS-APRON+EDGE:
		return across <= WIDTH-EDGE and open(w,dock)
	if across <= APRON-EDGE and along <= RADIUS+APRON-EDGE:
		return not turning[w] or fixed(p,w) != SPAN
	if dock == SOUTH:
		return x <= APRON-EDGE and p.y <= START+2
	if dock == NORTH:
		return stage == 3 and x <= APRON-EDGE and p.y >= -16
	if dock == OUTER[w]:
		var t := x-RADIUS
		return (w == 0 or role == 1) and t <= 8.7 and absf(p.y-groove(w,t).y) <= 1.28
	# Only the far apron pins the chain. While the partner is absent, the
	# walker may back out of the lane but cannot slip onto the other wheel.
	return catches == 3 and role == w and absf(p.x) <= OFFSET-RADIUS-APRON+.6 \
		and absf(p.y-TRACK[role]) <= .99

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.16))
	var delta := motion/steps
	for i in steps:
		var across := pos+Vector2(delta.x,0)
		if valid(across,role):
			pos = across
		var along := pos+Vector2(0,delta.y)
		if valid(along,role):
			pos = along
	return pos

func drive(role: int) -> int:
	if stage == 3:
		return 0
	if stage == 2:
		return 3 if role == 0 else 2
	return 1<<(1-role)

func chain(p: Vector2, role: int) -> int:
	if stage == 3:
		return 0
	var w := wheel(role)
	var node := fixed(p,w)
	if node == SPAN:
		return 0
	for direction in [-1,1]:
		if p.distance_to(handle(w,node,direction)) <= 1.38:
			return direction
	return 0

func recording(p: Vector2) -> int:
	for i in RECORDS.size():
		if p.distance_to(RECORDS[i]) < 1.25:
			return i
	return -1

func blocked(mask: int, players: PackedVector2Array) -> int:
	var result := 0
	for w in 2:
		if mask & (1<<w) and turning[w]:
			result |= 1<<w
	for role in 2:
		var w := wheel(role)
		if mask & (1<<w) and fixed(players[role],w) == SPAN:
			result |= 1<<w
	return result

func interact(role: int, players: PackedVector2Array) -> bool:
	if victory:
		return false
	var p := players[role]
	var page := recording(p)
	if page >= 0:
		if records & (1<<page):
			return false
		records |= 1<<page
		return true
	var direction := chain(p,role)
	if not direction:
		return false
	var mask := drive(role)
	var jam := blocked(mask,players)
	if jam:
		for w in 2:
			if jam & (1<<w):
				rattle[w] = 24
		return false
	for w in 2:
		if mask & (1<<w):
			turning[w] = direction*TURN
			source[w] = grip_id(wheel(role),fixed(p,wheel(role)),direction)
	return true

# Called only with both players present. Movement alone never commits a catch,
# pins a strand or advances a turn.
func tick(players: PackedVector2Array) -> void:
	for w in 2:
		rattle[w] = maxi(0,rattle[w]-1)
		if turning[w]:
			if absi(turning[w]) == 1:
				pose[w] = destination(w)
				source[w] = -1
			turning[w] -= signi(turning[w])
	var aboard := true
	for role in 2:
		var p := players[role]
		var bit := 1<<role
		var w := wheel(role)
		if arrived & bit:
			continue
		if w == role and catches == 3 and p.x*(1-2*role) >= THRESHOLD:
			crossed |= bit
			w = 1-role
		var node := fixed(p,w)
		if node != SPAN:
			refuge[role] = node if p.y <= 16 else APPROACH
		if node != HUB or turning[w]:
			aboard = false
		if node == OUTER[w] and p.distance_to(groove(w,8)) < 1.15:
			catches |= bit
		if stage == 3 and p.y <= -14:
			arrived |= bit
	if catches == 3:
		stage = maxi(stage,1)
	if crossed == 3:
		stage = maxi(stage,2)
	if stage == 2 and aboard and pose[0] == LIGHT[0] and pose[1] == LIGHT[1]:
		stage = 3
	if arrived == 3 and maxf(players[0].y,players[1].y) <= EXIT+1:
		victory = true

# Each suggestion is one walk or one pull. From a disconnected dock, restore
# its spoke first. After the exchange board A before trimming B, because the
# human drive also moves B. There is no stored sequence to invalidate.
static func turn_to(index: int, dock: int) -> int:
	return 1 if connected((index+1)&3,dock) else -1

func pull(w: int, direction: int, players: PackedVector2Array) -> Dictionary:
	var operator := w if stage == 2 else 1-w
	var side := wheel(operator)
	var node := fixed(players[operator],side)
	var origin := stop(side,node)
	return {"role":operator,"target":origin.lerp(handle(side,node,direction),.66),"pull":direction}

func suggest(players: PackedVector2Array) -> Dictionary:
	if victory or turning[0] or turning[1]:
		return {}
	# Finish a strand or leave an occupied spoke before asking for any turn.
	for role in 2:
		var w := wheel(role)
		var p := players[role]
		if w == role and absf(p.x) < THRESHOLD:
			return {"role":role,"target":Vector2(stop(1-w,INNER[1-w]).x,TRACK[role]),"cross":true}
		if fixed(p,w) == SPAN:
			var dock := bearing(p-center(w))
			var outward := refuge[role] == HUB if open(w,dock) else p.distance_to(center(w)) > 6
			var node := dock if outward else HUB
			return {"role":role,"target":stop(w,node),"node":node}
	# A stranded walker can still work the chain. Restore A first since
	# that may change B, then use the independent trim if still needed.
	if stage < 3:
		for role: int in [1,0] if stage == 2 else [0,1]:
			# During an exchange both walkers may be on one wheel. The
			# first arrival must yield that wheel to the second walker.
			if stage == 1 and crossed & (1<<role):
				continue
			var side := wheel(role)
			var dock := fixed(players[role],side)
			if dock != HUB and not open(side,dock):
				return pull(side,turn_to(pose[side],dock),players)
	for role: int in [1,0] if stage == 2 else [0,1]:
		var bit := 1<<role
		var w := wheel(role)
		var p := players[role]
		var node := fixed(p,w)
		if stage < 2 and (crossed & bit or stage == 0 and catches & bit):
			continue
		if arrived & bit:
			if p.y > EXIT+.6:
				var x := center(w).x if p.y > -22.5 else (2*w-1)*1.5
				return {"role":role,"target":Vector2(x,-23 if p.y > -22.5 else EXIT),"exit":true}
			continue
		var goal: int = [OUTER[w],INNER[w],HUB,NORTH][stage]
		if node == goal:
			if stage == 2:
				continue
			if stage == 0:
				return {"role":role,"target":groove(w,8),"catch":true}
			if stage == 1:
				var start := Vector2(stop(w,node).x,TRACK[role])
				var target := Vector2(-start.x,start.y) if absf(p.y-start.y)<.45 else start
				return {"role":role,"target":target,"cross":true}
			return {"role":role,"target":Vector2(center(w).x,-15),"exit":true}
		if node != HUB:
			return {"role":role,"target":center(w),"node":HUB}
		if not open(w,goal):
			return pull(w,turn_to(pose[w],goal),players)
		return {"role":role,"target":stop(w,goal),"node":goal}
	if stage == 2:
		for w in 2:
			if pose[w] != LIGHT[w]:
				return pull(w,1 if (pose[w]+1)&3 == LIGHT[w] else -1,players)
	return {}

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var step := suggest(players)
	if step.get("role",-1) != role:
		return Vector3.ZERO
	var p := players[role]
	var target: Vector2 = step.target
	var w := wheel(role)
	if fixed(p,w) == HUB and step.get("node",-1) in [NORTH,EAST,SOUTH,WEST]:
		if absf((target-center(w)).normalized().cross(p-center(w))) > .45:
			target = center(w)
	var along := (p.x-center(w).x)*(2*w-1)-RADIUS
	if (along > 2.7 and not step.has("exit")) or step.has("catch"):
		# Stay inside the bend, including when backing out to reach a chain.
		var end := 8. if step.has("catch") else 0.
		target = groove(w,move_toward(along,end,1.))
	if step.has("pull") and p.distance_to(target)<.23:
		return Vector3(0,0,1)
	var direction := p.direction_to(target)
	return Vector3(direction.x,direction.y,0)
