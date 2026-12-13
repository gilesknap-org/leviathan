extends RefCounted

# Two perpendicular soundings over a bed of nine closed folds. The outer
# rail measures x, the bone canal measures z. The third rail carries felt.
enum { HORN, CANAL, FELT }
const NONE := -1
const STEP := 6.
const RIM := 14.
const END := 11.2
const HALF := 1.45
const JOINT := 11.
const ECHO := Vector2i(0,1)
const TAPE := Vector2i(2,0)
const BIRD := Vector2i(1,2)
const PULSES := [3,1,2] # Bell order along the horn rail.
const FOLD := Vector2(6,-6)
const EXIT := Vector2(-21,-6)

var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var pins := PackedInt32Array([NONE,NONE])
var felt := NONE

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),pins[0],pins[1],felt])

func apply(state: PackedInt32Array) -> void:
	if state.size() != 5:
		return
	stage = clampi(state[0],0,3)
	victory = stage == 3 and state[1] == 1
	pins = state.slice(2,4)
	for i in 2:
		if pins[i] < NONE or pins[i] > 2:
			pins[i] = NONE
	felt = state[4] if stage and state[4] in [0,1,2] else NONE
	if stage >= 2:
		felt = ECHO.x
		pins = PackedInt32Array([TAPE.x,TAPE.y])

func progress() -> Array:
	return [stage,victory]

static func axis(index: int) -> float:
	return (index-1)*STEP

static func arc(t: float) -> float:
	return RIM-.025*t*t

static func rail(which: int, t: float) -> Vector2:
	if which == CANAL:
		return Vector2(arc(t),t)
	return Vector2(t,arc(t)*(1 if which == HORN else -1))

static func stop(which: int, index: int) -> Vector2:
	return rail(which,axis(index))

static func height(p: Vector2) -> float:
	# The upper coil falls into the bone along its outside bend.
	return 2.6*smoothstep(-6,10,p.y)*(1.-smoothstep(8,12,p.x)*(1.-smoothstep(6,11,p.y)))

func checkpoint() -> PackedVector2Array:
	if victory:
		return PackedVector2Array([EXIT+Vector2.UP*.7,EXIT+Vector2.DOWN*.7])
	if stage == 3:
		return PackedVector2Array([FOLD+Vector2.DOWN,FOLD+Vector2.RIGHT])
	if stage == 2:
		return PackedVector2Array([stop(HORN,TAPE.x),stop(CANAL,TAPE.y)])
	if stage == 1:
		return PackedVector2Array([stop(HORN,maxi(0,pins[0])),
			stop(FELT,1) if felt == NONE else stop(CANAL,1)])
	return PackedVector2Array([rail(HORN,3),rail(HORN,7)])

static func on_rail(p: Vector2, which: int) -> bool:
	var t := p.y if which == CANAL else p.x
	var low := -END if which == CANAL else -9.
	return t >= low and t <= END and p.distance_to(rail(which,t)) <= HALF

func valid(p: Vector2, role: int) -> bool:
	if on_rail(p,HORN) and (role==1 or p.y>=10.4):
		return true
	if role == 1:
		if on_rail(p,CANAL) and (stage>0 or p.y >= -9.2):
			return true
		if stage >= 1 and on_rail(p,FELT):
			return true
	if stage >= 2:
		if absf(p.x-FOLD.x) <= HALF and p.y >= FOLD.y and p.y <= arc(p.x):
			return true
		if absf(p.y-FOLD.y) <= HALF and p.x <= (arc(p.y) if role else 9.2):
			return p.x >= (EXIT.x-1 if stage == 3 else FOLD.x-HALF)
	return false

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1,ceili(motion.length()/.14))
	var delta := motion/steps
	for i in steps:
		var across := pos+Vector2(delta.x,0)
		if valid(across,role):
			pos = across
		var along := pos+Vector2(0,delta.y)
		if valid(along,role):
			pos = along
	return pos

func caught() -> int:
	return PULSES[felt] if stage==1 and felt!=NONE else 0

