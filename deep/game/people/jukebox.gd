class_name Jukebox extends Interactable
# Four records, one press each. Until the lost record is brought back only the worn one will play.
# Origin at the floor, front -Z. What plays is remembered between visits.

signal changed(index: int)

const RECORDS: Array[Dictionary] = [
	{id = "worn", title = "Halden Holiday (worn)"},
	{id = "waltz", title = "The Tinned Pea Waltz"},
	{id = "stomp", title = "Down the Shaft and Up Again"},
	{id = "slow", title = "Last Lift Home"},
]
const DIR := "res://people/records/"
const FLAG := &"jukebox"

## -1 is off.
var index := -1
var volume_db := -5.0

var _player := AudioStreamPlayer3D.new()
var _quiet := 0.0
var _hush := false
var _glow: Array[StandardMaterial3D] = []
var _lamp := OmniLight3D.new()
var _clock := 0.0
var _disc: Node3D
var _label: Label3D

func _ready() -> void:
	super()
	_player.bus = &"Music"
	_player.unit_size = 5.5
	_player.max_distance = 45.0
	_player.attenuation_filter_cutoff_hz = 6500.0
	_player.position = Vector3(0, 0.9, -0.3)
	add_child(_player)
	_lamp.position = Vector3(0, 1.0, -0.55)
	_lamp.light_color = Color("ff9a4a")
	_lamp.omni_range = 3.2
	_lamp.light_energy = 0.0
	add_child(_lamp)
	if not get_node_or_null("Model"):
		_build()
	var saved: Variant = Game.flag(FLAG)
	# Off until the lost record is back; the room has music of its own meanwhile.
	select(int(saved) if saved is float or saved is int else (1 if complete() else -1), false)

	if Coop.guest:
		Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
			if id == FLAG:
				select(int(value)))

func complete() -> bool:
	return People.kept(&"record")

func use_point() -> Vector3:
	return to_global(Vector3(0, 1.3, -0.35))

func _next() -> int:
	if not complete():
		return 0 if index < 0 else -1
	return index + 1 if index + 1 < RECORDS.size() else -1

func prompt(_who: Player) -> String:
	var next := _next()
	return "{interact} " + ("Play “%s”" % RECORDS[next].title if next >= 0 else "Turn it off")

func _use(_who: Player) -> void:
	select(_next())

func select(which: int, press := true) -> void:
	index = which
	if press:
		Game.set_flag(FLAG, which)
		HouseSound.play(&"jukebox_button", self)
	_player.stop()
	if index >= 0:
		var path := "%s%s.ogg" % [DIR, RECORDS[index].id]
		if ResourceLoader.exists(path):
			_player.stream = Sfx.looped(load(path))
			if press:
				await get_tree().create_timer(0.9, false).timeout
				if index != which or not is_inside_tree():
					return
			_player.play()
	if _label:
		_label.text = RECORDS[index].title if index >= 0 else "MAKE A SELECTION"
	changed.emit(index)

## Hold its breath with everyone else.
func hush(on: bool) -> void:
	_hush = on

func _process(delta: float) -> void:
	_clock += delta
	var want := 1.0
	if _hush:
		want = 0.0
	elif Chat.busy():
		want = 0.42
	_quiet = move_toward(_quiet, want, delta * (4.0 if _hush else 1.4))
	_player.volume_db = volume_db + linear_to_db(maxf(_quiet, 0.0005))
	var beat := 0.75 + 0.25 * sin(_clock * 4.2) if index >= 0 else 0.25
	_lamp.light_energy = (1.5 if complete() else 0.8) * beat * lerpf(0.3, 1.0, _quiet)
	for i in _glow.size():
		var wave := 0.6 + 0.4 * sin(_clock * 2.6 + i * 1.3)
		_glow[i].emission_energy_multiplier = (2.4 if index >= 0 else 0.5) * wave * lerpf(0.25, 1.0, _quiet)
	if _disc and index >= 0:
		# About its own middle, however it leans
		_disc.rotate_object_local(Vector3.UP, delta * 4.7)

