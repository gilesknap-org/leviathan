extends RefCounted

# A signed turn counts eighths walked from the front seam. Positive leaves
# towards the mast side (clockwise seen from above). Both reels move one shuttle.
enum { FREE, HELD, CLIPPED }
const AXLES := [Vector2(-4.3,0), Vector2(4.3,0)]
const HARP := Vector2(0,-14)
const DECKS := [Vector3(-4.3,0,6.5), Vector3(4.3,0,6.5), Vector3(0,5,5.6),
	Vector3(0,-5,4.4), Vector3(0,-14,9.8)]
const LINTEL := 1.34
const EIGHTH := TAU/8.
const START := [8,-8]
const RADIUS := [[3.,2.1],[4.45,2.1]]
const REACH := 1.06
const SIDE := [-1,1]
const HAUL := 4.0

# The shuttle runs between the two posts, then down the harp. A crossbar
# spans the seam above row x, except for the opening in columns y through z.
# The two windings already encode its position, including in earlier saves.
const BARS := [
	[Vector3i(2,1,3),Vector3i(4,5,7),Vector3i(6,2,4),Vector3i(8,6,8)],
	[Vector3i(1,1,3),Vector3i(2,4,6),Vector3i(3,1,3),Vector3i(4,6,8)]
]
const TILT := 3

var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var turns := PackedInt32Array(START)
var hands := PackedInt32Array([FREE,FREE])
var snag := PackedInt32Array([0,0])
var spread := PackedInt32Array([0,0])

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),turns[0],turns[1],hands[0],hands[1],
		spread[0],spread[1],snag[0],snag[1]])

func progress() -> Array:
	return [stage,victory,turns[0],turns[1],spread[0],spread[1]]

func save_state() -> PackedInt32Array:
	var state := snapshot()
	state[8] = 0
	state[9] = 0
	return state

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	turns = state.slice(2,4)
	hands = state.slice(4,6)
	spread = state.slice(6,8)
	snag = state.slice(8,10)

static func height(_p: Vector2) -> float:
	return 0.

func center(role: int) -> Vector2:
	return AXLES[role] if stage == 0 else HARP

func stop(role: int, turn: int) -> Vector2:
	return center(role)+Vector2.DOWN.rotated(turn*EIGHTH)*RADIUS[mini(stage,1)][role]

static func rail(role: int, step: int) -> Vector2:
	return HARP+Vector2(SIDE[role]*(4.4+HAUL*step/8.),0)

static func exit_point(role: int) -> Vector2:
	return HARP+Vector2(SIDE[role]*1.3,-7.5)

func checkpoint() -> PackedVector2Array:
	var points := PackedVector2Array()
	for role in 2:
		if stage == 3:
			points.append(exit_point(role) if victory else rail(role,8))
		elif stage == 2:
			# Face the parked grip from within reach, clear of Robot's eyes.
			points.append(rail(role,spread[role])+Vector2.DOWN*.8)
		elif hands[role] != FREE:
			points.append(grip(role))
		elif turns[role] != (START[role] if stage == 0 else 0):
			points.append(grip(role)+Vector2.DOWN*.68)
		elif stage == 0:
			points.append(Vector2(2.5*SIDE[role],8))
		else:
			points.append(Vector2(SIDE[role]*1.25,-6))
	return points

static func floor_at(p: Vector2, role: int) -> bool:
	if p.distance_to(AXLES[0]) < 1.24 or p.distance_to(AXLES[1]) < (3.54 if role == 0 else 1.22):
		return false
	if p.distance_to(HARP) < (3.54 if role == 0 else 1.22):
		return false
	for deck: Vector3 in DECKS:
		if p.distance_to(Vector2(deck.x,deck.y)) <= deck.z-.36:
			return true
	return false

# Only tick advances the seam. Even with a partner offline or a large predicted
# motion the hand cannot skip a notch. The dead band prevents chatter on a seam.
func offset(role: int, p: Vector2) -> float:
	return (stop(role,turns[role])-center(role)).angle_to(p-center(role))/EIGHTH

func move(p: Vector2, motion: Vector2, role: int) -> Vector2:
	if hands[role] == HELD:
		if stage == 2:
			var along: float = (p.x+motion.x)*SIDE[role]
			var x := absf(rail(role,spread[role]).x)
			return Vector2(SIDE[role]*clampf(along,maxf(4.4,x-.45),minf(4.4+HAUL,x+.45)),
				HARP.y+clampf(p.y+motion.y-HARP.y,-.85,.85))
		var radius: float = RADIUS[stage][role]
		var d := p-center(role)+motion.limit_length(1.)
		var angle := clampf(offset(role,center(role)+d),-.88,.88)
		return center(role)+Vector2.DOWN.rotated((turns[role]+angle)*EIGHTH)*clampf(d.length(),radius-.68,radius+.68)
	var steps := maxi(1,ceili(motion.length()/.14))
	var delta := motion/steps
	for i in steps:
		var across := p+Vector2(delta.x,0)
		if floor_at(across,role):
			p = across
		var along := p+Vector2(0,delta.y)
		if floor_at(along,role):
			p = along
	return p

func slack() -> int:
	return (16 if stage == 0 else 12)-absi(turns[0])-absi(turns[1])

# Human pays out at the mast. Robot takes over below the harp.
func shuttle() -> Vector2i:
	if stage == 0:
		return Vector2i(8-absi(turns[1]),8-absi(turns[0]))
	return Vector2i(absi(turns[0]),mini(4,absi(turns[1])))

func opening(row: int) -> Vector2i:
	for bar: Vector3i in BARS[stage]:
		if row == bar.x:
			return Vector2i(bar.y,bar.z)
	return Vector2i(0,8)

