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
const PROPS := "res://levels/garden/props/"

func _ready() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	for s: Array in SNAILS:
		var n := GardenSnail.new()
		n.size = s[1]
		_put(n, s[0], dice)
	for s: Array in SHOALS:
		_shoal(s, dice)
	for h: Array in HERD:
		var g := GardenGrazer.new()
		g.stray = h[1]
		g.young = h[2]
		_put(g, h[0], dice)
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
				f.kind = ["bloom_a", "fern", "bloom_a", "star"][dice.randi() % 4]
				f.size = dice.randf_range(0.7, 1.15)
				f.position = hit.position
				f.rotation.y = dice.randf() * TAU
				add_child(f)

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
	m.visibility_range_end = 110.0
	add_child(m)

static func floor_under(from: Node3D, at: Vector3, deep := 6.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * deep, Layers.WORLD)
	return from.get_world_3d().direct_space_state.intersect_ray(q)

static func mesh_of(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = load(PROPS + id + ".res")
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return m

static func friend() -> Player:
	var lv := Game.level as Level
	return lv.player if lv and is_instance_valid(lv.player) else null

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
