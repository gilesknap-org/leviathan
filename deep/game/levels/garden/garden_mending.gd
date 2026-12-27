class_name GardenMending extends Node3D
# The two cuts one mends by hand. Light: lead it from flower to flower into the cut. Water: two cushions pressed at once fill the bulb
# that hangs over it; they rise slowly enough for one, and somebody small likes to help. garden.gd adds this; flags carry the state.
# With two the cushions come up at once, so it takes one on each. Each machine reckons for itself, and the host says when it is done.

const SOURCE := Vector3(22.0, -2, -62.5)
const FIRST := Vector3(28.4, -2, -57.0)
const SECOND := Vector3(29.4, -2, -65.0)
const CUT_LIGHT := Vector3(34.4, -3.2, -60.0)
const PADS: Array[Vector3] = [Vector3(28.2, -2, -72.2), Vector3(32.8, -2, -73.6)]
const BULB := Vector3(33.2, -2, -78.2)
const CUT_WATER := Vector3(36.0, -4.0, -77.0)
const RISE := 9.0               # seconds a cushion takes to come up again
const RISE_TWO := 1.4

var source: GardenDish
var first: GardenDish
var second: GardenDish
var pads: Array[Node3D] = []
var pressed: Array[float] = [0.0, 0.0]
var _on: Array[float] = [0.0, 0.0]
var _beads: Array = [[], []]
var _bladder: Node3D
var _water: MeshInstance3D
var _pour := CPUParticles3D.new()
var _level := 0.0
var _held := 0.0
var _asked := -1
var _ready_ := false
var _alone := 0.0
var _saved: Array = [0, 0]

func _init() -> void:
	name = "Mending"
	add_to_group(&"persistent")

func save_key() -> String:
	return Persistent.key(self)

## How the two flowers stand; the cuts themselves are flags.
func save_state() -> Variant:
	return [first.value, second.value] if _ready_ else _saved

func load_state(value: Variant) -> void:
	if value is Array and value.size() == 2:
		_saved = [int(value[0]), int(value[1])]

## Guest: how the host has the flowers.
func show_state(value: Variant) -> void:
	load_state(value)
	if _ready_:
		first.value = clampi(_saved[0], 0, first.aims.size() - 1)
		second.value = clampi(_saved[1], 0, second.aims.size() - 1)

func _ready() -> void:
	Game.flag_changed.connect(_on_flag)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	source = _dish("DishSource", SOURCE)
	first = _dish("DishA", FIRST)
	second = _dish("DishB", SECOND)
	source.enabled = false
	source.aims = [first.heart()]
	source.lit = 1.0
	first.aims = [first.heart() + Vector3(-1.5, 6, 2), second.heart(), Vector3(24, 3, -52)]
	second.aims = [second.heart() + Vector3(-5, 3, -5), Vector3(25, -5.8, -60), CUT_LIGHT, second.heart() + Vector3(0.5, 6, -1)]
	first.value = _saved[0]
	second.value = _saved[1]
	for d: GardenDish in [source, first, second]:
		d._dir = d._want()
	first.add_to_group(&"biscuit_spot")
	first.set_meta(&"flag", &"garden_light")
	for i in 2:
		var pad := GardenLife.mesh_of("pad")
		pad.name = "Pad%d" % i
		pad.position = _ground(PADS[i])
		add_child(pad)
		pads.append(pad)
		pad.add_to_group(&"biscuit_spot")
		pad.set_meta(&"flag", &"garden_water")
	_bladder = Node3D.new()
	_bladder.position = _ground(BULB)
	add_child(_bladder)
	var to := CUT_WATER - _bladder.position
	_bladder.rotation.y = atan2(-to.z, to.x)
	_bladder.add_child(GardenLife.mesh_of("bladder"))
	_water = GardenLife.mesh_of("bulb")
	_water.position.y = 1.12
	_bladder.add_child(_water)
	for i in 2:
		for k in 7:
			var a := pads[i].position.lerp(_bladder.position, (k + 1.6) / 9.0)
			var bead := GardenLife.mesh_of("bead")
			bead.position = _ground(a + Vector3(sin(k * 1.3 + i) * 0.25, 2.5, cos(k * 1.7) * 0.2))
			add_child(bead)
			_beads[i].append(bead)
	_stream()
	if Game.flag(&"garden_light"):
		first.value = 1
		second.value = 2
		first.enabled = false
		second.enabled = false
	if Game.flag(&"garden_water"):
		pressed = [1.0, 1.0]
		_level = 1.0
	_ready_ = true

func _ground(at: Vector3) -> Vector3:
	var hit := GardenLife.floor_under(self, at, 8.0)
	return hit.position if hit else Vector3(at.x, -5.7, at.z)

func _dish(id: String, at: Vector3) -> GardenDish:
	var d := GardenDish.new()
	d.name = id
	d.position = _ground(at)
	add_child(d)
	return d

