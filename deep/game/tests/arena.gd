extends Level
# Test arena: cover, two heights, stairs, a ramp, a dark end, water, walls to climb.
# F1 opens a panel that spawns anything. Also the stage for bots and balance runs.

const HALF := 20.0
const TALL := 7.5

var _rng := RandomNumberGenerator.new()
var steel: Material
var concrete: Material
var rust: Material
var entrances: Array[SpawnPoint] = []

func _enter_tree() -> void:
	super()
	_rng.seed = 7
	steel = Build.paint("454b50", 0.75, 0.55)
	concrete = Build.paint("4f4c47", 0.0, 0.92)
	rust = Build.paint("7a4a26", 0.35, 0.75)
	if not has_node("PlayerStart"):
		_build()

func solid(size: Vector3, at: Vector3, material: Material, surface := &"metal", turn := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = at
	body.rotation_degrees = turn
	body.set_meta(&"surface", surface)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	Build.part(body, Build.block(size, 0.04), material)
	add_child(body)
	return body

func _build() -> void:
	var start := Marker3D.new()
	start.name = "PlayerStart"
	start.position = Vector3(0, 0.05, 16)
	add_child(start)
	var w := HALF * 2.0
	solid(Vector3(w, 1, w), Vector3(0, -0.5, 0), concrete, &"stone")
	solid(Vector3(w, 1, w), Vector3(0, TALL + 0.5, 0), steel)
	for side: float in [-1.0, 1.0]:
		solid(Vector3(1, TALL, w), Vector3(side * (HALF + 0.5), TALL * 0.5, 0), concrete, &"stone")
		solid(Vector3(w, TALL, 1), Vector3(0, TALL * 0.5, side * (HALF + 0.5)), concrete, &"stone")
	# Pillars and rib-like buttresses.
	for x: float in [-9.0, 0.0, 9.0]:
		for z: float in [-7.0, 6.0]:
			solid(Vector3(1.3, TALL, 1.3), Vector3(x, TALL * 0.5, z), concrete, &"stone")
	# A gallery along the far wall: stairs at one end, a ramp at the other.
	solid(Vector3(26, 0.3, 5), Vector3(0, 2.85, -17.5), steel, &"grate")
	for x: float in [-12.5, -4.2, 4.2, 12.5]:
		solid(Vector3(0.3, 2.7, 0.3), Vector3(x, 1.35, -15.2), steel)
	for i in 12:
		solid(Vector3(0.5, 0.25 * (i + 1), 3), Vector3(18.8 - i * 0.5, 0.125 * (i + 1), -17.0), steel, &"grate")
	solid(Vector3(8.2, 0.3, 3), Vector3(-16.6, 1.4, -17.0), steel, &"grate", Vector3(0, 0, 21.5))
	for x: float in [-9.0, -3.0, 3.0, 9.0]:
		solid(Vector3(3.6, 0.9, 0.12), Vector3(x, 3.45, -15.1), rust)
	# Cover.
	var spots := [Vector3(-5, 0, 9), Vector3(5.5, 0, 10), Vector3(-13, 0, 3), Vector3(13, 0, 1), Vector3(-4, 0, -2), Vector3(5, 0, -3),
		Vector3(0, 0, 1.5), Vector3(-14, 0, -8), Vector3(14, 0, -9), Vector3(-15, 0, 13), Vector3(14, 0, 13)]
	for i in spots.size():
		var tall: float = [1.1, 1.5, 2.4][i % 3]
		solid(Vector3(2.6 if i % 2 else 1.4, tall, 1.4), spots[i] + Vector3.UP * tall * 0.5, rust if i % 2 else steel, &"metal", Vector3(0, i * 24, 0))
	for at: Vector3 in [Vector3(-8, 0, 12), Vector3(8.5, 0, -11), Vector3(-11, 0, -4)]:
		var barrel := ExplosiveBarrel.new()
		barrel.position = at
		add_child(barrel)
	for at: Vector3 in [Vector3(3, 0.4, 13), Vector3(3.8, 0.4, 12.6), Vector3(-17, 0.4, 0)]:
		var crate := Breakable.new()
		crate.position = at
		crate.drops = &"rivets"
		add_child(crate)
	var hook := GrapplePoint.new()
	hook.position = Vector3(6, 6.6, -14)
	add_child(hook)
	var ladder := Ladder.new()
	ladder.size = Vector3(0.8, 2.95, 0.9)
	ladder.position = Vector3(-7, 0, -14.85)
	add_child(ladder)
	var pool := WaterVolume.new()
	pool.size = Vector3(9, 0.5, 9)
	pool.position = Vector3(14.5, 0.35, 6)
	add_child(pool)
	_lights()
	_entrances()
	for spec: Array in [["rivets", Vector3(-17, 0, 17)], ["injector", Vector3(17, 0, 17)], ["shells", Vector3(0, 3.02, -18)], ["amber", Vector3(-18, 0, -12)], ["flare", Vector3(17, 0, -5)]]:
		var p := Pickup.new()
		p.kind = spec[0]
		p.amount = {"rivets": 18, "shells": 6, "flare": 2, "amber": 2}.get(spec[0], 1)
		p.position = spec[1]
		add_child(p)
	var bench := UpgradeBench.new()
	bench.position = Vector3(6, 0, 19.4)
	bench.rotation_degrees.y = 180
	add_child(bench)
	var region := NavigationRegion3D.new()
	add_child(region)

func _lights() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05070a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a7488")
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color("a8b4bc")
	world.environment = env
	add_child(world)
	for spec: Array in [[Vector3(-9, 6.4, 11), "ffc98a", 9.0], [Vector3(9, 6.4, 11), "ffc98a", 7.0], [Vector3(0, 6.6, 2), "ffd9a8", 8.0],
			[Vector3(-10, 6.4, -10), "ffb060", 6.0], [Vector3(14, 2.2, 6), "58c4d8", 4.0]]:
		var high: bool = spec[0].y > 3.0
		var lamp: Light3D = SpotLight3D.new() if high else OmniLight3D.new()
		lamp.position = spec[0]
		lamp.light_color = Color(spec[1])
		lamp.light_energy = spec[2]
		lamp.shadow_enabled = high
		if high:
			lamp.rotation_degrees.x = -90
			lamp.set(&"spot_range", 11.0)
			lamp.set(&"spot_angle", 48.0)
			Build.part(self, Build.tube(0.2, 0.32, 0.2), Build.paint("fff0d0", 0.0, 0.3, 3.0), spec[0] + Vector3.UP * 0.2)
		else:
			lamp.set(&"omni_range", 9.0)
		add_child(lamp)

func _entrances() -> void:
	for spec: Array in [[Vector3(-18, 0, -13), ""], [Vector3(18, 0, -13), ""], [Vector3(0, 0, -18.5), ""], [Vector3(-18.5, 0, 6), ""],
			[Vector3(18.5, 0, 14), ""], [Vector3(4, 3.1, -18.5), ""]]:
		var spot := SpawnPoint.new()
		spot.position = spec[0]
		add_child(spot)
		entrances.append(spot)

# ---- spawning ----------------------------------------------------------

func spawn(id: StringName, at := Vector3.INF, awake := true) -> Enemy:
	var path := "res://enemies/%s.tscn" % id
	if not ResourceLoader.exists(path):
		push_warning("No enemy %s" % id)
		return null
	var e: Enemy = (load(path) as PackedScene).instantiate()
	if e is Brood:
		(e as Brood).perches = _perches()
	add_child(e)
	if at == Vector3.INF:
		at = entrances[_rng.randi() % entrances.size()].position + Vector3(_rng.randf_range(-1, 1), 0.05, _rng.randf_range(-1, 1))
	e.global_position = at
	e.reset_physics_interpolation()
	if awake:
		e.told(player.global_position, 0.3)
	return e

## Where a brood mother may move to.
func _perches() -> Node3D:
	if not has_node("Perches"):
		var all := Node3D.new()
		all.name = "Perches"
		add_child(all)
		for spot: Vector3 in [Vector3(9.5, 0.05, -2), Vector3(-9, 0.05, -1), Vector3(0, 0.05, 11), Vector3(0, 0.05, -10)]:
			var mark := Marker3D.new()
			mark.position = spot
			all.add_child(mark)
	return get_node("Perches")

func living() -> int:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive).size()

func clear_enemies() -> void:
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()

var _panel: Control

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_F1:
		if _panel:
			_panel.queue_free()
			_panel = null
			player.set_control(true)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_panel = load("res://tests/spawn_panel.gd").new()
			_panel.arena = self
			hud.add_child(_panel)
			player.set_control(false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