# The horn can pick out quiet sounds straight away. In the narrow canal
# the heavy return masks them until Robot finds the right shutter.
func count_at(role: int, index: int) -> int:
	if index == NONE or stage >= 2:
		return 0
	if index == ECHO[role]:
		return 0 if felt == ECHO.x else PULSES[ECHO.x]
	if stage == 0 or (role == 1 and felt != ECHO.x):
		return 0
	if index == BIRD[role]:
		return 0 if felt == BIRD.x else PULSES[BIRD.x]
	return PULSES[TAPE.x] if index == TAPE[role] and felt != TAPE.x else 0

static func socket(p: Vector2, which: int) -> int:
	if on_rail(p,which):
		for i in 3:
			if p.distance_to(stop(which,i)) <= 1.92:
				return i
	return NONE

func crossing() -> Vector2i:
	return Vector2i(pins[0],pins[1])

func interact(role: int, players: PackedVector2Array) -> bool:
	if stage >= 2:
		return false
	var p := players[role]
	var panel := socket(p,FELT)
	if stage == 1 and role == 1 and panel != NONE:
		felt = NONE if panel == felt else panel
		# A ripple dies away, but a parked horn keeps listening. Human
		# can find a bearing while Robot is still trying shutters.
		pins[1] = NONE
		return true
	var index := socket(p,role)
	if index == NONE:
		return false
	pins[role] = NONE if pins[role] == index else index
	if stage == 0 and crossing() == ECHO:
		stage = 1
		pins.fill(NONE)
	elif stage == 1 and felt == ECHO.x and crossing() == TAPE:
		stage = 2
	return true

func tick(players: PackedVector2Array) -> void:
	if stage == 2 and players[0].distance_to(FOLD) < 2 and players[1].distance_to(FOLD) < 2:
		stage = 3
	if not victory and stage == 3 and maxf(players[0].x,players[1].x) <= EXIT.x+1:
		victory = true

# Route around the bends, even after a partial crossing or a wrong sounding.
func probe(role: int, players: PackedVector2Array) -> Vector3:
	if victory:
		return Vector3.ZERO
	var p := players[role]
	var target := FOLD
	var use := false
	if stage < 2:
		var panel := role == 1 and stage == 1 and felt != ECHO.x
		var index := (ECHO if stage == 0 else TAPE)[role]
		if panel:
			target = stop(FELT,ECHO.x)
		elif pins[role] == index:
			return Vector3.ZERO
		else:
			target = stop(role,index)
		use = p.distance_to(target) < .5
		if role == 1:
			if p.y > 11.2 or (p.y > 9 and p.x < 10.6):
				target = rail(HORN,minf(JOINT,p.x+2))
			elif panel and p.y > -10.65:
				target = rail(CANAL,maxf(-JOINT,p.y-2))
			elif panel:
				target = rail(FELT,maxf(-STEP,p.x-2))
			elif p.y < -9 and p.x < 10.65:
				target = rail(FELT,minf(JOINT,p.x+2))
			else:
				target = rail(CANAL,move_toward(p.y,axis(index),2))
		else:
			target = rail(HORN,move_toward(p.x,axis(index),2))
	elif stage == 3 and absf(p.y-FOLD.y) <= HALF:
		target = EXIT
	elif on_rail(p,HORN) and absf(p.x-FOLD.x) > .8:
		target = rail(HORN,move_toward(p.x,FOLD.x,2))
	elif role == 1 and on_rail(p,FELT):
		target = rail(FELT,minf(JOINT,p.x+2)) if p.x<10.6 else rail(CANAL,-9)
	elif role == 1 and on_rail(p,CANAL) and absf(p.y-FOLD.y)>.8:
		target = rail(CANAL,move_toward(p.y,FOLD.y,2))
	if use:
		return Vector3(0,0,1)
	if p.distance_to(target) < .24:
		return Vector3.ZERO
	var direction := p.direction_to(target)
	return Vector3(direction.x,direction.y,0)