func _stream() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.24
	drop.radial_segments = 6
	drop.rings = 4
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.6, 0.9, 1.0, 0.75)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.emission_enabled = true
	paint.emission = Color("5fc8ff")
	paint.emission_energy_multiplier = 0.7
	paint.roughness = 0.1
	drop.material = paint
	_pour.mesh = drop
	_pour.amount = 90
	_pour.lifetime = 1.1
	_pour.emitting = false
	_pour.particle_flag_align_y = true
	_pour.position = Vector3(0.95, 2.45, 0)
	_pour.direction = Vector3(1, 0.05, 0)
	_pour.spread = 5.0
	_pour.initial_velocity_min = 2.4
	_pour.initial_velocity_max = 3.0
	_pour.gravity = Vector3(0, -7, 0)
	_bladder.add_child(_pour)

func _physics_process(delta: float) -> void:
	if not _ready_:
		return
	_lead_light(delta)
	_press_water(delta)

func _lead_light(delta: float) -> void:
	var one := source.lit > 0.5 and source.settled()
	first.lit = 1.0 if one else 0.0
	second.lit = 1.0 if one and first.value == 1 and first.settled() else 0.0
	if Game.flag(&"garden_light"):
		return
	_held = _held + delta if second.lit > 0.5 and second.value == 2 and second.settled() else 0.0
	if _held > 1.0 and not Coop.guest:
		_chord(second.heart())
		Game.set_flag(&"garden_light")

## Here or on the host's machine: it is done.
func _on_flag(id: StringName, value: Variant) -> void:
	if not value or not _ready_:
		return
	if id == &"garden_light":
		first.enabled = false
		second.enabled = false
	elif id == &"garden_water":
		_pour.emitting = true
		get_tree().create_timer(10.0, false).timeout.connect(func() -> void: _pour.emitting = false)

## Somebody for each cushion.
func _two() -> bool:
	return Coop.active and Coop.paired and _alone < CoopTale.ALONE

func _press_water(delta: float) -> void:
	var done: bool = Game.flag(&"garden_water")
	var level := Game.level as Level
	var small: Biscuit = level.get("biscuit") if level else null
	_alone = 0.0 if Coop.together() else _alone + delta
	var rise := RISE_TWO if _two() else RISE
	for i in 2:
		var by_player := false
		for who in Coop.players():
			by_player = by_player or _stands(who, i)
		var held := by_player or (is_instance_valid(small) and _stands(small, i))
		if held and _on[i] <= 0.0 and not done:
			if not Coop.guest:
				Sfx.play(StringName("garden_note_%d" % [4, 7][i]), pads[i].global_position)
			if level.has_method(&"ring"):
				level.ring(pads[i].global_position)
		_on[i] = _on[i] + delta if held else 0.0
		pressed[i] = move_toward(pressed[i], 1.0 if held or done else 0.0, delta / (0.5 if held or done else rise))
		pads[i].scale.y = 1.0 - 0.72 * pressed[i]
		for k in 7:
			_beads[i][k].set_instance_shader_parameter(&"struck", clampf(pressed[i] * 8.0 - k, 0.0, 1.0) * 0.9)
		if by_player and not done and not Coop.guest and not _two():
			_ask(small, i)
	var both := pressed[0] > 0.25 and pressed[1] > 0.25
	_level = move_toward(_level, 1.0 if both or done else 0.42 * maxf(pressed[0], pressed[1]), delta * (0.45 if both else 0.7))
	_water.scale = Vector3(0.45 + 0.6 * _level, 0.12 + 1.25 * _level, 0.45 + 0.6 * _level)
	_water.set_instance_shader_parameter(&"struck", _level * 0.4)
	if Coop.guest:
		return
	if _level >= 1.0 and not done:
		Sfx.play(&"garden_open", _bladder.global_position + Vector3.UP * 2.0)
		_chord(_bladder.global_position + Vector3.UP * 1.5)
		Game.set_flag(&"garden_water")
		if _asked >= 0 and is_instance_valid(small):
			small.set_following(true)
			small.model.feel("happy")
		_asked = -1
	elif _asked >= 0 and is_instance_valid(small) and _on[1 - _asked] <= 0.0 and Coop.nearest(pads[_asked].global_position).global_position.distance_to(pads[_asked].global_position) > 9.0:
		small.set_following(true)          # nobody is playing any more
		_asked = -1

func _stands(who: Node3D, i: int) -> bool:
	var off := who.global_position - pads[i].global_position
	return Vector2(off.x, off.z).length() < 1.15 and absf(off.y) < 1.2

## Somebody small has seen how it goes, and takes the other cushion.
func _ask(small: Biscuit, mine: int) -> void:
	if not is_instance_valid(small) or _on[mine] < 1.2 or not small.is_physics_processing():
		return
	var other := 1 - mine
	if _asked != other:
		_asked = other
		small.following = false
		small.go(pads[other].global_position)
	elif small.doing == Biscuit.Do.WAIT and not _stands(small, other):
		small.go(pads[other].global_position)

func _chord(at: Vector3) -> void:
	for n: int in [3, 5, 8]:
		Sfx.play(StringName("garden_note_%d" % n), at)
		await get_tree().create_timer(0.16, false).timeout
