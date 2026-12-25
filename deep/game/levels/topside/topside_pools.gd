class_name TopsidePools extends Node3D
# What lives between the tides: still water with a floor you can see, anemones that shut when you lean over, and crabs who
# have somewhere else to be. Pools are written by layout.py as Marker3Ds in group "tide_pool", radii in their metadata.

const CRABS := 12

var _anemones: Array[Node3D] = []
var _crabs: Array[Dictionary] = []
var _tick := 0.0

func _ready() -> void:
	var water := ShaderMaterial.new()
	water.shader = load("res://levels/topside/shaders/pool.gdshader")
	water.set_shader_parameter(&"ripples", load("res://world/textures/noise/water.webp"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for p: Node3D in get_tree().get_nodes_in_group(&"tide_pool"):
		var r: Vector2 = Vector2(p.get_meta(&"rx"), p.get_meta(&"rz"))
		var m := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = r * 2.5
		m.mesh = plane
		m.material_override = water
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 120.0
		add_child(m)
		m.global_position = p.global_position
		for i in 9:
			var a := rng.randf() * TAU
			var f := rng.randf_range(0.15, 0.8)
			var at := p.global_position + Vector3(cos(a) * r.x * f, 0, sin(a) * r.y * f)
			at.y -= 0.62 * (1.0 - f * f) + 0.02
			_add_anemone(at, ["e0506a", "f08a4a", "7ad0a8", "b46ad8"][rng.randi() % 4], rng.randf_range(0.7, 1.5))
	_set_down()

## On the rock itself, as soon as there is any to feel for.
func _set_down() -> void:
	await get_tree().physics_frame
	for a in _anemones:
		var at := a.global_position
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8, 1))
		if hit:
			a.global_position.y = hit.position.y - 0.005

func _add_anemone(at: Vector3, ink: String, big: float) -> void:
	var a := Node3D.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(ink)
	paint.roughness = 0.3
	paint.emission_enabled = true
	paint.emission = Color(ink)
	paint.emission_energy_multiplier = 0.18
	for i in 14:
		var arm := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.004
		c.bottom_radius = 0.012
		c.height = 0.13
		c.radial_segments = 5
		arm.mesh = c
		arm.material_override = paint
		var t := TAU * i / 14.0
		var tip := Vector3(cos(t), 1.1, sin(t)).normalized()
		arm.position = Vector3(cos(t), 0, sin(t)) * 0.03 + tip * 0.06
		arm.basis = Basis(tip.cross(Vector3.FORWARD).normalized(), tip, tip.cross(tip.cross(Vector3.FORWARD).normalized()))
		arm.visibility_range_end = 22.0
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(arm)
	add_child(a)
	a.global_position = at
	a.scale = Vector3.ONE * big
	a.set_meta(&"big", big)
	_anemones.append(a)

func _add_crabs(who: Node3D) -> void:
	for i in CRABS:
		var c := Node3D.new()
		var paint := WorldMaterials.find("paint_orange" if i % 3 else "paint_red")
		for part: Array in [[Vector3(0.075, 0.035, 0.055), Vector3(0, 0.04, 0)], [Vector3(0.03, 0.022, 0.03), Vector3(0.075, 0.045, -0.05)], [Vector3(0.03, 0.022, 0.03), Vector3(-0.075, 0.045, -0.05)]]:
			var m := MeshInstance3D.new()
			var b := SphereMesh.new()
			b.radius = 1.0
			b.height = 2.0
			b.radial_segments = 10
			b.rings = 5
			m.mesh = b
			m.scale = part[0]
			m.position = part[1]
			m.material_override = paint
			c.add_child(m)
		for k in 6:
			var leg := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.07, 0.008, 0.01)
			leg.mesh = box
			var s := -1.0 if k < 3 else 1.0
			leg.position = Vector3(0.09 * s, 0.03, (k % 3 - 1) * 0.035)
			leg.rotation.z = -0.6 * s
			leg.material_override = paint
			c.add_child(leg)
		add_child(c)
		var a := i * 2.4
		_crabs.append({node = c, home = Vector3(99.0 + sin(a) * 9.0, 0, 54.0 + cos(a * 1.7) * 26.0), run = Vector3.ZERO, t = randf() * 5.0})
		_put(_crabs[-1], _crabs[-1].home)
		if c.global_position == Vector3.ZERO:
			# Its home is under water or off the beach: no crab
			_crabs.pop_back()
			c.queue_free()
	who.set_meta(&"crabs", true)

func _put(c: Dictionary, at: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 9, at.z), Vector3(at.x, -9, at.z), 1))
	if hit and hit.position.y > -2.7:
		(c.node as Node3D).global_position = hit.position

func _physics_process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or cam.global_position.y > 16.0 or cam.global_position.x < 74.0:
		return
	if _crabs.is_empty():
		_add_crabs(self)
	_tick -= delta
	if _tick < 0.0:
		_tick = 0.1
		for a in _anemones:
			var near := a.global_position.distance_to(cam.global_position) < 2.3
			var big: float = a.get_meta(&"big")
			var want := Vector3(0.45, 0.35, 0.45) * big if near else Vector3.ONE * big
			a.scale = a.scale.lerp(want, 0.5 if near else 0.06)
	for c in _crabs:
		var node: Node3D = c.node
		var off := node.global_position - cam.global_position
		off.y = 0.0
		c.t -= delta
		if off.length() < 3.2:
			# Sideways, always, and never quite in the direction of safety
			c.run = off.normalized().rotated(Vector3.UP, sin(c.t * 2.0) * 0.6) * 2.4
			c.t = maxf(c.t, 1.2)
		elif c.t < 0.0:
			c.t = randf_range(1.0, 5.0)
			c.run = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * (0.25 if randf() < 0.5 else 0.0)
		if (c.run as Vector3).length() > 0.05:
			node.rotation.y = atan2(-c.run.x, -c.run.z) + PI / 2.0
			_put(c, node.global_position + c.run * delta)
			c.run *= exp(-0.8 * delta)
