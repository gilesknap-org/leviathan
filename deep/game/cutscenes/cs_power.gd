extends Staging
# The lights walk away from the switch and Halden wishes a dead station good morning. Then Marlow asks for
# quiet, something knocks (l1_station.gd times it), and the last look at Tully is not ours.
# The level brings the lamps on by distance from the switch: this hall by 2.6 s, the canteen by 7.

func _init() -> void:
	pauses = {&"power_03": 1.0, &"power_04": 3.0}
	tail = 4.2

func _direct() -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var eye := player.view.camera
	var tully := actor(TULLY, Vector3(40.0, 0.0, -80.75), 180.0)
	# The other one keeps a lamp on the dark hall.
	var pal := other(Vector3(41.35, 0.0, -80.5), 172.0, &"lookout")
	# From behind Marlow's eyes, while the lever goes over.
	shot(0.0, eye.global_position, eye.global_position - eye.global_basis.z, {fov = eye.fov, fov_to = eye.fov - 5.0})
	# It comes towards us lamp by lamp, and the great fan begins to turn.
	shot(0.85, Vector3(25.4, 4.6, -67.4), Vector3(35.6, 0.6, -83.0), {to = Vector3(24.8, 5.0, -66.2), fov = 58.0})
	# Good morning.
	shot(on(&"power_01", 2.3), Vector3(2.0, 1.45, -25.4), Vector3(2.0, 1.9, -40.0), {to = Vector3(2.0, 1.55, -27.6), fov = 52.0, ease = 1.0})
	# Days since last incident.
	shot(on(&"power_01", 4.7), Vector3(5.2, 0.9, -6.2), Vector3(5.2, 1.3, -19.6), {to = Vector3(5.2, 1.4, -13.4), look_to = Vector3(5.2, 1.95, -19.6), fov = 32.0, fov_to = 26.0})
	# Listen.
	shot(on(&"power_03", -1.6), Vector3(40.45, 0.75, -77.1), Vector3(40.0, 0.92, -80.75), {to = Vector3(40.35, 0.85, -78.2), fov = 33.0})
	act(on(&"power_03", -1.6), func() -> void: lamp(Vector3(42.2, 2.3, -78.4), Color("ffd2a0"), 1.1, 5.0))
	act(on(&"power_03", 0.1), tully.play.bind(&"idle_look"))
	act(after(&"power_03", 0.62), tully.play.bind(&"startled", 0.1))
	if pal:
		act(after(&"power_03", 0.8), pal.look.bind(Vector3(37.0, 1.0, -64.0)))
	# From high on the end wall, over the dark doorway, between the pipes.
	shot(after(&"power_04", 0.45), Vector3(34.9, 3.6, -64.8), Vector3(39.7, 0.5, -80.7), {to = Vector3(34.7, 3.2, -66.2), look_to = Vector3(40.0, 0.7, -80.75), fov = 27.0, fov_to = 22.0, roll = 4.0})
	sound(after(&"power_04", 0.9), &"skitter_idle", Vector3(33.8, 3.0, -64.6), 4.0)
	sound(after(&"power_04", 2.2), &"skitter_idle", Vector3(35.9, 2.6, -64.6), 6.0)
	# At the top of the stair, looking down at that doorway.
	player_after = Transform3D(Basis(Vector3.UP, deg_to_rad(163.0)), Vector3(40.0, 0.05, -81.7))
