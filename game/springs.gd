extends RefCounted

# The keeper's cuff runs north along the septum. The two young chambers
# empty into a bow on the far side of the robot's gallery.
const SPAN := 120
const REACH := 38 # tenths of a metre on either side of a travelling swell
const OLD := Vector2(4.45,-6)
const YOUNG := Vector2(4.45,-18)
const MOUTH := Vector2(3,-12)
const EXIT := -38.
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var valves := 0
var learned := 0
var cuff := 0 # distance along the rail in tenths of a metre
var held := false
var child := 0 # distance along the return, measured towards the old heart
var leading := false
var nested := false

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),valves,learned,cuff,int(held),child,int(leading),int(nested)])

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	valves = state[2]
	learned = state[3]
	cuff = state[4]
	held = bool(state[5])
	child = state[6]
	leading = bool(state[7])
	nested = bool(state[8])

# A hand lets go when the host closes. Keep the exact position on both
# tracks, without counting an interrupted pull as a deliberate landing.
func save_state() -> PackedInt32Array:
	var state := snapshot()
	state[5] = 0
	state[7] = 0
	return state

func progress() -> Array:
	# Write a refuge every three metres of the escort, never per frame.
	return [stage,victory,learned,nested,floori(child/30.)]

func grip() -> Vector2:
	return Vector2(-1.85,-cuff*.1)

static func bow(z: float) -> Vector2:
	return Vector2(10.+2.8*cos((z+12.)*PI/12.),z)

func cradle() -> Vector2:
	return bow(-18.+child*.1)

func checkpoint() -> PackedVector2Array:
	if victory:
		return PackedVector2Array([Vector2(-1,EXIT),Vector2(1,EXIT)])
	if stage == 3:
		return PackedVector2Array([Vector2(-2.5,-24),Vector2(2.5,-24)])
	if stage == 2:
		return PackedVector2Array([grip(),MOUTH if nested else cradle()])
	if learned or valves or cuff:
		return PackedVector2Array([grip(),MOUTH])
	return PackedVector2Array([Vector2(-2.5,9),Vector2(2.5,9)])

static func height(p: Vector2) -> float:
	return .13*maxf(0,p.y-3)+1.1*smoothstep(5.,10.,p.x)-.18*maxf(0,-p.y-26)

func valid(p: Vector2, role: int) -> bool:
	var x := absf(p.x)
	if p.y > 3:
		return x <= 4.65 and p.y <= 11
	if p.y < -26:
		return stage == 3 and x <= 4.65 and p.y >= EXIT-2
	if p.x < 0:
		return x >= 1.25 and x <= 4.65
	if role != 1:
		return false
	if p.x >= 1.25 and p.x <= 4.65:
		return true
	if stage < 2:
		return false
	return (absf(p.y+12) <= 1.53 and p.x >= 4 and p.x <= 13.) or (
		p.y >= -19.2 and p.y <= -4.8 and absf(p.x-bow(p.y).x) <= 1.65)

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.12))
	var delta := motion/steps
	for i in steps:
		var across := pos+Vector2(delta.x,0)
		if not role and held:
			across.x = maxf(across.x,minf(pos.x,-3.75))
		if valid(across,role):
			pos = across
		var along := pos+Vector2(0,delta.y)
		if not role and held:
			along.y = clampf(along.y,minf(-24,pos.y),maxf(0,pos.y))
		if valid(along,role):
			pos = along
	return pos

func near_cuff(p: Vector2) -> bool:
	return p.x < -1 and p.distance_to(grip()) <= 1.95

func valve(p: Vector2) -> int:
	if stage < 2:
		if p.distance_to(OLD) < 1.85:
			return 1
		if p.distance_to(YOUNG) < 1.85:
			return 2
	return 0

func sheltered() -> bool:
	return absi(180-child-cuff) > REACH

func can_nest() -> bool:
	return not nested and child >= SPAN-8 and cuff == 60 and not held

