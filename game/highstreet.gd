extends "res://city.gd"

const HINGE := Vector2(-8,21)
const LINE := Vector2(-17,21)
const CLEWS := [Vector2(-14,11),Vector2(-2,11)]
const POSTS := [Vector2i(-3,0),Vector2i(-3,-1),Vector2i(-2,1),Vector2i(-2,-5)]
const PIPE := Vector2(.5,9.5)
const DRUM := Vector2(-10,9.5)
const PUMP := Vector2(8,3)
const WIND := 52
var angle := 0
var swinging := 0

func _init() -> void:
	pose = Vector3i(-4,0,0)
	pages = [Vector2(-16,12.6),Vector2(4.5,12.5),Vector2(-8,27)]

func snapshot() -> PackedInt32Array:
	var state := super.snapshot()
	state.append_array([angle,swinging])
	return state

func apply(state: PackedInt32Array) -> void:
	super.apply(state)
	angle = state[10]
	swinging = state[11]

func save_state() -> PackedInt32Array:
	var state := super.save_state()
	state[11] = 0
	if state[2] == goal.x and state[3] == goal.y:
		state[0] = maxi(2,stage)
	return state

func checkpoint() -> PackedVector2Array:
	if victory:
		return PackedVector2Array([PUMP,PUMP+Vector2.DOWN])
	if stage >= 2:
		return PackedVector2Array([Vector2(3.4,9),Vector2(4.6,9)])
	if stage:
		return PackedVector2Array([HINGE,CLEWS[int(angle>0)]])
	return PackedVector2Array([Vector2(-9,30),Vector2(-7,30)])

static func height(p: Vector2) -> float:
	return FLOOD+.32*maxf(0,p.y-23)

func tip() -> Vector2:
	return Vector2(-8+6*angle,11)

func valid(p: Vector2, role: int) -> bool:
	if absf(p.x+8)<=2.3 and p.y>=19 and p.y<=31.5:
		return true
	if role and ((absf(p.y-21)<.84 and p.x>=-17.8 and p.x<=-8) or
			(absf(p.x+17)<.84 and p.y>=11 and p.y<=21)):
		return true
	if stage and Geometry2D.get_closest_point_to_segment(p,HINGE,tip()).distance_to(p)<1.21:
		return true
	if p.y>=8.55 and p.y<=13.45 and p.x>=-17.8 and p.x<=5.6:
		return role or p.y>=10.84 or p.x< -3.2 or p.x>2.85
	if stage>=2:
		return (absf(p.x-4)<1. and p.y>=-.9 and p.y<9) or (
			p.x>=4 and p.x<=9.15 and absf(p.y-3)<1.2)
	return false

static func clear_cell(x: int, z: int) -> bool:
	if x< -5 or x>0 or z< -5 or z>0:
		return false
	for post: Vector2i in POSTS:
		if x==post.x and absi(z-post.y)<=1:
			return false
	return true

# The bridle adds one row of drift per column. A diagonal needs both
# shoulders clear as the long rectangular hull sweeps across the corner.
func travel(p: Vector3i, direction: int, trim: int) -> Vector3i:
	var x := p.x+direction
	var z := p.y+direction*trim
	if clear_cell(x,z) and clear_cell(p.x,z) and clear_cell(x,p.y):
		return Vector3i(x,z,0)
	return INVALID

func handle(p: Vector2, role: int) -> int:
	if stage==0:
		for side: int in [-1,1]:
			var grip: Vector2 = CLEWS[int(side>0)] if role else HINGE+Vector2(side*2,0)
			if p.distance_to(grip)<1.32:
				return side
	elif stage==1:
		for setting: int in [-1,0,1]:
			if not role and not setting:
				continue
			var grip := PIPE+Vector2(setting*2,0) if role else DRUM+Vector2(setting*1.8,0)
			if p.distance_to(grip)<.96:
				return setting
	return REST

func interact(role: int, players: PackedVector2Array) -> bool:
	if victory or clock or swinging:
		return false
	var p := players[role]
	var page := recording(p)
	if page>=0:
		return read(page)
	var setting := handle(p,role)
	if setting==REST:
		return false
	if not stage:
		if role:
			if angle!=setting:
				return false
			stage = 1
		else:
			if setting==angle:
				return false
			swinging = WIND*(setting-angle)
			angle = setting
		return true
	if role:
		if helm==setting:
			return false
		helm = setting
		blocked = 0
		return true
	return push(setting,players)

func tick(players: PackedVector2Array) -> void:
	swinging -= signi(swinging)
	advance(players,false)
	if pose==goal:
		stage = maxi(stage,2)
		if players[0].x>6 or players[1].x>6:
			stage = 3
		if players[0].x>7 and players[1].x>7:
			victory = true

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	if stage==0:
		if not role:
			return walk(p,HINGE+Vector2.LEFT*2,angle==0)
		if p.y>13.1:
			if p.x> -15 and p.y>22:
				return walk(p,HINGE)
			return walk(p,LINE if p.x> -16.6 else Vector2(-17,11))
		return walk(p,CLEWS[int(angle>0)],angle!=0 and not swinging)
	if p.y>13.1:
		if p.y>22 or (p.y>20 and absf(p.x+8)>1.1):
			return walk(p,HINGE)
		return walk(p,tip())
	if stage==1:
		var next := plan()
		var target := PIPE+Vector2(next.y*2,0) if role else DRUM+Vector2(next.x*1.8,0)
		if p.y>10.6 and absf(p.x-target.x)>.35:
			return walk(p,Vector2(target.x,11.7))
		return walk(p,target,not clock and (helm!=next.y if role else helm==next.y))
	if p.x<3 and p.y<10.9:
		return walk(p,Vector2(p.x,11.6))
	if p.y>=8.5 and absf(p.x-4)>.3:
		return walk(p,Vector2(4,11.6))
	if p.y>3.25:
		return walk(p,LANDING)
	return walk(p,PUMP)
