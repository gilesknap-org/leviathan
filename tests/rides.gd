extends SceneTree

# Run the real display at 60 fps with one authoritative snapshot every third frame.
const Display = preload("res://display.gd")
const Low = preload("res://lowstreet.gd")
const Aerie = preload("res://aerie.gd")
const Rain = preload("res://rain.gd")
const Silk = preload("res://silk.gd")
const Wing = preload("res://wing.gd")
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
		held_props()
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

func held_props() -> void:
	var outward := [Vector2.LEFT,Vector2.RIGHT]
	var a := Aerie.new()
	a.stage = 3
	a.released = 3
	carry("aerie",a,a.checkpoint(),outward)
	var w := Wing.new()
	w.caught = 3
	carry("wing",w,PackedVector2Array([Wing.cleat(0,0),Wing.cleat(0,1)]),outward)
	var s := Silk.new()
	s.hands.fill(Silk.HELD)
	carry("silk",s,s.checkpoint(),[Vector2.UP,Vector2.UP],6)
	s.apply(PackedInt32Array([2,0,8,-4,1,1,0,0,0,0]))
	carry("silk",s,s.checkpoint(),outward)
	var r := Rain.new()
	r.tug = true
	carry("rain",r,PackedVector2Array([Rain.FRUIT,Rain.splice(1)]),[Vector2.RIGHT,Vector2.ZERO])
	r.tug = false
	r.stage = 2
	r.hauling = 1
	carry("rain",r,PackedVector2Array([Rain.vine(1),Rain.hook(1)]),[Vector2.DOWN,Vector2.ZERO])

func prop_offset(g: RefCounted, holder: int) -> Vector3:
	var art = view.echoes.art
	var eye: Vector3 = view.camera.position if holder == view.net.role else view.partner.position+Vector3.UP*Display.Body.EYES[holder]
	if g is Aerie:
		return art.handles[holder].global_position-eye
	if g is Wing:
		return art.bobbins[holder].position-eye
	if g is Silk:
		return art.ends[holder].position-eye
	if g.tug:
		var fruit: Vector3 = art.fruit.get_child(0).position
		assert(is_equal_approx(fruit.x,3.5*art.films[2].get_shader_parameter("bend")))
		return fruit-eye
	return art.tips[1].position-eye

# Walk straight so each held object's offset from its holder should stay fixed.
# Predict the local walker every frame and only send the pair every third frame.
func carry(region: String, g: RefCounted, players: PackedVector2Array, directions: Array, frames := 24) -> void:
	mount(region,g,players)
	var start := players.duplicate()
	var offsets: Array[Vector3] = []
	var previous: Array[Vector3] = []
	var peak := 0.
	var drift := 0.
	for frame in range(frames+1):
		if frame:
			for i in 2:
				players[i] = g.move(players[i],directions[i]*4.4*DT,i)
			g.tick(players)
			if frame%3 == 0:
				sync(g,players)
			else:
				view.net.predicted = players[view.net.role]
			var authoritative := view.net.positions.duplicate()
			view._process(DT)
			assert(view.net.positions == authoritative)
			if frame%3 == 0:
				assert(view.net.passage.snapshot() == g.snapshot())
		for i in (1 if g is Rain else 2):
			var offset := prop_offset(g,i)
			if not frame:
				offsets.append(offset)
				previous.append(offset)
			else:
				peak = maxf(peak,rad_to_deg(offset.angle_to(previous[i])))
				drift = maxf(drift,offset.distance_to(offsets[i]))
				previous[i] = offset
	print(region," stage ",g.stage," role ",view.net.role," peak degrees ",peak," drift ",drift)
	assert(peak < .01 and drift < .0001)
	view.menu("")
	view.play()
	for i in offsets.size():
		assert(players[i].distance_to(start[i]) > .3)
		assert(prop_offset(g,i).distance_to(offsets[i]) < .0001)
