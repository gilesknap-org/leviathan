extends Node

func run() -> Array[String]:
	var bad: Array[String] = []
	var old: int = Settings.values.quality
	var view := Camera3D.new()
	add_child(view)
	view.make_current()
	var fx := preload("res://core/fx.gd").new()
	add_child(fx)
	fx._off = false
	fx._materials[&"meat"] = StandardMaterial3D.new()
	var at := Vector3(0, 1, -3)
	var to := Vector3(0, 0, -3.4)
	var args := [&"blood", at, to, Vector3.UP, 0.10]
	if not CoopEcho._fits(&"drop", args) or CoopEcho._fits(&"drop", [&"blood", at, to, Vector3.UP, 1.0]):
		bad.append("invalid co-op drop bounds")
	Settings.values.quality = 0
	fx.callv(&"drop", args)
	fx.burst(&"lint", at)
	if fx._drops or fx._particles:
		bad.append("Low received contact effects")
	Settings.values.quality = 2
	fx.drop(&"blood", at * 10, to * 10, Vector3.UP, 0.1)
	if fx._drops:
		bad.append("drop visible out of range")
	seed(201)
	fx.decal(&"blood", to, Vector3.UP, 0.91)
	var next := randi()
	seed(201)
	fx.callv(&"drop", args)
	if randi() != next:
		bad.append("drop changed the next random draw")
	for i in fx.DROPS + 5:
		fx.callv(&"drop", args)
		for effect in ParticleKit.CONTACT:
			fx.burst(effect, at, Vector3.FORWARD)
	if fx._drops.size() != fx.DROPS or fx._particles.size() != ParticleKit.CONTACT.size():
		bad.append("contact pool missing or too large")
	for bursts: Array in fx._particles.values():
		if bursts.size() > fx.CONTACT_BURSTS:
			bad.append("contact emitter cap exceeded")
	if fx._drops:
		var drop := fx._drops[0]
		drop._process(drop._flight * 0.5)
		if not drop._drop.visible or drop._print.visible or drop._drop.global_position.y <= 0.5:
			bad.append("no arc before landing")
		drop._process(drop._flight * 0.51)
		if drop._drop.visible or not drop._print.visible or not drop._print.global_position.is_equal_approx(to):
			bad.append("drop missed the floor")
		drop._process(drop.STAY + 0.5)
		if drop._print.modulate.a >= 1.0 or drop._print.modulate.a <= 0.0:
			bad.append("no fade")
		drop._process(drop.FADE)
		if drop.visible or drop.is_processing():
			bad.append("expired drop still processing")
	fx.clear()
	for bead in fx._drops:
		if bead.visible:
			bad.append("drop survived clear")
	Settings.values.quality = old
	fx.free()
	view.free()
	return bad