func fits(role: int, turn: int) -> bool:
	if absi(turn) > 8 or absi(turn)-absi(turns[role]) > slack():
		return false
	if stage == 0 and turns[role] == 0 and turn*START[role] < 0:
		return false
	if role != stage:
		return true
	# Earlier inner reels could go past half a turn. Let them wind back.
	if stage == 1 and maxi(absi(turn),absi(turns[role])) > 4:
		return absi(turn) < absi(turns[role])
	var pos := shuttle()
	var row := 8-absi(turn) if stage == 0 else absi(turn)
	var gap := opening(maxi(pos.y,row))
	return pos.x >= gap.x and pos.x <= gap.y

func crossed() -> bool:
	return turns[0]*turns[1] < 0

func at_clip(role: int) -> bool:
	return turns[role] == 0 if stage == 0 else absi(turns[role]) == (8 if role == 0 else 4)

func grip(role: int) -> Vector2:
	return rail(role,spread[role]) if stage == 2 else stop(role,turns[role])

func can_take(role: int, p: Vector2) -> bool:
	return stage < 3 and p.distance_to(grip(role)) <= REACH and (stage == 2 or absf(offset(role,p)) < .6)

# The entire buckle sector accepts a carried line, even at its outer rim.
func can_clip(role: int, p: Vector2) -> bool:
	return at_clip(role) and absf(offset(role,p)) < .65

func interact(role: int, players: PackedVector2Array) -> bool:
	if stage >= 3:
		return false
	if hands[role] != HELD:
		if not can_take(role,players[role]):
			return false
		hands[role] = HELD
		return true
	snag[role] = 0
	if stage != 2 and can_clip(role,players[role]):
		hands[role] = CLIPPED
		if hands[1-role] == CLIPPED and (stage == 0 or crossed()):
			stage += 1
			hands.fill(FREE)
			snag.fill(0)
	else:
		# A parked handle keeps the load. Winding back retraces a move.
		hands[role] = FREE
	return true

func tick(players: PackedVector2Array) -> void:
	if stage == 3:
		if players[0].distance_to(HARP+Vector2.UP*7.5) < 2.55 and players[1].distance_to(HARP+Vector2.UP*7.5) < 2.55:
			victory = true
		return
	for role in 2:
		if hands[role] != HELD:
			continue
		if stage == 2:
			var length: float = SIDE[role]*players[role].x-4.4
			var diff := length*8/HAUL-spread[role]
			snag[role] = 0
			if absf(diff) >= .65:
				var step := int(signf(diff))
				if (spread[role]-spread[1-role])*step < TILT:
					spread[role] = clampi(spread[role]+step,0,8)
				else:
					snag[role] = step
			if spread[0] == 8 and spread[1] == 8:
				stage = 3
				hands.fill(FREE)
			continue
		var delta := offset(role,players[role])
		snag[role] = 0
		if absf(delta) >= .65:
			var next := turns[role]+int(signf(delta))
			if fits(role,next):
				turns[role] = next
			else:
				snag[role] = int(signf(delta))

# Keep a chosen handedness. The other end can always retrace until enough
# slack is available. Both mirror images are load bearing.
func goal(role: int) -> int:
	if stage == 0:
		return 0
	var winding := -signi(turns[1]) if turns[1] else (signi(turns[0]) if turns[0] else 1)
	return winding*(8 if role == 0 else -4)

func direction(role: int) -> int:
	var target := goal(role)
	if stage < 2 and role != stage:
		var pos := shuttle()
		var column := 8
		for bar: Vector3i in BARS[stage]:
			if bar.x > pos.y:
				if bar.z < 8:
					column = clampi(pos.x,bar.y,bar.z)
				break
		if stage == 0:
			target = (8-column)*(1 if turns[1] > 0 else -1)
		else:
			target = column*signi(target)
	return signi(target-turns[role])

# Used only by unattended clients to approach a grip on the open deck.
var paths := [null,null]
func approach(p: Vector2, target: Vector2, role: int) -> Vector2:
	if not paths[role]:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(-25,-48,51,71)
		grid.cell_size = Vector2.ONE*.5
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for x in range(-25,26):
			for y in range(-48,23):
				grid.set_point_solid(Vector2i(x,y),not floor_at(Vector2(x,y)*.5,role))
		paths[role] = grid
	var grid: AStarGrid2D = paths[role]
	var first := Vector2i((p*2).round())
	if grid.is_point_solid(first):
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if not grid.is_point_solid(first+d):
				first += d
				break
	var path := grid.get_point_path(first,Vector2i((target*2).round()))
	return path[1] if path.size() > 2 else target

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := exit_point(role)
	if stage == 3:
		if p.distance_to(target) < .4:
			return Vector3.ZERO
		target = approach(p,target,role)
	elif hands[role] != HELD:
		if stage < 2 and hands[role] == CLIPPED and direction(role) == 0:
			return Vector3.ZERO
		if stage == 2 and spread[role] == 8:
			return Vector3.ZERO
		target = grip(role)
		if p.distance_to(target) < .45:
			return Vector3(0,0,1)
		target = approach(p,target,role)
	elif stage == 2:
		target = rail(role,8)
	else:
		var step := direction(role)
		if not step and can_clip(role,p):
			return Vector3(0,0,1)
		if step and not fits(role,turns[role]+step):
			return Vector3.ZERO
		target = stop(role,turns[role]+step)
		if not step and p.distance_to(target) < .14:
			return Vector3.ZERO
	var motion := p.direction_to(target)
	return Vector3(motion.x,motion.y,0)