## Bubbles of coloured light round an arch, chrome, a window with the records in it.
func _build() -> void:
	var top := Node3D.new()
	top.name = "Model"
	add_child(top)
	var path := "res://models/people/jukebox.glb"
	if ResourceLoader.exists(path):
		top.add_child((load(path) as PackedScene).instantiate())
	else:
		_stand_in(top)
	_label = Label3D.new()
	_label.font = Look.font(&"SemiBold")
	_label.font_size = 48
	_label.pixel_size = 0.0007
	_label.modulate = Color("ffd9a0")
	_label.outline_size = 0
	_label.position = Vector3(0, 0.845, -0.352)
	_label.rotation_degrees.y = 180
	top.add_child(_label)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.92, 1.55, 0.66)
	shape.shape = box
	shape.position.y = 0.775
	body.add_child(shape)
	add_child(body)

func _neon(color: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = Build.paint(color, 0.0, 0.3, 2.0).duplicate()
	_glow.append(m)
	return m

func _stand_in(top: Node3D) -> void:
	var wood := Build.paint("5a2f1c", 0.0, 0.35)
	var chrome := Build.paint("c9cccd", 1.0, 0.18)
	Build.part(top, Build.block(Vector3(0.86, 0.78, 0.58), 0.03), wood, Vector3(0, 0.41, 0))
	Build.part(top, Build.block(Vector3(0.92, 0.07, 0.64), 0.015), chrome, Vector3(0, 0.035, 0))
	# The arch: a half drum on top of the case.
	Build.part(top, Build.tube(0.43, 0.43, 0.56, 48), wood, Vector3(0, 1.08, 0.0), Vector3(90, 0, 0))
	Build.part(top, Build.block(Vector3(0.86, 0.3, 0.56), 0.02), wood, Vector3(0, 0.93, 0))
	var rows := [["ff5a34", 0.405], ["ffb23e", 0.365], ["ffe08a", 0.33]]
	for row: Array in rows:
		var m := _neon(row[0])
		var r: float = row[1]
		for i in 13:
			var a := PI * i / 12.0
			Build.part(top, Build.ball(Vector3(0.06, 0.12, 0.05)), m, Vector3(cos(a) * r, 1.08 + sin(a) * r, -0.283), Vector3(0, 0, rad_to_deg(a)))
		for s: float in [-1.0, 1.0]:
			Build.part(top, Build.tube(0.016, 0.016, 0.55, 12), m, Vector3(s * r, 0.8, -0.29))
	Build.part(top, Build.tube(0.29, 0.29, 0.03, 40), Build.paint("180f0b", 0.0, 0.5), Vector3(0, 1.07, -0.277), Vector3(90, 0, 0))
	_disc = Build.joint(top, "disc", Vector3(0, 1.03, -0.30), Vector3(62, 0, 0))
	Build.part(_disc, Build.tube(0.17, 0.17, 0.005, 40), Build.paint("0c0b0c", 0.2, 0.2))
	Build.part(_disc, Build.tube(0.055, 0.055, 0.007, 30), Build.paint("c8743a", 0.0, 0.6))
	Build.part(_disc, Build.block(Vector3(0.09, 0.009, 0.012), 0.002), Build.paint("efe2bd", 0.0, 0.6), Vector3(0.02, 0.001, 0))
	Build.part(top, Build.block(Vector3(0.62, 0.1, 0.07), 0.008), Build.paint("1c1410", 0.0, 0.4), Vector3(0, 0.845, -0.315))
	for i in 4:
		Build.part(top, Build.block(Vector3(0.09, 0.03, 0.03), 0.006), _neon(["ffd98a", "ff8a4a", "ffd98a", "ff8a4a"][i]), Vector3((i - 1.5) * 0.13, 0.755, -0.31), Vector3(-20, 0, 0))
	for i in 7:
		Build.part(top, Build.block(Vector3(0.02, 0.44, 0.02), 0.006), chrome, Vector3((i - 3) * 0.085, 0.42, -0.30))
	Build.part(top, Build.block(Vector3(0.05, 0.09, 0.02), 0.005), chrome, Vector3(0.33, 0.68, -0.30))
	# The coin slot has been levered open from the outside, by something with a wrench.
	Build.part(top, Build.block(Vector3(0.003, 0.05, 0.02), 0.001), Build.paint("0a0908"), Vector3(0.33, 0.69, -0.309), Vector3(0, 0, 9))
	Build.part(top, Build.block(Vector3(0.07, 0.03, 0.003), 0.001), Build.paint("efe6cf", 0.0, 0.9), Vector3(0.31, 0.60, -0.3), Vector3(0, 0, -6))
