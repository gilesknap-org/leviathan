extends SceneTree

# Run the real display at 60 fps with one authoritative snapshot every third frame.
const Display = preload("res://display.gd")
const Low = preload("res://lowstreet.gd")
const Aerie = preload("res://aerie.gd")
const Rain = preload("res://rain.gd")
const DT := 1./60.
var view: Display

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for role in 2:
		var main := preload("res://main.tscn").instantiate()
		root.add_child(main)
		view = main.view
		view.net.role = role
		view.net.present = 3
		view.net.story = true
		trolley(role)
		ascent(role)
		gardens(role)
		main.queue_free()
		await process_frame
	await create_timer(.4).timeout
	quit()

func mount(region: String, state: RefCounted, players: PackedVector2Array) -> void:
	view.net.enter(view.net.Campaign.REGIONS.find(region))
	sync(state,players)
	if view.active:
		view._enter_region()
	else:
		view.play()
	assert(view.camera.position == view.eye())

func sync(state: RefCounted, players: PackedVector2Array) -> void:
	view.net.passage.apply(state.snapshot())
	view.net.positions = players.duplicate()
	view.net.predicted = players[view.net.role]

func trolley(role: int) -> void:
	var g := Low.new()
	g.stage = 2
	g.pose = Vector3i(-1,-5,0)
	g.helm = -1
	var players := PackedVector2Array([g.aboard(Vector2(-.63,3)),g.aboard(Vector2(0,-1.5))])
	assert(g.push(1,players))
	mount("lowstreet",g,players)
	var boat: Node3D = view.echoes.art.boat
	var wheel: Node3D = view.echoes.art.wheels[0]
	assert(boat.position == view.echoes.art.at(g.origin()))
	var peak := Vector3.ZERO
	var spin_error := 0.
	for frame in range(1,Low.TURN+31):
		g.tick(players)
		if frame%3 == 0:
			sync(g,players)
		var before := boat.transform
		var eye := boat.to_local(view.camera.position)
		var axle := wheel.basis
		view._process(DT)
		var step := boat.position-before.origin
		var angle := before.basis.z.angle_to(boat.basis.z)
		var relative := eye.distance_to(boat.to_local(view.camera.position))
		peak = peak.max(Vector3(step.length(),rad_to_deg(angle),relative))
		var spin := axle.y.signed_angle_to(wheel.basis.y,Vector3.RIGHT)
		spin_error = maxf(spin_error,absf(spin-step.dot(boat.basis.z)/.435))
	print("Trolley ",role," max step, degrees, relative eye jump ",peak," spin error ",spin_error)
	assert(peak.x < .11 and peak.y < 1.5 and peak.z < .003 and spin_error < .0001)
	assert(boat.position.distance_to(view.echoes.art.at(g.origin())) < .001)
	assert(absf(angle_difference(boat.rotation.y,-g.bearing())) < .001)
	# A reloaded reverse turn settles immediately, without spinning the wheels.
	assert(g.push(-1,players))
	g.apply(g.save_state())
	sync(g,g.checkpoint())
	var parked := wheel.basis
	view.echoes.update(0,g.checkpoint())
	assert(boat.position == view.echoes.art.at(g.origin()))
	assert(absf(angle_difference(boat.rotation.y,-g.bearing())) < .0001 and wheel.basis == parked)

func ascent(role: int) -> void:
	var g := Aerie.new()
	g.stage = 3
	g.released = 3
	var players := g.checkpoint()
	for i in 2:
		players[i].x = Aerie.center(i)
	mount("aerie",g,players)
	var deck: Node3D = view.echoes.art.deck
	var peak := Vector2.ZERO
	for frame in range(1,Aerie.FLIGHT+31):
		g.tick(players)
		if frame%3 == 0:
			sync(g,players)
		var before := deck.position.y
		var eye := view.camera.position.y
		view._process(DT)
		var step := deck.position.y-before
		peak = peak.max(Vector2(step,absf(view.camera.position.y-eye-step)))
	print("Deck ",role," max step, relative eye jump ",peak)
	assert(peak.x < .07 and peak.y < .0001)
	assert(is_equal_approx(deck.position.y,g.height(players[role])))
	g.ascent = 150
	g.victory = false
	sync(g,g.checkpoint())
	view.echoes.update(0,g.checkpoint())
	assert(deck.position.y == g.height(players[role]))

func gardens(role: int) -> void:
	var g := Rain.new()
	g.stage = 2
	g.feed = -1
	g.graft = -1
	var players := PackedVector2Array([Vector2(7,-40),Vector2(-7,-40)])
	mount("rain",g,players)
	var art = view.echoes.art
	var peak := Vector2.ZERO
	var prior := 0.
	var fruit_height := g.height(Rain.FRUIT)
	for frame in range(1,Rain.RISE+31):
		g.tick(players)
		if frame%3 == 0:
			sync(g,players)
		view._process(DT)
		var lift: Vector2 = art.films[4-role].get_shader_parameter("lifts")
		var offset: float = view.camera.position.y-Display.Body.EYES[role]-10.*lift[1-role]
		peak = peak.max(Vector2(absf(offset),absf(offset-prior)))
		prior = offset
		fruit_height = lerpf(fruit_height,view.net.passage.height(Rain.FRUIT),1.-exp(-18.*DT))
		var spring: float = art.films[1+role].get_shader_parameter("spring")
		assert(absf(2.8*spring-fruit_height) < .0001)
		assert(absf(art.fruit.get_child(0).position.y-2.1-1.7*fruit_height) < .0001)
		assert(is_equal_approx(art.falling[role].scale.y,maxf(.03,1.-lift[role])))
	print("Garden ",role," max offset, relative eye jump ",peak)
	assert(peak.x < .0001 and peak.y < .0001)
	g.apply(Rain.new().save_state())
	sync(g,g.checkpoint())
	view.echoes.update(0,g.checkpoint())
	assert(art.films[1+role].get_shader_parameter("spring") == 0.)
	assert(art.films[3+role].get_shader_parameter("lifts") == Vector2.DOWN)
