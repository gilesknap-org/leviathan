extends RefCounted

const Horizon = preload("res://horizon.gd")
const POINTS := Horizon.POINTS
const WINDS := Horizon.WINDS
enum { DAWN, DUSK, PROW, HOME }
enum { SHELL, INNER, FORK, OUTER, POOL }
enum { LOOSE = -1, STRAIGHT, CROSSED }
# The original pair of footprints are the far sockets. Bit 0 is the rail,
# bit 1 the reach. Old half-finished prows retain their exact positions.
enum { EMPTY = -1, INSIDE, OUTSIDE, NEAR_INSIDE, NEAR_OUTSIDE }
const NODES := [Vector2(13,-17),Vector2(13,-9),Vector2(16,-4),Vector2(19,-9),Vector2(19,-17)]
const BEDS := [Vector2(23,-11),Vector2(27,-11)]
const PIVOT := Vector2(25,-4)
const RUN := 210
const COVER := Rect2(11,1.5,17,4)
const BAR := Rect2(-6.7,-16,13.4,3)
const SHORTCUT := Rect2(14.5,-12.8,3,2.6)

var keepsake := 0
var stage := DAWN
var victory := false
var health := PackedInt32Array([5,5])
# Both routes are contiguous subpaths of the U. First and last encode the
# ordered nodes, including direction. A parked trail survives a walk home.
var first := -1
var last := -1
var parked := false
var bed := LOOSE
var hauling := false
var prints := PackedInt32Array([EMPTY,EMPTY])
var misses := 0
var flooded := false
var run := 0
var voices := 0
var song := 0
var home := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),first,last,int(parked),bed,int(hauling),
		prints[0],prints[1],misses,int(flooded),run,voices,song,home])

func apply(data: PackedInt32Array) -> void:
	# Session checks the length and stage on disk. Keep malformed route IDs
	# out of the scene as well, especially the interpolated trail and fins.
	if data.size() != 15 or data[0] < DAWN or data[0] > HOME:
		return
	if data[2] < -1 or data[2] > POOL or data[3] < -1 or data[3] > POOL:
		return
	if (data[2] == -1) != (data[3] == -1) or data[5] < LOOSE or data[5] > CROSSED:
		return
	if data[7] < EMPTY or data[7] > NEAR_OUTSIDE or data[8] < EMPTY or data[8] > NEAR_OUTSIDE:
		return
	if data[11] < 0 or data[11] > RUN or data[14] < 0 or data[14] > 2200:
		return
	stage = data[0]
	victory = bool(data[1])
	first = data[2]
	last = data[3]
	parked = bool(data[4])
	bed = data[5]
	hauling = bool(data[6])
	prints = data.slice(7,9)
	misses = data[9]
	flooded = bool(data[10])
	run = data[11]
	voices = data[12]
	song = data[13]
	home = data[14]

func save_state() -> PackedInt32Array:
	var state := snapshot()
	# The impact has not yet happened. Require a fresh release from cover.
	state[10] = 0
	state[11] = 0
	return state

func progress() -> Array:
	return [stage,victory,first,last,misses]

static func side(which: int, point: Vector2) -> Vector2:
	return Vector2(point.x if which == DAWN else -point.x,point.y)

static func footprint(role: int, mark: int) -> Vector2:
	return Vector2((2*role-1)*(5.5 if mark & 1 else 2.),-18.3 if mark & 2 else -22.)

static func socket_at(role: int, pos: Vector2) -> int:
	for mark in 4:
		if pos.distance_to(footprint(role,mark)) < 1.55:
			return mark
	return EMPTY

# The crossed tackle pulls one hinge forward and the other back. Your
# rail sets your partner's hinge. Your reach must meet your own hinge.
func hinge(role: int) -> int:
	var other := prints[1-role]
	return EMPTY if other == EMPTY else (other & 1) ^ role

func folded(role: int) -> bool:
	return prints[role] != EMPTY and prints[role] >> 1 == hinge(role)

func aim(role: int) -> int:
	var own := prints[role]
	var other := prints[1-role]
	if other == EMPTY:
		return own if own != EMPTY else role*2
	# Keep an existing rail. If only one print exists, honour both its
	# rail and reach so the first player needn't move again.
	var rail := (own & 1) if own != EMPTY else (other >> 1) ^ (1-role)
	return rail + 2*hinge(role)

func checkpoint() -> PackedVector2Array:
	if stage == HOME:
		return PackedVector2Array([Vector2(-1.4,-29),Vector2(1.4,-29)])
	if stage == PROW:
		return PackedVector2Array([Vector2(-3,-14),Vector2(3,-14)])
	if stage == DAWN and last < 0 and bed == LOOSE:
		return PackedVector2Array([Vector2(-1.7,8),Vector2(1.7,8)])
	var result := PackedVector2Array([side(stage,Vector2(16,4)),side(stage,Vector2(24,4))])
	# Pick up a half-drawn path at its dry tip, without erasing it on approach.
	if last >= 0 and not parked:
		result[stage] = side(stage,NODES[last])
	if hauling:
		result[0] = side(DUSK,PIVOT)
	return result

