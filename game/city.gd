extends RefCounted

# Market grid in metres. A pose is (column, row, clockwise quarter turns).
# Both visits use the same keel, landing and waterline.
const STEP := 3.
const FLOOD := 10.
const LANDING := Vector2(4,3)
const STAIR := Vector2(14,3)
const RADIUS := 6.
const ARC := PI*1.5
const REST := 2
const INVALID := Vector3i(99,99,99)
const DIR := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const SLIDE := 64
const TURN := 132
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var pose := Vector3i.ZERO
var helm := REST
var stroke := 0
var clock := 0
var blocked := 0
var records := 0
var pages: Array[Vector2] = []
var goal := Vector3i.ZERO
var route := {}
var riders := PackedVector2Array([Vector2.ZERO,Vector2.ZERO])

static func center(p: Vector3i) -> Vector2:
	return LANDING+Vector2(p.x,p.y)*STEP

static func stair(t: float) -> Vector2:
	return STAIR+Vector2.LEFT.rotated(t*ARC)*RADIUS

static func fraction(p: Vector2) -> float:
	return fposmod((p-STAIR).angle()-PI+.24,TAU)/ARC-.24/ARC

static func on_stair(p: Vector2) -> bool:
	return absf(p.distance_to(STAIR)-RADIUS)<1.24 and absf(fraction(p)-.5)<.535

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),pose.x,pose.y,pose.z,helm,stroke,clock,blocked,records])

func apply(state: PackedInt32Array) -> void:
	stage = state[0]
	victory = bool(state[1])
	pose = Vector3i(state[2],state[3],state[4])
	helm = state[5]
	stroke = state[6]
	clock = state[7]
	blocked = state[8]
	records = state[9]

func save_state() -> PackedInt32Array:
	# A push is atomic. Resume on firm ground at its destination.
	var state := snapshot()
	if clock:
		var end := travel(pose,stroke,helm)
		state[2] = end.x
		state[3] = end.y
		state[4] = end.z
		state[6] = 0
		state[7] = 0
	state[8] = 0
	return state

func progress() -> Array:
	return [stage,victory,pose,records]

func valid(_p: Vector2, _role: int) -> bool:
	return false

func move(p: Vector2, motion: Vector2, role: int) -> Vector2:
	var count := maxi(1,ceili(motion.length()/.1))
	for i in count:
		var x := p+Vector2(motion.x/count,0)
		if valid(x,role):
			p = x
		var z := p+Vector2(0,motion.y/count)
		if valid(z,role):
			p = z
	return p

func recording(p: Vector2) -> int:
	for i in pages.size():
		if p.distance_to(pages[i]) < 1.22:
			return i
	return -1

func read(page: int) -> bool:
	if records & (1<<page):
		return false
	records |= 1<<page
	return true

func travel(_p: Vector3i, _push: int, _wheel: int) -> Vector3i:
	return INVALID

# Reverse search from the berth. Inverting a push keeps the wheel setting.
# The same graph supplies one live suggestion after any number of detours.
func plan() -> Vector2i:
	if route.is_empty():
		var queue := [goal]
		route[goal] = Vector2i.ZERO
		while not queue.is_empty():
			var end: Vector3i = queue.pop_front()
			for push: int in [1,-1]:
				for wheel: int in [0,-1,1]:
					var p := travel(end,-push,wheel)
					if p != INVALID and not route.has(p):
						route[p] = Vector2i(push,wheel)
						queue.append(p)
	return route.get(pose,Vector2i.ZERO)

func duration() -> int:
	return TURN if pose.z != travel(pose,stroke,helm).z else SLIDE

func phase() -> float:
	return smoothstep(0,1,1.-float(clock)/duration()) if clock else 0.

func bearing() -> float:
	return pose.z*PI/2

func origin() -> Vector2:
	if not clock:
		return center(pose)
	return center(pose).lerp(center(travel(pose,stroke,helm)),phase())

func aboard(offset: Vector2) -> Vector2:
	return origin()+offset.rotated(bearing())

func local(p: Vector2) -> Vector2:
	return (p-origin()).rotated(-bearing())

func push(direction: int, players: PackedVector2Array) -> bool:
	if not direction or helm == REST or clock:
		return false
	if travel(pose,direction,helm) == INVALID:
		blocked = direction*48
		return false
	blocked = 0
	for role in 2:
		riders[role] = local(players[role])
	stroke = direction
	clock = duration()
	return true

func advance(players: PackedVector2Array, carry: bool) -> void:
	blocked -= signi(blocked)
	if not clock:
		return
	clock -= 1
	if not clock:
		pose = travel(pose,stroke,helm)
		stroke = 0
	if carry:
		for role in 2:
			players[role] = aboard(riders[role])

static func walk(p: Vector2, target: Vector2, use := false) -> Vector3:
	if p.distance_to(target) < .16:
		return Vector3(0,0,int(use))
	var d := p.direction_to(target)
	return Vector3(d.x,d.y,0)
