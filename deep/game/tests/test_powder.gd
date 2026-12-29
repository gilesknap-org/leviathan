extends Node
# Water never intercepts a round. The surface and a coincident wading
# trigger must produce exactly one burst, valid on the other machine.
var _made: Array[Array] = []

func run() -> Array[String]:
	var bad: Array[String] = []
	var water := WaterVolume.new()
	water.size = Vector3(4, 1, 3)
	water.position = Vector3(12, 3, 5)
	water.rotation.y = 0.62
	add_child(water)
	var skin := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4, 3)
	skin.mesh = plane
	skin.add_to_group(&"water")
	water.add_child(skin)
	var old := Fx.muted
	Fx.muted = false
	Fx.made.connect(_record)
	var at := water.to_global(Vector3(1.9, 0, 1.4))
	Fx.cross_water(at + Vector3.UP, at + Vector3.DOWN, 0.75)
	if _made.size() != 1 or _made[0][0] != &"wake" or not at.is_equal_approx(_made[0][1]):
		bad.append("duplicate or misplaced surface strike")
	elif not CoopEcho._fits(&"burst", _made[0]):
		bad.append("invalid guest splash")
	_made.clear()
	Fx.cross_water(at + Vector3.UP, at, 1.0)
	Fx.cross_water(at + Vector3.UP, at + Vector3.UP * 0.1, 1.0)
	Fx.cross_water(at + Vector3.DOWN, at + Vector3.UP, 1.0)
	var beyond := water.to_global(Vector3(2.1, 0, 0))
	Fx.cross_water(beyond + Vector3.UP, beyond + Vector3.DOWN, 1.0)
	if _made:
		bad.append("splash outside water or through solid wall")
	Fx.made.disconnect(_record)
	var eye := Camera3D.new()
	add_child(eye)
	eye.global_position = at + Vector3.UP
	eye.make_current()
	var fx := preload("res://core/fx.gd").new()
	add_child(fx)
	fx._off = false
	var tier: int = Settings.values.quality
	Settings.values.quality = 2
	seed(908)
	var reference := randi()
	seed(908)
	fx.cross_water(at + Vector3.UP, at + Vector3.DOWN, 0.75)
	if fx._waves.size() != 1 or randi() != reference:
		bad.append("crossing burst consumed a gameplay random number")
	for i in 12:
		fx.cross_water(at + Vector3.UP, at + Vector3.DOWN, 0.75)
	if fx._waves.size() != 8:
		bad.append("water pool grew beyond eight splashes")
	fx.clear()
	for wave in fx._waves:
		if wave.visible:
			bad.append("wave survived clear")
	Settings.values.quality = tier
	Fx.muted = old
	water.free()

	var effects := ParticleKit.SHELL.keys()
	effects.append_array([&"wake", &"powder", &"amber", &"pale_amber"])
	for name_: StringName in effects:
		if not CoopEcho._fits(&"burst", [name_, at, Vector3.UP, 1.0]):
			bad.append("co-op rejects %s" % name_)
	if CoopEcho._fits(&"burst", [&"flake_unknown", at, Vector3.UP, 1.0]):
		bad.append("co-op accepts arbitrary shell name")
	if not CoopEcho._fits(&"decal", [&"hole_wood", at, Vector3.UP, 0.23, Color.WHITE]):
		bad.append("co-op rejects wood scar")
	var flash := preload("res://core/fx/muzzle.gd").new()
	flash.setup(true)
	add_child(flash)
	var reduce: bool = Settings.values.reduce_motion
	Settings.values.reduce_motion = false
	flash.fire(0.123, 1.0)
	var full := flash._shot
	if fx._lights.is_empty():
		for i in 2:
			var lamp := OmniLight3D.new()
			fx.add_child(lamp)
			fx._lights.append(lamp)
	fx.flash(at, Color.WHITE, 3.0, 10.0, 0.07)
	if fx._lights[0].light_energy != 3.0 or fx._lights[0].omni_range != 10.0:
		bad.append("full flash lost power or range")
	flash.advance(0.043)
	if not flash.visible or flash._shot.z <= 0.9:
		bad.append("flash did not cool")
	flash.advance(0.004)
	if flash.visible:
		bad.append("flash outlasted the shot")
	Settings.values.reduce_motion = true
	flash.fire(0.715, 1.0)
	if flash._shot.x == full.x or flash._shot.w >= full.w * 0.25:
		bad.append("stuck plume or bright flash with reduced motion")
	fx.flash(at, Color.WHITE, 3.0, 10.0, 0.07)
	if fx._lights[1].light_energy >= 0.75 or fx._lights[1].omni_range != 10.0:
		bad.append("reduced flash too bright or changed reach")
	fx.free()
	eye.free()
	Settings.values.reduce_motion = reduce
	flash.free()
	for shell in [true, false]:
		var case := Fx.Spent.build(shell)
		var length := 0.075 if shell else 0.018
		if case.get_surface_count() != 1 or not is_equal_approx(case.get_aabb().size.y, length):
			bad.append("casing size or surface count")
	return bad

func _record(what: StringName, args: Array) -> void:
	if what == &"burst":
		_made.append(args)
