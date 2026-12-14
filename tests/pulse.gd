extends SceneTree

const Pulse = preload("res://pulse.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func mount(region: String) -> Pulse:
	var view := SubViewport.new()
	view.world_3d = World3D.new()
	root.add_child(view)
	view.world_3d.environment = Environment.new()
	var pulse := Pulse.new()
	view.add_child(pulse)
	pulse.build(region)
	return pulse

func run() -> void:
	for region in Campaign.REGIONS:
		var pulse := mount(region)
		assert(not pulse.lanes.is_empty())
		var listener := Vector3(0,1.62,4)
		var last := 0.
		for i in range(-2,501):
			var strength := pulse.update(listener,true,pulse.epoch+i/60.)
			assert(absf(strength-last) < .02)
			assert(not pulse.current.playing)
			last = strength
		assert(last == 0.)
		pulse.get_parent().free()
	var first := mount("grove")
	var far := mount("grove")
	var here := Vector3(0,1.62,4)
	var there := Vector3(-16,.97,-36)
	for t in [-.04,.02,1.05,2.,3.45]:
		var a := first.update(here,false,first.epoch+t)
		var b := far.update(there,false,far.epoch+t)
		assert(is_equal_approx(a,b))
		assert(first.light[0].position.is_equal_approx(far.light[0].position))
	assert(first.current.playing and far.current.playing)
	assert(first.current.position.distance_to(far.current.position) > 20.)
	assert(first.water.ambient_light_energy > first.energy)
	assert(first.current.max_db <= -16.)
	var joined := mount("grove")
	assert(is_equal_approx(joined.update(here,false,joined.epoch+3.45),1.))
	assert(joined.light[0].position.is_equal_approx(first.light[0].position))
	assert(not joined.current.playing)
	first.update(here,true,first.epoch+3.47)
	assert(not first.current.playing)
	for pulse in [first,far,joined]:
		pulse.get_parent().free()
	await create_timer(.3).timeout
	print("Shared pulse and rejoin passed")
	quit()
