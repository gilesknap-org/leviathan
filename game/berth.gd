extends RefCounted

# The lamp, skiff and projection plane are equally spaced in the optical
# model. The central slip faces in, so its wake opens the wrong way.
const PITCH := 2.2
const TRACK := [3.15,.52]
const NAMES := ["Library","Stair","Glass","Kite","Lock"]
const LIBRARY := -2
const STAIR := -1
const KITE := 1
const WAKE := 1
const SCAR := 2
const REPLAY := 840
const EXIT := Vector2(7.45,-8)
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var slots := PackedInt32Array([0,0])
var held := 0
var evidence := 0
var elapsed := 0
var reflected := false

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),slots[0],slots[1],held,evidence,elapsed,int(reflected)])

func apply(state: PackedInt32Array) -> void:
	stage = clampi(state[0],0,3)
	victory = stage == 3 and state[1] != 0
	for role in 2:
		slots[role] = clampi(state[2+role],-2,2)
	held = state[4] & 3
	evidence = state[5] & 3
	elapsed = clampi(state[6],0,REPLAY)
	reflected = bool(state[7]) and aligned() and slots[0] == STAIR and not held
	if stage == 3:
		evidence = 3
		held = 0
		if victory:
			elapsed = REPLAY
	else:
		stage = (evidence & WAKE) + (evidence >> 1)
		elapsed = 0

# Loading parks both carriages. Begin an interrupted exposure again so a
# returning pair never misses the last part of the recording.
func save_state() -> PackedInt32Array:
	var state := snapshot()
	state[4] = 0
	if elapsed < REPLAY:
		state[6] = 0
	return state

func progress() -> Array:
	return [stage,victory,evidence,held,elapsed == REPLAY]

func checkpoint() -> PackedVector2Array:
	if victory:
		return PackedVector2Array([EXIT+Vector2.LEFT*.5,EXIT+Vector2.RIGHT*.5])
	if stage == 3:
		return PackedVector2Array([Vector2(0,3.85),Vector2(0,.9)])
	if not evidence and slots[0] == 0 and slots[1] == 0:
		return PackedVector2Array([Vector2(-1.25,8),Vector2(1.25,8)])
	return PackedVector2Array([Vector2(slots[0]*PITCH,3.9),Vector2(slots[1]*PITCH,1.02)])

static func height(p: Vector2) -> float:
	return .38*clampf(p.y-2,0,2)+.24*minf(0,p.y+2)

func valid(p: Vector2, role: int) -> bool:
	if absf(p.x) > 8.65 or p.y > 10:
		return false
	if p.y >= 2.2:
		return true
	# A 1.34 m clearance beneath the quay. Keep the return route open.
	if role == 1 and absf(p.x) <= 5.32 and p.y >= -.45:
		return true
	return p.x >= 6.36 and p.y >= (-9. if elapsed == REPLAY else -1.6)

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var count := maxi(1,ceili(motion.length()/.14))
	var step := motion/count
	for i in count:
		var across := pos+Vector2(step.x,0)
		if valid(across,role):
			pos = across
		var along := pos+Vector2(0,step.y)
		if valid(along,role):
			pos = along
	return pos

static func on_track(p: Vector2, role: int) -> bool:
	return absf(p.x) < 5.4 and absf(p.y-TRACK[role]) < 1.08

func near(p: Vector2, role: int) -> bool:
	return on_track(p,role) and absf(p.x-slots[role]*PITCH) < 1.27

func plate(p: Vector2, role: int) -> bool:
	return stage == 2 and not held and aligned() and on_track(p,role) and absf(p.x) < .9

func interact(role: int, players: PackedVector2Array) -> bool:
	if stage == 3:
		return false
	if plate(players[role],role):
		if not plate(players[1-role],1-role):
			return false
		if slots[0] == KITE:
			stage = 3
		elif not reflected:
			reflected = true
		else:
			return false
		return true
	var bit := 1<<role
	if held & bit:
		held &= ~bit
	elif near(players[role],role):
		held |= bit
		reflected = false
	else:
		return false
	return true

func offset() -> int:
	return 2*slots[0]-slots[1]

func aligned() -> bool:
	return slots[0] != 0 and offset() == 0

func raking() -> bool:
	return slots[0] == LIBRARY and slots[1] == LIBRARY

func tick(players: PackedVector2Array) -> void:
	if stage == 3:
		elapsed = mini(REPLAY,elapsed+1)
		if elapsed == REPLAY and maxf(players[0].y,players[1].y) <= EXIT.y+.5:
			victory = true
		return
	for role in 2:
		if not held & (1<<role):
			continue
		var p := players[role]
		if not on_track(p,role):
			held &= ~(1<<role)
		else:
			slots[role] = clampi(roundi(p.x/PITCH),-2,2)
	if held:
		return
	if raking():
		evidence |= SCAR
	if aligned():
		evidence |= WAKE
	stage = (evidence & WAKE) + (evidence >> 1)

# Either investigation can come first. Offer a nearby exposure while the
# witness marks are still unknown. The hint and probes use the same geometry.
func goal(role: int) -> int:
	if evidence == WAKE:
		return LIBRARY
	if evidence & SCAR:
		return KITE*(role+1)
	return (STAIR if slots[0]+slots[1] <= 0 else KITE)*(role+1)

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := Vector2(slots[role]*PITCH,TRACK[role])
	var use := false
	if stage == 3:
		if elapsed < REPLAY or victory:
			return Vector3.ZERO
		target = EXIT
		if p.x < 6.36 and p.y < 2.5:
			target = Vector2(p.x,3)
		elif p.x < 6.5:
			target = Vector2(EXIT.x,3)
	elif p.y < 2.2 and p.x > 6:
		target = Vector2(p.x,3)
	elif stage == 2 and not held and aligned() and slots[0] == KITE:
		target.x = 0
		use = plate(players[1-role],1-role)
	elif held & (1<<role):
		target.x = goal(role)*PITCH
		use = true
	elif slots[role] == goal(role):
		return Vector3.ZERO
	else:
		if role == 1 and p.y >= 2.2 and absf(p.x) > 5.2:
			target.y = 3
		else:
			use = true
	if p.distance_to(target) < .24:
		return Vector3(0,0,float(use))
	var direction := p.direction_to(target)
	return Vector3(direction.x,direction.y,0)