static func height(pos: Vector2) -> float:
	return clampf(-pos.y,0,9)*.28 if pos.x < -21.5 else 0.

func valid(pos: Vector2, role: int) -> bool:
	if pos.length_squared() <= 12.4*12.4:
		return true
	var x := absf(pos.x)
	var z := pos.y
	if stage < PROW and run and side(stage,pos).x >= 11. and 1. < z and z < 1.46:
		return false
	if stage >= DUSK and (stage >= PROW or pos.x >= .35):
		if x <= 6.65 and z >= -16.25 and z <= -9:
			return true
		if stage >= HOME and x <= 4.6 and z >= -32 and z <= -15:
			return true
		if z >= -23 and z <= -15 and (absf(x-2.) <= 1.32 or absf(x-5.5) <= 1.15):
			return true
	var wing := DAWN if pos.x > 0 else DUSK
	if wing > stage:
		return false
	if z >= .4 and z <= 5.65 and x >= 8 and x <= 28.6:
		return true
	if z > 1. or z < -18.6:
		return false
	if x >= 21.9 and x <= 28.6 and z >= -12.6:
		return wing == DUSK or role == 1
	if x < 11.4 or x > 20.6 or (wing == DUSK and role == 0):
		return false
	if z > -2.5:
		return absf(x-16) <= 1.6
	if z >= -5.6 or absf(x-16) >= 1.4:
		return true
	return SHORTCUT.has_point(Vector2(x,z)) and (wing != stage or not flooded)

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.14))
	var delta := motion/steps
	for i in steps:
		var x := pos + Vector2(delta.x,0)
		if valid(x,role):
			pos = x
		var z := pos + Vector2(0,delta.y)
		if valid(z,role):
			pos = z
	return pos

static func node_at(local: Vector2) -> int:
	if absf(local.x-16) < 1.4 and absf(local.y+4) <= 1.65:
		return FORK
	if absf(local.x-16) < 1.4 or local.x < 11 or local.x > 21:
		return -1
	if local.y <= -15.5:
		return SHELL if local.x < 16 else POOL
	if local.y <= -7 and local.y >= -10:
		return INNER if local.x < 16 else OUTER
	return -1

func sheltered(pos: Vector2) -> bool:
	return BAR.has_point(pos) if stage == PROW else COVER.has_point(side(stage,pos))

func ready() -> bool:
	if stage == PROW:
		return EMPTY not in prints
	return stage < PROW and parked and bed != LOOSE and not hauling

# Dawn's pipe can swap the outlets. Dusk catches a return, so a bell rung
# beside the shell at the *end* of a path will always arrive at the pool.
func outlet() -> int:
	if last < 0 or bed == LOOSE or hauling:
		return -1
	if stage == DAWN:
		if last == FORK:
			return -1
		return SHELL if int(last > FORK) == bed else POOL
	return first if bed == CROSSED else POOL

func fits() -> bool:
	if stage == PROW:
		return folded(0) and folded(1)
	return outlet() == SHELL

func action(role: int, players: PackedVector2Array) -> String:
	if run:
		return ""
	var pos := players[role]
	if stage == HOME:
		return "Sing back" if pos.y <= -24 and not voices & (1<<role) else ""
	if ready() and sheltered(pos) and sheltered(players[1-role]):
		return "Release the wake"
	if stage == PROW:
		var mark := socket_at(role,pos)
		if mark == EMPTY or prints[role] == mark:
			return ""
		return "Leave a "+("near" if mark & 2 else "far")+" footprint"
	var local := side(stage,pos)
	if role != stage:
		if stage == DUSK and not hauling:
			var grip: Vector2 = PIVOT if bed == LOOSE else BEDS[bed]
			return "Take the baffle" if local.distance_to(grip) < 1.6 else ""
		for i in 2:
			if local.distance_to(BEDS[i]) < 1.65 and (hauling or bed != i):
				return ["Seat the straight pipe","Seat the crossed pipe"][i] if stage == DAWN else "Catch the return"
		return ""
	var node := node_at(local)
	if node == -1:
		return ""
	if first == -1:
		if stage == DAWN and node == FORK:
			return "Take the bell"
		if stage == DUSK and node in [SHELL,POOL]:
			return "Start a whistle here"
	elif parked and node == last:
		return "Lift the bell" if stage == DAWN else "Rewind from here"
	elif not parked and node == last:
		if first == last:
			return "Put back the bell" if stage == DAWN else "Erase the whistle"
		if node in [SHELL,POOL]:
			return "Cradle the bell" if stage == DAWN else "Leave the whistle"
	return ""

