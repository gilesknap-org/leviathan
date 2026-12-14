extends SceneTree

# Run the real scenery at 60 fps with a 20 Hz stream of authoritative states.
const Campaign = preload("res://campaign.gd")
const Clock = preload("res://clock.gd")
const Wing = preload("res://wing.gd")
const High = preload("res://highstreet.gd")
const Low = preload("res://lowstreet.gd")
const Helm = preload("res://helm.gd")
const Berth = preload("res://berth.gd")
const Wake = preload("res://wake.gd")
const DT := 1./60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var clock := Clock.new()
	clock.turning = PackedInt32Array([Clock.TURN,-Clock.TURN])
	clock.source = PackedInt32Array([10,0])
	measure("clock",clock,Clock.TURN,Vector2(2.6,2.6))
	var wing := Wing.new()
	wing.route[0] = Wing.CHANNEL
	wing.tips[0] = 10
	wing.tips[1] = 2
	wing.remaining = Wing.FLIGHT
	measure("wing",wing,Wing.FLIGHT-1,Vector2(.31,.34))
	var high := High.new()
	high.stage = 1
	high.helm = 1
	assert(high.push(-1,high.checkpoint()))
	measure("highstreet",high,High.SLIDE+30,Vector2(.14,.14))
	var low := Low.new()
	low.stage = 3
	low.pose = low.goal
	low.launch = 240
	measure("lowstreet",low,240,Vector2(.11,.11))
	var helm := Helm.new()
	helm.edge = 2
	helm.fan = 2
	helm.set_mask = 3
	helm.ticks = Helm.STROKE
	measure("helm",helm,Helm.STROKE-1,Vector2(.28,.14))
	var wake := Wake.new()
	wake.stage = Wake.DUSK
	wake.first = Wake.SHELL
	wake.last = Wake.POOL
	wake.parked = true
	wake.bed = Wake.CROSSED
	wake.run = Wake.RUN
	measure("wake",wake,Wake.RUN-1,Vector2(.54,.54))
	var dawn := Wake.new()
	dawn.stage = Wake.HOME
	dawn.song = 6
	measure("wake",dawn,510,Vector2(.11,0))
	var replay := Berth.new()
	replay.stage = 3
	replay.elapsed = 360
	measure("berth",replay,60,Vector2(.04,0))
	replay.elapsed = 720
	measure("berth",replay,120,Vector2(.05,0))
	await create_timer(.3).timeout
	quit()

func points(g: RefCounted, art) -> Array[Vector3]:
	if g is Clock:
		return [art.elbows[0].basis.z,art.elbows[1].basis.z]
	if g is Wing:
		return [art.wing.position,art.bird.position]
	if g is High:
		return [art.boat.position]
	if g is Low:
		return [art.orchard.position]
	if g is Helm:
		return [art.sails[0].position,art.flock[0].position]
	if g is Wake and g.stage == Wake.HOME:
		return [art.curtain.position]
	if g is Berth:
		return [art.gate.position if g.elapsed >= 720 else art.locks[0].position]
	return [art.core.position]

func measure(region: String, game: RefCounted, frames: int, limit: Vector2) -> void:
	var chapter := Campaign.REGIONS.find(region)
	var replica := Campaign.create(chapter)
	replica.apply(game.snapshot())
	# Joining halfway through and restoring that snapshot should agree immediately.
	var players: PackedVector2Array = game.checkpoint()
	for frame in frames/2:
		replica.tick(players)
	var midway: PackedInt32Array = replica.snapshot()
	var view := Campaign.scenery(chapter)
	root.add_child(view)
	view.build(replica,1)
	var joined := points(game,view.art)
	for state in [game.snapshot(),midway,game.snapshot()]:
		replica.apply(state)
		view.update(0,players)
		var restored := points(game,view.art)
		for i in restored.size():
			assert(restored[i].is_equal_approx(joined[i]) == (state == midway))
	var prior := points(game,view.art)
	var peak := Vector2.ZERO
	for frame in range(1,frames+1):
		game.tick(players)
		if frame%3 == 0:
			replica.apply(game.snapshot())
		view.update(DT,players)
		var current := points(game,view.art)
		if game is High:
			assert(view.chart.origin == Vector2(current[0].x,current[0].z))
		if game is Clock:
			for w in 2:
				var drive: float = view.art.pinions[w].rotation.y
				assert(absf(angle_difference(drive,(2*w-1)*view.art.elbows[w].rotation.y)) < .0001)
		for i in current.size():
			var step := rad_to_deg(current[i].angle_to(prior[i])) if game is Clock else current[i].distance_to(prior[i])
			peak[i] = maxf(peak[i],step)
		prior = current
	print(region," max frame step ",peak)
	view.free()
	for i in prior.size():
		assert(peak[i] > limit[i]*.25 and peak[i] < limit[i])
