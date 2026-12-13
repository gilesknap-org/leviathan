extends "res://city.gd"

# Each dot is a three metre square. The long blue shop is open to the street.
# North is up, the crane is at the left and the stair lands at the bottom.
const MARKET := [
	"####.....####",
	"####........#",
	"####.......##",
	"####........#",
	"#####.......#",
	"...........##",
	"#######....##",
	"#########..##",
	"#########.###",
	"#########.###",
	"#########.###",
	"#########.###"]
const ENTRY := Vector2(4,9)
const PIER := Vector2(-19,-15)
# Union of cells swept by a right hand quarter circle about the point one
# cell starboard of the forward axle. Hull and clearance half extents 1.32 m and 4.32 m.
# Mirror for port. For reverse, inspect the forward sweep from the other end.
const SWEEP := [
	Vector2i(1,-3),
	Vector2i(-2,-2),Vector2i(-1,-2),Vector2i(0,-2),Vector2i(1,-2),
	Vector2i(-2,-1),Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),
	Vector2i(-2,0),Vector2i(-1,0),Vector2i(0,0),
	Vector2i(-1,1),Vector2i(0,1)]
const ROLLING := 1 << 8
var launch := 0
# A straight ride still commits one square at a time. Join the velocities
# across seams, easing only at departure and when the brake catches.
var rolling := false
var brake := 0

func _init() -> void:
	goal = Vector3i(-8,-5,3)
	pages = [Vector2(16,9),Vector2(-10,-21),Vector2(-1.9,-11.1)]

func snapshot() -> PackedInt32Array:
	var state := super.snapshot()
	# Collision feedback is idle-only. Reuse its wire slot during a ride
	# so old 15-integer checkpoints still load. City.save_state clears it.
	if clock:
		state[8] = brake | (ROLLING if rolling else 0)
	state.append(launch)
	for offset in riders:
		state.append(roundi(offset.x*10000))
		state.append(roundi(offset.y*10000))
	return state

func apply(state: PackedInt32Array) -> void:
	super.apply(state)
	rolling = clock and (state[8] & ROLLING)
	brake = (state[8] & ~ROLLING) if clock else 0
	if clock:
		blocked = 0
	launch = state[10]
	for i in 2:
		riders[i] = Vector2(state[11+2*i],state[12+2*i])/10000.

func save_state() -> PackedInt32Array:
	var state := super.save_state()
	if state[2]==goal.x and state[3]==goal.y and state[4]==goal.z:
		state[0] = 3
	elif state[3]<=-4:
		state[0] = maxi(stage,2)
	if launch:
		state[1] = 1
		state[10] = 0
	return state

func checkpoint() -> PackedVector2Array:
	if victory or launch:
		return PackedVector2Array([PIER,PIER+Vector2.RIGHT])
	if not stage:
		return PackedVector2Array([stair(0),stair(.045)])
	return PackedVector2Array([aboard(Vector2(0,3)),aboard(Vector2.ZERO)])

static func height(p: Vector2) -> float:
	if on_stair(p):
		return FLOOD*(1.-clampf(fraction(p),0,1))
	return 0.

static func street(x: int, z: int) -> bool:
	return x>=-9 and x<=3 and z>=-10 and z<=1 and MARKET[z+10][x+9]=="."

static func clear(p: Vector2) -> bool:
	var cell := Vector2i(((p-LANDING)/STEP).round())
	return street(cell.x,cell.y)

func valid(p: Vector2, role: int) -> bool:
	if clock:
		return false
	if launch or victory:
		return absf(p.y-PIER.y)<1.27 and absf(p.x-PIER.x)<3.4
	if on_stair(p) or (absf(p.y-9)<1.2 and p.x>=3 and p.x<=14):
		return true
	if stage==3 and absf(p.y-PIER.y)<1.27 and absf(p.x-PIER.x)<3.4:
		return true
	if absf(p.x-4)<1.14 and p.y>=7.1 and p.y<=9:
		return true
	if stage==3 and absf(p.x+19)<3.1 and p.y>=-15 and p.y<=-12:
		return role or local(p).y>1.96 or absf(local(p).x)>1.58
	for x: float in [-.29,.29]:
		for z: float in [-.29,.29]:
			if not clear(p+Vector2(x,z)):
				return false
	var d := local(p)
	return role or absf(d.x)>1.58 or d.y>1.96 or d.y< -4.58

func move(p: Vector2, motion: Vector2, role: int) -> Vector2:
	return p if clock else super.move(p,motion,role)

static func rotate_cell(p: Vector2i, d: int) -> Vector2i:
	return p.x*DIR[(d+1)&3]-p.y*DIR[d]

static func pivot(p: Vector3i, wheel: int) -> Vector2:
	return center(p)+Vector2(wheel,-1).rotated(p.z*PI/2)*STEP