func interact(role: int, players: PackedVector2Array) -> bool:
	if action(role,players).is_empty():
		return false
	var pos := players[role]
	if stage == HOME:
		voices |= 1<<role
		song = 6 if voices == 3 else 3
	elif ready() and sheltered(pos):
		run = RUN
	elif stage == PROW:
		prints[role] = socket_at(role,pos)
	elif role != stage:
		if stage == DUSK and not hauling:
			hauling = true
		else:
			bed = STRAIGHT if absf(pos.x) < 25 else CROSSED
			hauling = false
	elif first == -1:
		first = node_at(side(stage,pos))
		last = first
	elif first == last:
		first = -1
		last = -1
	else:
		parked = not parked
	return true

func tick(players: PackedVector2Array) -> void:
	if stage == HOME:
		if song == 6:
			home = mini(2200,home+1)
			victory = home >= 2100
		return
	if run:
		run -= 1
		if run == 0:
			if fits():
				stage += 1
				first = -1
				last = -1
				parked = false
				bed = LOOSE
				misses = 0
				flooded = false
			else:
				misses += 1
				if stage < PROW:
					var clear := true
					for pos in players:
						if SHORTCUT.has_point(side(stage,pos)):
							clear = false
					flooded = clear
		return
	if stage < PROW and last >= 0 and not parked:
		var node := node_at(side(stage,players[stage]))
		if node >= 0 and absi(node-last) == 1:
			last = node

# Walk round the bends, including when approaching from a saved partial trail.
# The probe uses the same movement, release interlock and individual grips.
static func around(pos: Vector2, goal: Vector2) -> Vector2:
	if pos.y < 2. and (goal.y > 0 or (absf(pos.x) > 21.5) != (absf(goal.x) > 21.5) or pos.x*goal.x < 0):
		if pos.x > 21.5:
			return Vector2(25,3)
		if pos.x > 11:
			if pos.y < -4.5:
				return Vector2(pos.x,-4)
			if absf(pos.x-16) > .5:
				return NODES[FORK]
			return Vector2(16,3)
	if goal.y >= 0:
		return goal
	if pos.y > 1 and absf(pos.x-goal.x) > .45:
		var entry := 16. if goal.x < 21.5 else 25.
		if absf(pos.x-entry) > .45:
			return Vector2(entry,3)
	if goal.x > 21.5:
		return goal
	if pos.y > -3.5:
		return NODES[FORK]
	if pos.y < -5. and absf(pos.x-goal.x) > 1.6:
		return Vector2(pos.x,-4)
	if absf(pos.x-goal.x) > .55:
		return Vector2(goal.x,-4)
	return goal

func target(role: int) -> Vector2:
	if stage == HOME:
		return Vector2(2*role-1,-29)
	if stage == PROW:
		var mark := aim(role)
		var site := footprint(role,mark)
		return site if prints[role] != mark else Vector2(site.x,-14)
	if role != stage:
		if stage == DAWN and (bed == LOOSE or parked and not fits()):
			return BEDS[int(last > FORK)]
		if stage == DUSK and (bed != CROSSED or hauling):
			if hauling:
				return BEDS[CROSSED]
			return PIVOT if bed == LOOSE else BEDS[bed]
		return Vector2(25,3)
	if parked:
		if stage == DUSK and first == POOL:
			return NODES[last]
		return Vector2(16,3)
	if stage == DAWN:
		if first < 0:
			return NODES[FORK]
		var end := POOL if bed == CROSSED else SHELL
		return NODES[last+signi(end-last)]
	if first < 0:
		return NODES[SHELL]
	return NODES[mini(POOL,last+1)]

func probe(role: int, players: PackedVector2Array) -> Vector3:
	if run or song == 6:
		return Vector3.ZERO
	var pos := players[role]
	var goal := target(role)
	var next := goal
	if stage < PROW:
		var here := side(stage,pos)
		next = side(stage,around(here,goal))
		goal = side(stage,goal)
	elif stage == PROW:
		if absf(pos.x) > 7 and pos.y > 0:
			next = Vector2(goal.x,3)
		elif pos.y > -15 and absf(pos.x-goal.x) > .45:
			next = Vector2(goal.x,maxf(pos.y,-14))
		elif pos.y < -16 and absf(pos.x-goal.x) > .45:
			next = Vector2(pos.x,-14)
	if pos.distance_to(goal) < .34:
		if ready() and sheltered(pos) and not fits():
			return Vector3.ZERO
		return Vector3(0,0,int(not action(role,players).is_empty()))
	var direction := pos.direction_to(next)
	return Vector3(direction.x,direction.y,0)
