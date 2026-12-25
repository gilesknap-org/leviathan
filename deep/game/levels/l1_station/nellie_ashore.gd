class_name NellieAshore extends Node3D
# The Nellie as the landing left her, stern to the jetty, with Tully patching her stern until the station has
# power (from cs_power on Tully is below). Origin at the waterline amidships, bow -Z.

const BOAT: PackedScene = preload("res://models/setpieces/nellie.glb")
const CRATE := preload("res://world/kit/crate_wood_small.res")
const DECK := 1.085
## Where Tully's feet are, on a crate to reach the rail, and where the torch meets the plate.
const SPOT := Vector3(-0.3, DECK + 0.45, 6.44)
const SEAM := Vector3(0.06, 1.955, 6.855)
## Seconds of the working clip with the torch lit.
const LIT := Vector2(0.5, 3.2)
const CYCLE := 4.0
const NEAR := 7.5
## Nobody further into the station than this can see the shore.
const INDOORS := -22.0

var _who: Node3D
var _tully: SurvivorBody
var _post: StaticBody3D
var _flash: OmniLight3D
var _glint: MeshInstance3D
var _sparks: GPUParticles3D
var _seam: StandardMaterial3D
var _sizzle: AudioStreamPlayer3D
var _clock := 0.0
var _rounds := 3
var _turn := PI
var _met := -100.0
var _time := 0.0
var _state := &"work"

func _ready() -> void:
	var boat: Node3D = BOAT.instantiate()
	add_child(boat)
	(boat.find_child("searchlight_beam", true, false) as Node3D).hide()
	_make_solid(boat)
	_lamp(boat, "lamp_cabin", Color("ffb066"), 0.7, 3.6)
	_lamp(boat, "lamp_deck_port", Color("ffe2b4"), 2.6, 7.0)
	_lamp(boat, "lamp_stern", Color("ffe2b4"), 1.6, 5.0)
	_who = Node3D.new()
	_who.name = "Tully"
	_who.position = SPOT
	add_child(_who)
	_tully = SurvivorBody.make(&"tully")
	_who.add_child(_tully)
	_make_work()
	var look := Timer.new()
	look.wait_time = 0.5
	look.autostart = true
	look.timeout.connect(_attend)
	add_child(look)
	_go(&"work")

func _make_solid(boat: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"metal")
	add_child(body)
	for part: String in ["hull", "wheelhouse", "deck_gear", "door", "crane"]:
		var mesh := boat.find_child(part, true, false) as MeshInstance3D
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		body.add_child(shape)
		shape.global_transform = mesh.global_transform
	_post = StaticBody3D.new()
	_post.collision_layer = Layers.WORLD
	_post.collision_mask = 0
	_post.set_meta(&"surface", &"metal")
	var round_ := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.55
	round_.shape = capsule
	round_.position = Vector3(SPOT.x, DECK + 0.775, SPOT.z)
	_post.add_child(round_)
	add_child(_post)

func _lamp(boat: Node3D, at: String, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	(boat.find_child(at, true, false) as Node3D).add_child(light)

func _make_work() -> void:
	var crate := MeshInstance3D.new()
	crate.mesh = CRATE
	crate.position = Vector3(SPOT.x, DECK, SPOT.z)
	crate.scale = Vector3(1.2, 1.0, 1.2)
	add_child(crate)
	var plate := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.62, 0.5, 0.02)
	plate.mesh = sheet
	plate.material_override = WorldMaterials.find("steel")
	plate.position = SEAM + Vector3(-0.3, -0.12, 0.005)
	_who.add_sibling(plate)
	var bead := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(0.022, 0.2, 0.022)
	bead.mesh = strip
	_seam = StandardMaterial3D.new()
	_seam.albedo_color = Color("1a1412")
	_seam.emission_enabled = true
	_seam.emission = Color("ff6a1c")
	bead.material_override = _seam
	bead.position = SEAM + Vector3(0.01, -0.04, 0.0)
	_who.add_sibling(bead)
	_flash = OmniLight3D.new()
	_flash.light_color = Color("b4d4ff")
	_flash.omni_range = 8.0
	_flash.light_volumetric_fog_energy = 0.5
	_flash.position = SEAM + Vector3(0, 0.08, -0.22)
	add_child(_flash)
	_glint = MeshInstance3D.new()
	_glint.mesh = QuadMesh.new()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.billboard_keep_scale = true
	glow.disable_fog = true
	glow.albedo_texture = load(ParticleKit.TEX % "dot")
	glow.albedo_color = Color(3.0, 4.0, 6.0)
	_glint.material_override = glow
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glint)
	_sparks = ParticleKit.build(&"sparks")
	_sparks.one_shot = false
	_sparks.explosiveness = 0.2
	_sparks.amount = 22
	add_child(_sparks)
	# Off the plate, back and down
	_sparks.transform = Transform3D(Basis.looking_at(Vector3(0.35, 0.35, -1.0)), SEAM + Vector3(0, 0, -0.03)).scaled_local(Vector3.ONE * 0.55)
	_sizzle = Sfx.loop(&"arc_loop", _flash, -17.0)
	if _sizzle:
		_sizzle.unit_size = 2.0
		_sizzle.max_distance = 24.0

