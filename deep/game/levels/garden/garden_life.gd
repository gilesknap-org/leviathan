class_name GardenLife extends Node3D
# Everything that lives in the Garden and wants nothing: snails, ribbon fish, flowers that shut when hurried past, wardens at grass with
# their young. garden.gd adds one of these; it finds the ground itself, so nothing here needs a rebuild.

## Where: x, height to look down from, z; then what each needs.
const SNAILS := [[Vector3(-23.0, 3, -15.5), 1.0], [Vector3(-25.5, 3, -12.0), 0.7], [Vector3(-21.8, 3, -11.5), 0.55], [Vector3(-3.6, 3, -20.0), 0.9], [Vector3(-12, -1, -66), 1.1], [Vector3(9, -1, -70), 0.8], [Vector3(20, -1, -84), 1.2],
	[Vector3(-41, -2, -101), 0.8], [Vector3(-4.8, 0, -130), 0.7], [Vector3(-16, -18, -160), 1.5], [Vector3(-3, 0, -240), 0.8], [Vector3(-9, 0, -285), 1.0]]
## Middle and reach of a shoal's round, seconds for one, how many, how long.
const SHOALS := [[Vector3(-4, 2.0, -77), Vector3(19, 2.2, 11), 70.0, 16, 2.6], [Vector3(-3, 0.4, -84), Vector3(9, 0.9, 7), 38.0, 10, 1.1], [Vector3(1, -1.0, -176), Vector3(20, 3.5, 24), 95.0, 26, 3.4],
	[Vector3(-4, -13, -178), Vector3(24, 4.0, 22), 80.0, 22, 2.2], [Vector3(-6, 1.5, -246), Vector3(6.5, 1.0, 5.0), 34.0, 8, 0.9], [Vector3(0, 0.8, -286), Vector3(12, 1.4, 10), 46.0, 10, 1.2]]
const SHY := [[Vector3(0, 3, -13), 5.0, 6], [Vector3(-2, -1, -64), 8.0, 9], [Vector3(6, -1, -80), 9.0, 9], [Vector3(-14, -1, -88), 7.0, 6], [Vector3(-10, -18, -165), 9.0, 7], [Vector3(-4, 0, -246), 5.0, 5], [Vector3(1, -1, -284), 8.0, 7]]
## Home of a grown one, how far it strays, how many young.
const HERD := [[Vector3(-13, -1, -72), 5.0, 2], [Vector3(11, -1, -93), 4.0, 0], [Vector3(-14, -18, -172), 5.0, 1]]
## From how far each still counts, and the walls nobody sees through from further off than MOUTH: meadow, hollow, rope, last glade.
const SNAIL_SEEN := 45.0
const SHY_SEEN := 50.0
const GRAZER_SEEN := 95.0
const SHOAL_SEEN := 110.0
const WALLS: Array[float] = [-116.0, -231.0, -260.0]
const MOUTH := 15.0
## Middle of the duet's door, half its width, and how the duct before it opens the view. From further off nobody looks in.
const DOOR := Vector3(-36.4, -6.0, -74.0)
const DOOR_SEEN := 42.0
const PROPS := "res://levels/garden/props/"

var _folk: Array = []           # [node, its middle or null when it walks, from how far]
var _wait := 1.0
var _room: Node3D

## Whoever is out of sight sleeps: not drawn, not moved, no lamp.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.3
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	# What the host has put to sleep answers nobody, so the host counts the other's eyes as well
	var eyes := (Coop.watchers(cam) if Coop.host else [cam] as Array[Camera3D]).map(func(c: Camera3D) -> Vector3: return c.global_position)
	if _room:
		_room.visible = eyes.any(_looks_in)
	for f: Array in _folk:
		var n: Node3D = f[0]
		var at: Vector3 = f[1] if f[1] != null else n.global_position
		var reach: float = f[2] + (4.0 if n.visible else 0.0)
		var on := eyes.any(func(eye: Vector3) -> bool: return in_sight(eye, at, reach))
		if on == n.visible or (not on and n.has_method(&"settled") and not n.settled()):
			continue
		n.visible = on
		n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

## The duet's room is dear, and its door stands open to the meadow.
static func _looks_in(eye: Vector3) -> bool:
	var out := eye.x - DOOR.x
	var side := absf(eye.z - DOOR.z)
	return side < 12.0 and eye.y < 5.0 if out < 1.0 else out < DOOR_SEEN and side < 2.5 + out * 0.36

static func in_sight(eye: Vector3, at: Vector3, reach: float) -> bool:
	if eye.distance_to(at) > reach:
		return false
	for z in WALLS:
		if (eye.z > z) != (at.z > z) and absf(eye.z - z) > MOUTH:
			return false
	return true