func at_nest(p: Vector2) -> bool:
	return can_nest() and p.distance_to(bow(-6)) <= 2.1 and (leading or p.distance_to(cradle()) <= 2.1)

func interact(role: int, players: PackedVector2Array) -> bool:
	if stage == 3:
		return false
	var p := players[role]
	if role == 0:
		if not held and not near_cuff(p):
			return false
		held = not held
		if not held:
			cuff = roundi(cuff/60.)*60
	elif stage < 2:
		var bit := valve(p)
		if not bit:
			return false
		valves ^= bit
	elif not nested and (leading or p.distance_to(cradle()) <= 2.1):
		if at_nest(p):
			nested = true
			child = SPAN
			leading = false
		else:
			leading = not leading
	else:
		return false
	# Neither closing a sleeping valve nor moving past a nursery erases
	# its first independent contraction. Joining the two inflates the bow.
	if not held:
		if stage == 0 and ((valves == 1 and cuff == 60) or (valves == 2 and cuff == 180)):
			learned |= valves
			if learned == 3:
				stage = 1
		if stage == 1 and valves == 3 and cuff == 120:
			stage = 2
		if nested and cuff == 240:
			stage = 3
	return true

func tick(players: PackedVector2Array) -> void:
	if held:
		cuff = clampi(roundi(-10*players[0].y),0,240)
	if leading:
		# The animal follows a beckoning hand only as far as warm tissue.
		# Neither walking ahead nor drawing the cuff back drags it away.
		var target := clampi(roundi(180+10*players[1].y),0,SPAN)
		if players[1].distance_to(cradle()) <= 2.8 and not sheltered():
			child = clampi(target,180-cuff-REACH,180-cuff+REACH)
	if stage == 3 and maxf(players[0].y,players[1].y) <= EXIT+1:
		victory = true

# The order is free. If a chamber is already open, tend it first.
func next_valves() -> int:
	if stage == 1:
		return 3
	if learned:
		return 3 ^ learned
	return 2 if valves == 2 or cuff == 180 else 1

func target_cuff() -> int:
	if stage == 0:
		return 60 if next_valves() == 1 else 180
	if stage == 1:
		return 120
	if nested:
		return 240
	return 180-child

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var aim := p
	var use := false
	if role == 1 and nested and p.x > 4:
		if p.x > 6. and absf(p.y+12) > 1.53 or p.x >= 9.5 and absf(p.y+12) > .45:
			aim = bow(move_toward(p.y,-12.,1.25))
		else:
			aim = MOUTH
	elif stage == 3:
		aim = Vector2(2.6 if role else -2.6,EXIT)
	elif role == 0:
		var goal := target_cuff()
		aim = Vector2(-2.2,-goal*.1) if held else grip()
		if not held:
			if can_nest() or (cuff == goal and stage < 2 and valves != next_valves()):
				return Vector3.ZERO
			use = p.distance_to(aim) < .45
		elif absi(cuff-goal) <= 4:
			use = stage < 2 or nested or child >= SPAN-8
			if not use:
				return Vector3.ZERO
	elif stage < 2:
		var change := valves ^ next_valves()
		if not change:
			return Vector3.ZERO
		aim = Vector2(3.6,-6 if change & 1 else -18)
		use = p.distance_to(aim) < .42
	elif nested:
		aim = MOUTH
	elif p.x < 10.5 and p.y > -14 and p.y < -10:
		aim = MOUTH if p.x < 5 and absf(p.y+12) > .45 else bow(-12)
	elif p.x < 6:
		aim = MOUTH
	else:
		var z := cradle().y
		if leading and not sheltered() and p.distance_to(cradle()) < 1.6:
			z = minf(-6,z+1.25)
		aim = bow(move_toward(p.y,z,1.25))
		use = (not leading and p.distance_to(cradle()) < .6) or (can_nest() and p.distance_to(bow(-6)) < .6)
	if use:
		return Vector3(0,0,1)
	var direction := p.direction_to(aim) if p.distance_to(aim) > .12 else Vector2.ZERO
	return Vector3(direction.x,direction.y,0)
