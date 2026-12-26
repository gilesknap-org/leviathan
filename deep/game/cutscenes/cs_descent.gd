extends Staging
# They came for a winch. The cage takes them down past the last of the light to whoever is asking for help,
# and what waits at the bottom is a doormat.
# The well is x 0..4, z -104..-100, from the station at -24 to the landing at -36; the door is at z -96.

const CAGE := Vector3(2, -28, -101.9)

func _init() -> void:
	pauses = {&"desc_01": 1.8, &"desc_02": 0.9, &"desc_03": 3.0, &"desc_04": 2.6}
	tail = 11.0

func _direct() -> void:
	var down := after(&"desc_02", 0.9)
	var under := after(&"desc_03", 0.7)
	var door := after(&"desc_04", 4.6)
	# The level's own cage stands still, so a second one does the travelling.
	var cage := Node3D.new()
	add_child(cage)
	cage.position = CAGE
	cage.hide()
	for part: String in ["pit_cage", "lift_gate"]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = load("res://world/kit/%s.res" % part)
		mesh.position.z = 1.4 if part == "lift_gate" else 0.0
		cage.add_child(mesh)
	lamp(Vector3(0, 2.75, 0), Color("ffc78c"), 2.6, 7.5, cage, true)
	# The bulb under its floor is the one light anybody below would see.
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	var bulb := MeshInstance3D.new()
	bulb.mesh = ball
	var hot := StandardMaterial3D.new()
	hot.emission_enabled = true
	hot.emission = Color("ffd09a")
	hot.emission_energy_multiplier = 12.0
	bulb.material_override = hot
	bulb.position.y = -0.3
	cage.add_child(bulb)
	var below := lamp(Vector3(0, -0.45, 0), Color("ffc78c"), 2.4, 11.0, cage)
	var tully := actor(TULLY, Vector3(1.45, -24.0, -102.0), 180.0)
	var pal := other(Vector3(2.75, -24.0, -102.5), 180.0)
	if pal:
		pal.look(tully)
	loop(&"lift_loop", cage, -4.0)
	# Two of them behind bars, and one is out of sight.
	shot(0.0, Vector3(2.55, -22.45, -95.2), Vector3(1.8, -22.75, -101.9), {to = Vector3(2.35, -22.6, -97.4), fov = 38.0, fov_to = 34.0})
	shot(on(&"desc_02", -0.35), Vector3(2.75, -22.85, -100.75), Vector3(1.45, -22.98, -102.0), {to = Vector3(2.6, -22.88, -100.85), fov = 38.0})
	# From where the voice is: one small light, coming down.
	shot(down, Vector3(0.75, -35.7, -103.3), Vector3(2.0, -26.0, -101.6), {to = Vector3(0.9, -35.7, -103.1), fov = 62.0})
	act(down, func() -> void:
		cage.show()
		tully.reparent(cage)
		tully.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-0.45, 0.02, -0.2))
		if pal:
			pal.reparent(cage)
			pal.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.6, 0.02, -0.75))
		var ride := create_tween()
		ride.tween_property(cage, "position:y", -35.3, door - down - 2.0)
		ride.tween_property(cage, "position:y", -36.0, 1.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD))
	# Going down. Then warm light where there should not be any, from the floor up.
	shot(under, Vector3(1.05, 1.0, 1.0), Vector3(-0.45, 1.0, -0.2), {to = Vector3(0.85, 1.05, 1.05), ride = cage, fov = 40.0, fov_to = 36.0})
	act(under, func() -> void:
		below.hide()
		var glow := lamp(Vector3(-0.2, -1.4, 2.3), Color("ffa850"), 0.0, 5.0, cage)
		var rise := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		rise.tween_property(glow, "light_energy", 2.6, 3.4).set_delay(door - under - 3.6)
		rise.tween_property(glow, "position:y", 0.5, 3.6).set_delay(door - under - 3.6))
	act(door - 2.2, tully.play.bind(&"idle_look"))
	sound(door - 0.4, &"lift_stop", cage)
	# Wipe your feet.
	shot(door, Vector3(2.3, -34.7, -101.3), Vector3(1.95, -35.25, -96.2), {to = Vector3(2.0, -34.1, -99.4), look_to = Vector3(2.0, -34.1, -96.2), fov = 44.0, fov_to = Settings.vertical_fov()})
	act(door, func() -> void:
		tully.reparent(self)
		tully.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(188.0)), Vector3(1.0, -36.0, -98.5))
		if pal:
			pal.look(null)
			pal.reparent(self)
			pal.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(176.0)), Vector3(3.1, -36.0, -99.0)))
	player_after = Transform3D(Basis(Vector3.UP, PI), Vector3(2.0, -35.95, -99.4))