func _ready() -> void:
	_room = get_parent().find_child("Puzzle_duet", true, false)
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	for s: Array in SNAILS:
		var n := GardenSnail.new()
		n.size = s[1]
		n.name = "Snail%d" % SNAILS.find(s)
		_put(n, s[0], dice)
		_folk.append([n, null, SNAIL_SEEN])
	for s: Array in SHOALS:
		_shoal(s, dice)
	for h: Array in HERD:
		var g := GardenGrazer.new()
		g.name = "Grazer%d" % HERD.find(h)
		g.stray = h[1]
		g.young = h[2]
		_put(g, h[0], dice)
		_folk.append([g, null, GRAZER_SEEN])
	# The ground is there to be felt for only once physics has run
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	for s: Array in SHY:
		for i: int in s[2]:
			var r := sqrt(dice.randf()) * float(s[1])
			var a := dice.randf() * TAU
			var hit := floor_under(self, s[0] + Vector3(cos(a) * r, 0, sin(a) * r), 7.0)
			if hit and hit.normal.y > 0.8:
				var f := GardenShy.new()
				# By its place in the list, so that it is the same one on both machines
				f.name = "Shy%d_%d" % [SHY.find(s), i]
				f.kind = ["bloom_a", "fern", "bloom_a", "star"][dice.randi() % 4]
				f.size = dice.randf_range(0.7, 1.15)
				f.position = hit.position
				f.ground = hit.normal
				f.rotation.y = dice.randf() * TAU
				add_child(f)
				_folk.append([f, f.position, SHY_SEEN])

func _put(n: Node3D, at: Vector3, dice: RandomNumberGenerator) -> void:
	n.position = at
	n.rotation.y = dice.randf() * TAU
	add_child(n)

func _shoal(s: Array, dice: RandomNumberGenerator) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = load(PROPS + "fish.res")
	many.instance_count = s[3]
	# They keep together in twos and threes
	var group := dice.randf()
	for i in many.instance_count:
		if i % 3 == 0:
			group = dice.randf()
		many.set_instance_transform(i, Transform3D())
		many.set_instance_custom_data(i, Color(fposmod(group + dice.randf_range(-0.03, 0.03), 1.0), s[4] * dice.randf_range(0.65, 1.2), dice.randf(), dice.randf()))
	var m := MultiMeshInstance3D.new()
	m.multimesh = many
	var paint: ShaderMaterial = (load("res://levels/garden/materials/fish.tres") as ShaderMaterial).duplicate()
	paint.set_shader_parameter(&"middle", s[0])
	paint.set_shader_parameter(&"reach", s[1])
	paint.set_shader_parameter(&"lap", s[2])
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var box: Vector3 = s[1] * 1.2 + Vector3.ONE * (s[4] + 1.0)
	m.custom_aabb = AABB(s[0] - box, box * 2.0)
	m.name = "Shoal%d" % SHOALS.find(s)
	add_child(m)
	_folk.append([m, s[0], SHOAL_SEEN])

static func floor_under(from: Node3D, at: Vector3, deep := 6.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * deep, Layers.WORLD)
	return from.get_world_3d().direct_space_state.intersect_ray(q)

## How high the water stands over this place, or far down when there is none.
static func water_over(from: Node, at: Vector3) -> float:
	for n in from.get_tree().get_nodes_in_group(&"water"):
		var pool := n as WaterVolume
		if pool:
			var p := pool.to_local(at)
			if p.y < 0.0 and p.y > -4.0 and absf(p.x) < pool.size.x * 0.5 and absf(p.z) < pool.size.z * 0.5:
				return pool.surface_y()
	return -INF

static func mesh_of(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = load(PROPS + id + ".res")
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return m

## Whichever player is nearest to this place.
static func friend(at: Vector3) -> Player:
	var lv := Game.level as Level
	return Coop.nearest(at) if lv and is_instance_valid(lv.player) else null

## The animals are baked for a world with lamps in it; here most light comes from what grows. Gives them their share of it.
static func lift(body: Node, how := 0.42) -> void:
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count() if m.mesh else 0:
			var paint := m.get_active_material(i) as StandardMaterial3D
			if not paint or not paint.albedo_texture:
				continue
			var over := ShaderMaterial.new()
			over.shader = load("res://levels/garden/lift.gdshader")
			over.set_shader_parameter(&"skin", paint.albedo_texture)
			over.set_shader_parameter(&"lift", how)
			paint = paint.duplicate() if m.get_surface_override_material(i) == null else paint
			paint.next_pass = over
			m.set_surface_override_material(i, paint)
