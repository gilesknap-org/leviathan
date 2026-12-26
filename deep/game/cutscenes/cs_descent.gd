extends Staging
# They came for a winch. The cage takes them down past the last of the light to whoever is asking for help,
# and what waits at the bottom is a doormat.
# The well is x 0..4, z -104..-100, from the station at -24 to the landing at -36; the door is at z -96.
# Marlow is in the picture here, from behind and from the side, and so is Moss when two play; both screens show the same.

## Named here so that Warmup reads them ahead: read as the scene begins, they stop the picture for more than half a second.
const MARLOW := "res://models/people/marlow.glb"
const MOSS := "res://models/people/moss.glb"
const CAGE := Vector3(2, -28, -101.9)
## The red lever on the cage's right wall, in the cage's own space. Marlow's hand is on it as the scene begins.
const LEVER := Vector3(1.03, 1.2, -0.5)
const LET_GO := Vector2(0.9, 1.5)

var _marlow: CoopExtra
var _moss: CoopExtra
var _tully: Actor
var _cage := Node3D.new()

func _init() -> void:
	pauses = {&"desc_01": 1.8, &"desc_02": 0.9, &"desc_03": 3.0, &"desc_04": 2.6}
	tail = 13.4

func _direct() -> void:
	var down := after(&"desc_02", 0.9)
	var under := after(&"desc_03", 0.7)
	var door := after(&"desc_04", 4.6)
	var eyes := door + 4.2
	# The level's own cage stands still, so a second one does the travelling.
	var cage := _cage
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
	# Before they go, they stand in the level's cage: the same places, four metres higher.
	var up := Vector3(CAGE.x, -24.0, CAGE.z)
	_tully = actor(TULLY, up + Vector3(-0.55, 0.0, 0.1), 180.0)
	var cast := both(up, 0.0, up, 0.0)
	_marlow = cast[0]
	_moss = cast[1]
	_stand(_marlow, self, up + Vector3(0.5, 0.0, LEVER.z - 0.14), -90.0)
	_marlow.suit.shaped.connect(_hand_on_lever)
	if _moss:
		_stand(_moss, self, up + Vector3(-0.3, 0.0, -0.8), 170.0)
		_moss.look(_marlow)
	loop(&"lift_loop", cage, -4.0)
	# Two of them behind bars, and a hand on the lever.
	shot(0.0, Vector3(2.35, -22.35, -95.6), Vector3(2.05, -22.75, -101.9), {to = Vector3(2.2, -22.5, -97.6), fov = 38.0, fov_to = 34.0})
	act(LET_GO.y, _marlow.look.bind(_tully))
	# Tully has to look up a long way. The rest of Marlow is out of the picture.
	shot(on(&"desc_02", -0.35), up + Vector3(1.02, 1.5, 0.95), up + Vector3(-0.45, 1.05, 0.1), {to = up + Vector3(0.94, 1.47, 0.9), fov = 42.0})
	act(on(&"desc_02", -0.35), func() -> void: _tully.rotation_degrees.y = 212.0)
	# From where the voice is: one small light, coming down.
	shot(down, Vector3(0.75, -35.7, -103.3), Vector3(2.0, -26.0, -101.6), {to = Vector3(0.9, -35.7, -103.1), fov = 62.0})
	act(down, func() -> void:
		cage.show()
		_stand(_tully, cage, Vector3(-0.55, 0.02, 0.35), 200.0)
		_stand(_marlow, cage, Vector3(0.42, 0.02, -0.05), 176.0)
		_marlow.look(null)
		if _moss:
			_stand(_moss, cage, Vector3(-0.85, 0.02, -0.5), 184.0)
			_moss.look(null)
		var ride := create_tween()
		ride.tween_property(cage, "position:y", -35.3, door - down - 2.0)
		ride.tween_property(cage, "position:y", -36.0, 1.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD))
	# Over a shoulder, going down. Then warm light where there should not be any, from the floor up.
	shot(under, Vector3(0.98, 1.86, -1.12), Vector3(-0.1, 1.45, 0.75), {to = Vector3(0.9, 1.8, -1.0), look_to = Vector3(-0.05, 1.3, 0.9), ride = cage, fov = 54.0, fov_to = 50.0})
	act(on(&"desc_04", -0.7), _marlow.look.bind(Vector3(0.1, 0.6, 1.6)))
	act(after(&"desc_04", 0.6), _marlow.look.bind(null))
	act(under, func() -> void:
		below.hide()
		var glow := lamp(Vector3(-0.2, -1.4, 2.3), Color("ffa850"), 0.0, 5.0, cage)
		var rise := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		rise.tween_property(glow, "light_energy", 2.6, 3.4).set_delay(door - under - 3.6)
		rise.tween_property(glow, "position:y", 0.5, 3.6).set_delay(door - under - 3.6))
	act(door - 2.6, _tully.play.bind(&"idle_look"))
	sound(door - 0.4, &"lift_stop", cage)
	# Out of the cage, side by side, towards the light under a door.
	shot(door, Vector3(2.75, -34.55, -103.1), Vector3(1.9, -34.95, -97.0), {to = Vector3(2.45, -34.6, -102.3), fov = 46.0, fov_to = 42.0})
	act(door, func() -> void:
		_stand(_tully, self, Vector3(1.25, -36.0, -100.5), 180.0)
		_stand(_marlow, self, Vector3(2.28, -36.0, -100.95), 180.0)
		_marlow.look(_tully)
		if _moss:
			_stand(_moss, self, Vector3(3.05, -36.0, -100.6), 180.0))
	# Tully first. Everybody is still walking as the picture changes.
	act(door + 0.4, func() -> void: _tully.walk(PackedVector3Array([Vector3(1.15, -36.0, -98.4)])))
	act(door + 2.5, func() -> void:
		_marlow.look(null)
		_marlow.walk(PackedVector3Array([Vector3(2.2, -36.0, -98.2)])))
	if _moss:
		act(door + 3.1, func() -> void: _moss.walk(PackedVector3Array([Vector3(2.8, -36.0, -99.4)])))
	# Wipe your feet.
	shot(eyes, Vector3(2.0, -34.1, -99.4), Vector3(1.95, -35.6, -96.6), {look_to = Vector3(2.0, -34.1, -96.2), fov = 46.0, fov_to = Settings.vertical_fov()})
	act(eyes, func() -> void:
		_marlow.hide()
		_stand(_tully, self, Vector3(1.05, -36.0, -98.4), 192.0)
		_tully.play(&"idle_look"))
	player_after = Transform3D(Basis(Vector3.UP, PI), Vector3(2.0, -35.95, -99.4))

func _stand(who: Node3D, under: Node3D, at: Vector3, yaw: float) -> void:
	who.reparent(under)
	who.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)

## The fist round the lever until the cage has understood, then down it comes.
func _hand_on_lever() -> void:
	var grip := 1.0 - smoothstep(LET_GO.x, LET_GO.y, _time)
	if grip < 0.01:
		return
	var suit := _marlow.suit
	var lever := _marlow.to_local(Vector3(CAGE.x, -24.0, CAGE.z) + LEVER)
	suit.hold(1, Basis.IDENTITY, grip)
	var fist := suit.at("prop_r").origin - suit.at("hand_r").origin
	suit.reach(&"arm", 1, lever - fist, Vector3(0.5, -1.0, 0.1), grip)
	suit.hold(1, Basis.IDENTITY, grip)