## Twice a second: is anybody there to see, and has Tully gone below?
func _attend() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var seen := player == null or player.global_position.z > INDOORS
	var busy := seen and not bool(Game.flag(&"l1_power"))
	visible = seen
	_who.visible = busy
	_post.process_mode = Node.PROCESS_MODE_INHERIT if busy else Node.PROCESS_MODE_DISABLED
	_who.process_mode = Node.PROCESS_MODE_INHERIT if busy else Node.PROCESS_MODE_DISABLED
	set_process(busy)
	if not busy:
		_torch(false)
	elif _state == &"work" and player and _time - _met > 45.0 and _off(player) < NEAR:
		_met = _time
		_go(&"greet")

func _off(player: Player) -> float:
	return _who.global_position.distance_to(player.global_position)

func _go(state: StringName) -> void:
	_state = state
	_clock = 0.0
	_tully.play(&"work" if state == &"work" else &"idle", state == &"work")
	_rounds = randi_range(3, 5)

func _process(delta: float) -> void:
	_time += delta
	_clock += delta
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var want := PI
	var lit := false
	match _state:
		&"work":
			var beat := fmod(_clock, CYCLE)
			lit = beat > LIT.x and beat < LIT.y
			_tully.look(Vector3.INF, 0.0, delta)
			if _clock > CYCLE * _rounds:
				_go(&"judge")
		&"judge":
			_tully.look(to_global(SEAM), 1.0, delta)
			if _clock > 3.4:
				_go(&"work")
		&"greet", &"point":
			if player:
				var to := _who.get_parent_node_3d().to_local(player.global_position) - SPOT
				want = atan2(-to.x, -to.z)
				_tully.look(player.eye_position(), 1.0, delta)
			if _state == &"greet" and _clock > 1.1:
				_state = &"point"
				_tully.play(&"point", true)
			elif _state == &"point" and _clock > 3.2:
				_state = &"turn"
				_tully.play(&"idle")
		&"turn":
			_tully.look(to_global(SEAM), 1.0, delta)
			if _clock > 4.2:
				_go(&"work")
	_turn = lerp_angle(_turn, want, 1.0 - exp(-4.0 * delta))
	_who.rotation.y = _turn
	_torch(lit)
	_seam.emission_energy_multiplier = lerpf(_seam.emission_energy_multiplier, 9.0 if lit else 0.3, 1.0 - exp(-(9.0 if lit else 0.7) * delta))

func _torch(lit: bool) -> void:
	_sparks.emitting = lit
	_flash.visible = lit
	_glint.visible = lit
	if _sizzle:
		_sizzle.stream_paused = not lit
	if not lit:
		return
	var bright := randf_range(0.35, 1.0)
	_flash.light_energy = 3.2 * bright
	# From the far headland it is still a point of light, and shows over the bulwark
	var eye := get_viewport().get_camera_3d()
	var far := eye.global_position.distance_to(_flash.global_position) if eye else 10.0
	_glint.position = SEAM + Vector3(0, 0.4 * smoothstep(10.0, 25.0, far), -0.05)
	_glint.scale = Vector3.ONE * clampf(far * 0.014, 0.16, 1.3) * (0.6 + 0.4 * bright)