func obstruction(p: Vector3i, direction: int, wheel: int) -> Vector2i:
	var cell := Vector2i(p.x,p.y)
	if not wheel:
		var nose: Vector2i = cell+DIR[p.z]*direction*2
		return Vector2i(99,99) if street(nose.x,nose.y) else nose
	var d := p.z
	if direction<0:
		cell += rotate_cell(Vector2i(2*wheel,0),d)
		d = (d-wheel)&3
	for offset: Vector2i in SWEEP:
		var test := cell+rotate_cell(Vector2i(offset.x*wheel,offset.y),d)
		if not street(test.x,test.y):
			return test
	return Vector2i(99,99)

func travel(p: Vector3i, direction: int, wheel: int) -> Vector3i:
	if obstruction(p,direction,wheel).x!=99:
		return INVALID
	var delta: Vector2i = DIR[p.z]*direction
	if wheel:
		delta = DIR[p.z]*2 if direction>0 else DIR[(p.z+1)&3]*wheel*2
	return Vector3i(p.x+delta.x,p.y+delta.y,(p.z+wheel*direction)&3)

# Never carry either rider past a possible turn, even one made in reverse.
# The decision is purely geometric and independent of the hint route.
func can_coast(p: Vector3i, direction: int) -> bool:
	if p==goal or travel(p,direction,0)==INVALID:
		return false
	for d: int in [-1,1]:
		for wheel: int in [-1,1]:
			if travel(p,d,wheel)!=INVALID:
				return false
	return true

func straight_end(direction: int) -> Vector3i:
	var end := travel(pose,direction,0)
	if end!=INVALID and not brake:
		while can_coast(end,direction):
			end = travel(end,direction,0)
	return end

func phase() -> float:
	if helm or not clock:
		return super.phase()
	var t := 1.-float(clock)/SLIDE
	var u := 1.-float(clock)/brake if brake else 0.
	# Hermite ramps. Starting a brake mid-square leaves position and
	# velocity unchanged at the instant either player pulls it.
	return t-(0. if rolling else t*(1.-t)*(1.-t))+u*u*(1.-t)

func bearing() -> float:
	return (pose.z+phase()*stroke*helm)*PI/2

func origin() -> Vector2:
	if not clock or not helm:
		return super.origin()
	var pin := pivot(pose,helm)
	return pin+(center(pose)-pin).rotated(phase()*stroke*helm*PI/2)

func handle(p: Vector2, role: int) -> int:
	if stage==3 or clock or not stage:
		return REST
	var d := local(p)
	if absf(d.x)>1.04:
		return REST
	if not role and d.y>=2.22 and d.y<=3.92:
		return 1 if d.x<0 else -1
	if role and absf(d.y)<2.25:
		return clampi(roundi(d.y/1.5),-1,1)
	return REST

func interact(role: int, players: PackedVector2Array) -> bool:
	if victory or launch:
		return false
	if clock:
		if helm or brake:
			return false
		brake = clock
		return true
	var p := players[role]
	var page := recording(p)
	var setting := handle(p,role)
	if setting==REST:
		return read(page) if page>=0 else false
	if role:
		if setting==helm:
			return false
		helm = setting
		blocked = 0
		return true
	if handle(players[1],1)==REST:
		return false
	return push(setting,players)

func push(direction: int, players: PackedVector2Array) -> bool:
	if not super.push(direction,players):
		return false
	if not helm and not can_coast(travel(pose,stroke,0),stroke):
		brake = SLIDE
	return true

func tick(players: PackedVector2Array) -> void:
	if launch:
		launch -= 1
		victory = not launch
		return
	var coast := stroke if clock==1 and not helm and not brake else 0
	advance(players,true)
	if coast:
		rolling = push(coast,players)
	elif not clock:
		rolling = false
		brake = 0
	if not stage and players[0].x<6 and players[1].x<6:
		stage = 1
	if pose.y<=-4:
		stage = maxi(stage,2)
	if pose==goal and not victory:
		stage = 3
		if maxf(players[0].y,players[1].y)<-14 and maxf(players[0].x,players[1].x)<-15.7:
			launch = 240

func probe(role: int, players: PackedVector2Array) -> Vector3:
	if clock or launch:
		return Vector3.ZERO
	var p := players[role]
	if not stage:
		if on_stair(p) and fraction(p)<.976:
			return walk(p,stair(minf(fraction(p)+.08,1.)))
		return walk(p,ENTRY)
	if stage==3:
		return walk(p,Vector2(p.x,-15))
	if p.y>7.6 and absf(p.x-4)>.32:
		return walk(p,ENTRY)
	var next := plan()
	var target := Vector2(0,next.y*1.5) if role else Vector2(-next.x*.63,3)
	var use := helm!=next.y if role else helm==next.y and handle(players[1],1)!=REST
	return walk(p,aboard(target),use)
