extends SceneTree

const Companion = preload("res://companion.gd")
const Grove = preload("res://grove.gd")
const DT := 1./60.
const VIEWER := Vector3(-2.,1.3,-2.)
var actor: Companion
var ground := Grove.new()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for role in 2:
		actor = Companion.new()
		root.add_child(actor)
		actor.setup(role)
		gestures()
		walk()
		actor.free()
	print("Both companions passed")
	quit()

func wait_pose(frames: int, pitch := 0., grip := Vector3.INF, swell := 0.) -> void:
	for i in frames:
		actor.pose(DT,Vector3.ZERO,Vector2(0,pitch),VIEWER,ground,grip,Vector3(0,.6,-.8)*swell)

func gestures() -> void:
	wait_pose(50)
	assert(actor._hands[1].global_position.y > actor._arms[1].global_position.y)
	wait_pose(108)
	var hand := actor._hands[0].global_position
	var fingers := actor._fingers[0].rotation.z
	actor.listen()
	wait_pose(32)
	assert(actor._head.rotation.y > .55)
	actor.acknowledge(Vector3(-1,.6,-.45))
	wait_pose(21)
	assert(actor._head.rotation.y > .5)
	assert(actor._hands[0].global_position.x < hand.x-.14)
	assert(absf(actor._fingers[0].rotation.z-fingers) > .12)
	wait_pose(110,-.54)
	assert(actor._head.rotation.x < -.45)
	wait_pose(90,0.,Vector3.INF,1.)
	assert(actor._head.rotation.x > .26)
	actor.arrive()
	wait_pose(1,0.,Vector3(0,.65,-.65))
	for i in 2:
		assert(actor._hands[i].global_position.z < -.24)
	actor.down = true
	wait_pose(45)
	assert(actor.kneel == 1. and actor._head.rotation.x < 0.)
	actor.down = false
	wait_pose(50)

func walk() -> void:
	var prior := [Vector3.INF,Vector3.INF]
	var contacts := 0
	var lift := 0.
	# At 20 Hz the displayed root travels uneven distances on successive
	# frames. Once a sole lands, its contact point stays put on the slope.
	for frame in 160:
		var motion: Vector3 = Vector3.FORWARD*[.046,.035,.026][frame%3]
		actor.position += motion
		actor.position.y = ground.height(Vector2(actor.position.x,actor.position.z))
		actor.pose(DT,motion,Vector2.ZERO,VIEWER,ground,Vector3.INF)
		if frame > 20:
			var stride := actor._feet[0].global_position.z-actor._feet[1].global_position.z
			var swing := actor._hands[0].global_position.z-actor._hands[1].global_position.z
			if absf(stride) > .22:
				assert(stride*swing < 0.)
		for i in 2:
			var sole := actor._feet[i].to_global(Vector3.DOWN*.1)
			var gap := sole.y-ground.height(Vector2(sole.x,sole.z))
			lift = maxf(lift,gap)
			assert(gap > -.001)
			if frame > 20 and gap < .0001:
				if prior[i].is_finite():
					assert(sole.distance_to(prior[i]) < .001)
					contacts += 1
				prior[i] = sole
			else:
				prior[i] = Vector3.INF
	assert(lift > .08 and contacts > 60)
