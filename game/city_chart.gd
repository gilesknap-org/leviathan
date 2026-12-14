extends Control

const City = preload("res://city.gd")
const High = preload("res://highstreet.gd")
const Low = preload("res://lowstreet.gd")
const GOLD := Color("ffc66c")
const SEA := Color("58f6d2")
const PAPER := Color("fff3d6")
const WARN := Color("ff7759")
const DEEP := Color("081828")
const WIDTH := 252
const HEIGHT := 332
var game: City
var role: int
var last := []
var push := City.REST
var wheel := City.REST
var testing := false
var origin := Vector2.ZERO
var bearing := 0.
var unit := 18.
var zero := Vector2(177,224)

func refresh(data: City, player: int, positions: PackedVector2Array, boat: Node3D) -> void:
	game = data
	role = player
	var high := data is High
	visible = (data.stage==1 and positions[role].y<14) if high else (
		data.stage in [1,2] and data.local(positions[role]).length()<6.)
	if not visible:
		return
	if high:
		unit = 25.
		zero = Vector2(189,222)
	push = data.stroke if data.clock else data.handle(positions[0],0)
	wheel = data.helm
	# The driver sees the engaged wheel. Robot can test a different
	# setting by walking, without changing the driver's next stroke.
	var test: int = data.handle(positions[1],1)
	testing = role==1 and test!=City.REST and test!=wheel and not data.clock
	if testing:
		wheel = test
	origin = Vector2(boat.position.x,boat.position.z)
	bearing = -boat.rotation.y
	var state := [data.pose,push,wheel,data.clock,testing,origin,bearing]
	if data is Low:
		state.append(data.brake)
	if state!=last:
		last = state
		queue_redraw()

func line(s: String, y: float, ink: Color) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(0,y),s,HORIZONTAL_ALIGNMENT_CENTER,WIDTH,16,ink)

func tile(x: int, z: int, ink: Color) -> void:
	var size_px := Vector2.ONE*(unit-1)
	draw_rect(Rect2(zero+Vector2(x,z)*unit-size_px*.5,size_px),ink)

func hull(p: Vector2, angle: float, ink: Color, solid: bool) -> void:
	var points := PackedVector2Array()
	for q: Vector2 in [Vector2(-.42,1.4),Vector2(-.42,-.98),Vector2(0,-1.44),
			Vector2(.42,-.98),Vector2(.42,1.4),Vector2(-.42,1.4)]:
		points.append(zero+(p+q.rotated(angle))*unit)
	if solid:
		draw_colored_polygon(points,ink)
	draw_polyline(points,ink,2.,true)
	draw_circle(zero+(p+Vector2.UP.rotated(angle)*.8)*unit,3.,DEEP if solid else ink)

# The low rider can scout the available stern swings at the next stop
# while the driver sees the full straight and the stopping outline.
func stern(p: Vector3i, direction: int, turn: int, ink: Color) -> void:
	var pin := (Low.pivot(p,turn)-City.LANDING)/City.STEP
	var arm := Vector2(p.x,p.y)+Vector2.DOWN.rotated(p.z*PI/2)-pin
	for i in 19:
		var q := pin+arm.rotated(direction*turn*PI*i/36.)
		draw_circle(zero+unit*q,1.8,ink)

func _draw() -> void:
	if not visible:
		return
	var high := game is High
	draw_rect(Rect2(0,0,WIDTH,HEIGHT),Color("051522ec"))
	draw_rect(Rect2(0,0,WIDTH,3),SEA if role else GOLD)
	line("PUMP STAIR    /    E" if high else "CANAL    /    W",27,PAPER)
	var colour := Color("215364")
	if high:
		for x in range(-5,1):
			for z in range(-6,2):
				tile(x,z,colour)
		for post: Vector2i in High.POSTS:
			tile(post.x,post.y,Color("ab563e"))
	else:
		for x in range(-9,4):
			for z in range(-10,2):
				if Low.street(x,z):
					tile(x,z,colour)
	hull(Vector2(game.goal.x,game.goal.y),game.goal.z*PI/2,PAPER,false)
	var report := "Choose a line" if high else "Set the wheels"
	var ink := SEA
	if wheel!=City.REST:
		report = "At the winch" if high else "At the handles"
		if push!=City.REST:
			var next := game.travel(game.pose,push,wheel)
			var label := ("East" if push>0 else "West") if high else ("Push" if push>0 else "Reverse")
			if game is Low and not wheel and next!=City.INVALID:
				next = game.straight_end(push)
				var a := zero+unit*(origin-City.LANDING)/City.STEP
				var b := zero+unit*Vector2(next.x,next.y)
				draw_dashed_line(a,b,SEA,2.,5.)
				if role and next!=game.goal:
					for d: int in [-1,1]:
						for w: int in [-1,1]:
							if game.travel(next,d,w)!=City.INVALID:
								stern(next,d,w,SEA if d>0 else GOLD)
			if role and game is Low and wheel:
				stern(game.pose,push,wheel,SEA if next!=City.INVALID else WARN)
			if next!=City.INVALID:
				if not high and wheel and not role:
					var pin := (Low.pivot(game.pose,wheel)-City.LANDING)/City.STEP
					var arm := Vector2(game.pose.x,game.pose.y)-pin
					for i in 13:
						var q := pin+arm.rotated(push*wheel*PI*i/24.)
						draw_circle(zero+unit*q,1.7,SEA)
				hull(Vector2(next.x,next.y),next.z*PI/2,SEA,false)
				report = label+"   /   "+("moving" if game.clock else "clear")
				if game is Low and not wheel:
					var distance := game.origin().distance_to(City.center(next))
					report = label+"   /   %d m to stop" % ceili(distance)
					if game.brake:
						ink = GOLD
						report = "Brake set   /   %d m" % ceili(distance)
			else:
				ink = WARN
				report = label+"   /   no clearance"
				if game is Low:
					var cell: Vector2i = game.obstruction(game.pose,push,wheel)
					var p := zero+Vector2(cell)*unit
					for sign_value: int in [-1,1]:
						var d := Vector2(6,6*sign_value)
						draw_line(p-d,p+d,WARN,3.)
	hull((origin-City.LANDING)/City.STEP,bearing,GOLD,true)
	var names := ["Rise","Level","Fall"] if high else ["Port","Straight","Starboard"]
	var prefix := "East drift   " if high else "Steering   "
	line(("Try   /   " if testing else prefix)+("—" if wheel==City.REST else names[wheel+1]),292,PAPER)
	line(report,316,ink)
