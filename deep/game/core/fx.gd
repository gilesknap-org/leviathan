extends Node3D
# Effects: particles, decals, tracers, flashes, gibs, camera shake and hit-stop. All pooled.

## Trauma to add to the camera, already scaled for distance.
signal shaken(amount: float)
## An effect was asked for: the name of the function here, and its arguments.
signal made(what: StringName, args: Array)

const WaterStrike := preload("res://core/fx/water_strike.gd")
const Spent := preload("res://core/fx/spent.gd")
const ImpactDrop := preload("res://core/fx/impact_drop.gd")
const DROPS := 20
const CONTACT_BURSTS := 4
const DECALS := 90
const GIBS := 48
const LIGHTS := 10
const TEX := "res://core/fx/tex/%s.png"

## Shows nothing while this is set.
var muted := false
var _off := false
var _inner := 0
var _particles := {}
var _decals: Array[Decal] = []
var _decal_next := 0
var _drops: Array[ImpactDrop] = []
var _drop_next := 0
var _gibs: Array[Gib] = []
var _casings := {}
var _waves: Array[WaterStrike] = []
var _wave_next := 0
var _gib_next := 0
var _lights: Array[OmniLight3D] = []
var _light_next := 0
var _tracers: Array[Dictionary] = []
var _stop_left := 0.0
var _base_scale := 1.0
var _gib_meshes: Array[Mesh] = []
var _materials := {}
var _tracer_mesh: BoxMesh

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_off = DisplayServer.get_name() == "headless"
	if _off:
		return
	for i in LIGHTS:
		var light := OmniLight3D.new()
		light.visible = false
		light.light_specular = 0.6
		add_child(light)
		_lights.append(light)
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(1, 1, 1)
	_make_gib_parts()

func _process(delta: float) -> void:
	if _stop_left > 0.0:
		_stop_left -= delta / maxf(Engine.time_scale, 0.001)
		if _stop_left <= 0.0:
			Engine.time_scale = _base_scale
	_move_tracers(delta)

func clear() -> void:
	_stop_left = 0.0
	_base_scale = 1.0
	Engine.time_scale = 1.0
	for d in _decals:
		d.hide()
	for g in _gibs:
		g.retire()
	for wave in _waves:
		wave.hide()
	for bead in _drops:
		bead.retire()
	for t in _tracers:
		t.node.queue_free()
	_tracers.clear()

# ---- feel --------------------------------------------------------------

## Freeze time for a moment on a heavy hit.
func hit_stop(seconds: float, scale_ := 0.05) -> void:
	if Settings.on(&"reduce_motion") or _off or seconds <= _stop_left or Coop.active:
		return
	_stop_left = seconds
	Engine.time_scale = scale_

## Slow the world, for the weapon wheel. 1 restores it.
func slow_motion(scale_: float) -> void:
	if Coop.active:
		return
	_base_scale = scale_
	if _stop_left <= 0.0:
		Engine.time_scale = scale_

## Camera shake. With a position it fades to nothing at `radius`.
func shake(amount: float, at: Variant = null, radius := 14.0) -> void:
	if at != null:
		made.emit(&"shake", [amount, at, radius])
		var camera := get_viewport().get_camera_3d()
		if not camera:
			return
		amount *= clampf(1.0 - camera.global_position.distance_to(at) / radius, 0.0, 1.0)
	if amount > 0.01:
		shaken.emit(amount)

## Pad rumble that fades with distance from the camera.
func rumble_at(at: Vector3, weak: float, strong: float, time: float, radius := 12.0) -> void:
	made.emit(&"rumble_at", [at, weak, strong, time, radius])
	var camera := get_viewport().get_camera_3d()
	if camera:
		var near := clampf(1.0 - camera.global_position.distance_to(at) / radius, 0.0, 1.0)
		if near > 0.05:
			Settings.rumble(weak * near, strong * near, time)

# ---- particles and light -----------------------------------------------

## Announce an effect. True when there is nothing to draw it on.
func _hidden(what: StringName, args: Array) -> bool:
	if _inner == 0:
		made.emit(what, args)
	return _off or muted

## Emit a one-shot effect (see ParticleKit.KINDS) along `direction`.
func burst(kind: StringName, at: Vector3, direction := Vector3.UP, size := 1.0) -> void:
	if _hidden(&"burst", [kind, at, direction, size]):
		return
	if kind in [&"splash", &"wake"] and Settings.values.quality > 0:
		_wake(at, size)
	if kind == &"wake":
		return
	var amber := kind in [&"amber", &"pale_amber"]
	if amber:
		kind = &"needles" if kind == &"amber" else &"pale_needles"
	var shell := ParticleKit.SHELL.has(kind)
	var powder := kind == &"powder"
	var tint: Color = ParticleKit.SHELL.get(kind, Color("bc8f5d"))
	if shell:
		kind = &"flakes"
	elif powder:
		kind = &"sparks"
	var contact := kind in ParticleKit.CONTACT
	if contact and not _show_contact(at):
		return
	if not _particles.has(kind):
		_particles[kind] = []
	var free: GPUParticles3D
	for p: GPUParticles3D in _particles[kind]:
		if not p.emitting:
			free = p
			break
	if not free:
		if _particles[kind].size() >= (CONTACT_BURSTS if contact else 8):
			free = _particles[kind].pop_front()
		else:
			free = ParticleKit.build(kind)
			add_child(free)
		_particles[kind].append(free)
	if kind == &"flakes":
		free.set_instance_shader_parameter(&"finish", tint)
	elif kind in [&"chips", &"splinters"]:
		free.set_instance_shader_parameter(&"finish", Color(ParticleKit.KINDS[kind].a))
	elif kind == &"sparks":
		free.set_instance_shader_parameter(&"grain", powder)
		free.set_instance_shader_parameter(&"floor_y", -1e6 if powder or size < 0.1 else _floor_y(at, direction))
	elif kind in [&"needles", &"pale_needles"]:
		free.set_instance_shader_parameter(&"amber", 1.0 if amber else 0.0)
		# Break out towards the shooter, with a sideways fan clear of the wound.
		var side := direction.cross(Vector3.UP).normalized()
		at -= direction * 0.072
		direction = (-direction + 0.67 * side + Vector3.UP * 0.38).normalized()
	free.global_transform = Transform3D(_facing(direction), at).scaled_local(Vector3.ONE * size)
	free.restart()

# A single floor probe per nearby strike, shared by every filing.
func _floor_y(at: Vector3, normal: Vector3) -> float:
	if not _show_contact(at):
		return -1e6
	if normal.y > 0.93:
		return at.y
	var start := at + normal * 0.07
	var ray := PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 2.5, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit and hit.normal.y > 0.88 else -1e6

## Emit one of everything, too small to see. See Warmup.
func warm(at: Vector3) -> void:
	for kind: StringName in ParticleKit.KINDS:
		burst(kind, at, Vector3.UP, 0.01)
	for kind: StringName in [&"blood", &"ichor", &"acid", &"scorch", &"hole_metal", &"hole_stone", &"hole_wood"]:
		decal(kind, at, Vector3.UP, 0.01)
	tracer(at, at + Vector3.UP * 2.0, Color("ffc56a"), 240.0, 0.001)
	drop(&"blood", at, at, Vector3.UP, 0.01)

## The warmed effects are gone before the screen opens. Sparks two metres from the lens fill it, however small the burst.
func warmed() -> void:
	for kind: StringName in _particles:
		for p: GPUParticles3D in _particles[kind]:
			p.queue_free()
	_particles.clear()
	for bead in _drops:
		bead.retire()
	for t in _tracers:
		t.node.queue_free()
	_tracers.clear()

func flash(at: Vector3, color: Color, energy: float, reach: float, time: float) -> void:
	if _hidden(&"flash", [at, color, energy, reach, time]):
		return
	var light := _lights[_light_next]
	_light_next = (_light_next + 1) % LIGHTS
	light.global_position = at
	light.light_color = color
	# Reduce only short gun and strike flashes when requested.
	# Keep the range, packet, lifetime and all story lighting intact.
	var short := time <= 0.081
	light.light_energy = energy * (0.18 if short and Settings.on(&"reduce_motion") else 1.0)
	light.omni_range = reach
	light.visible = true
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, time).set_ease(Tween.EASE_OUT)
	tween.tween_callback(light.hide)

func tracer(from: Vector3, to: Vector3, color := Color("ffc56a"), speed := 240.0, width := 0.018) -> void:
	if from.distance_to(to) < 1.5 or _hidden(&"tracer", [from, to, color, speed, width]):
		return
	var node := MeshInstance3D.new()
	node.mesh = _tracer_mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = _glow(color, 2.1)
	width *= 0.29 if Settings.on(&"reduce_motion") else 0.54
	add_child(node)
	node.global_transform = Transform3D(_facing(to - from), from)
	node.scale = Vector3(width, width, 0.01)
	# From a little way out, or it fills the view as a fat bar beside the muzzle.
	_tracers.append({node = node, from = from, to = to, at = minf(2.5, from.distance_to(to) * 0.4), speed = speed, width = width})

func _move_tracers(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		var t: Dictionary = _tracers[i]
		var node: MeshInstance3D = t.node
		var length: float = t.from.distance_to(t.to)
		var tail: float = t.at
		t.at += t.speed * delta
		if tail >= length:
			node.queue_free()
			_tracers.remove_at(i)
			continue
		var head := minf(t.at + 2.5, length)
		var a: Vector3 = t.from.lerp(t.to, tail / length)
		var b: Vector3 = t.from.lerp(t.to, head / length)
		node.global_position = (a + b) * 0.5
		node.scale = Vector3(t.width, t.width, maxf(a.distance_to(b), 0.01))

# ---- surfaces and decals -----------------------------------------------

func _wake(at: Vector3, size: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not eye or eye.global_position.distance_squared_to(at) > 625.0:
		return
	if _waves.size() < 8:
		var wave := WaterStrike.new()
		add_child(wave)
		_waves.append(wave)
	_waves[_wave_next].start(at, size)
	_wave_next = (_wave_next + 1) % 8

## Wading areas and the sea are not bullet colliders. Look for the first
## surface the completed ray went through. No new hits or impact sounds.
func cross_water(from: Vector3, to: Vector3, size: float) -> void:
	if from.y <= to.y or muted:
		return
	var top := to.y + 0.005
	var where: Vector3
	for node: Node3D in get_tree().get_nodes_in_group(&"water"):
		var y := node.global_position.y
		if y >= from.y or y <= top:
			continue
		var half: Vector2
		if node is WaterVolume:
			half = Vector2(node.size.x, node.size.z) * 0.5
		elif node is MeshInstance3D and node.mesh is PlaneMesh and node.is_visible_in_tree():
			half = node.mesh.size * 0.5
		else:
			continue
		var point := from.lerp(to, (from.y - y) / (from.y - to.y))
		var local := node.to_local(point)
		if absf(local.x) <= half.x and absf(local.z) <= half.y:
			where = point
			top = y
	if top > to.y + 0.005:
		burst(&"wake", where, Vector3.UP, size)

func impact(surface: StringName, at: Vector3, normal: Vector3, size := 1.0) -> void:
	match surface:
		&"metal", &"grate":
			burst(&"sparks", at, normal, size)
			decal(&"hole_metal", at, normal, 0.16 * size)
			flash(at + normal * 0.1, Color("ffb050"), 0.7, 2.0, 0.08)
		&"wood":
			burst(&"splinters", at, normal, size)
			burst(&"dust", at, normal, 0.6 * size)
			decal(&"hole_wood", at, normal, 0.23 * size)
		&"water":
			burst(&"splash", at, Vector3.UP, size)
		&"flesh":
			burst(&"blood", at, normal, size)
			decal(&"blood", at, normal, 0.19 * size)
		&"grass", &"dirt":
			burst(&"blades" if surface == &"grass" else &"soil", at, normal, size)
			burst(&"soil", at, normal, 0.8 * size)
			decal(&"hole_stone", at, normal, 0.2 * size, Color("3b2c1c"))
		&"sand":
			burst(&"sand", at, normal, size)
			burst(&"sand_puff", at, normal, size)
			decal(&"hole_stone", at, normal, 0.26 * size, Color("8a7858"))
		_:
			burst(&"chips", at, normal, size)
			burst(&"dust", at, normal, size)
			decal(&"hole_stone", at, normal, 0.24 * size)
	Sfx.play(StringName("impact_" + surface), at, -4.0)

## kinds: blood, ichor, acid, scorch, hole_metal, hole_stone, hole_wood
func decal(kind: StringName, at: Vector3, normal: Vector3, size: float, tint := Color.WHITE) -> void:
	if _hidden(&"decal", [kind, at, normal, size, tint]):
		return
	var d: Decal
	if _decals.size() < DECALS:
		d = Decal.new()
		d.cull_mask = 1
		d.distance_fade_enabled = true
		d.distance_fade_begin = 24.0
		d.distance_fade_length = 8.0
		add_child(d)
		_decals.append(d)
	else:
		d = _decals[_decal_next]
		_decal_next = (_decal_next + 1) % DECALS
	var tex: String = {&"blood": "blood_%d" % (randi() % 4), &"ichor": "ichor_%d" % (randi() % 2)}.get(kind, String(kind))
	d.texture_albedo = load(TEX % tex)
	# A decal's glow ignores its transparency, so it has a picture of its own, black round the edge.
	d.texture_emission = load(TEX % "acid_glow") if kind == &"acid" else null
	d.emission_energy = 0.4
	if kind == &"hole_metal":
		d.texture_emission = load(TEX % "score")
		d.emission_energy = 0.24
	d.modulate = tint
	d.size = Vector3(size, 0.35, size)
	d.normal_fade = 0.3
	var basis_ := _facing(normal) * Basis(Vector3.RIGHT, -PI / 2)
	d.global_transform = Transform3D(basis_ * Basis(Vector3.UP, randf() * TAU), at)
	d.show()

## Blood on whatever is behind a body that was just hit.
func spray(at: Vector3, direction: Vector3, kind := &"blood", size := 1.0, surface := &"", weak := false) -> void:
	if surface:
		# Send even on Low. The other player has their own camera and settings.
		var spray_kind := &"needles" if kind == &"blood" else &"pale_needles"
		if weak:
			spray_kind = &"amber" if kind == &"blood" else &"pale_amber"
		burst(spray_kind, at, direction, size)
		if surface in [&"lint", &"flakes"] or ParticleKit.SHELL.has(surface):
			burst(surface, at - direction * 0.06, (Vector3.UP * 0.36 - direction).normalized(), size)
	else:
		burst(&"blood" if kind == &"blood" else &"ichor", at, direction, size)
		if kind == &"blood":
			burst(&"mist", at, direction, size)
			burst(&"puff", at - direction * 0.05, -direction, size)
		# And some of it back out of the wound, or the body hides all there is to see from whoever struck.
		burst(&"splat" if kind == &"blood" else &"splat_pale", at - direction * 0.05, (Vector3.UP * 0.35 - direction).normalized(), size)
	if _off:
		return
	var space := get_world_3d().direct_space_state
	for dir: Vector3 in [(direction + Vector3.DOWN * 0.25).normalized(), (direction * 0.4 + Vector3.DOWN).normalized()]:
		var query := PhysicsRayQueryParameters3D.create(at, at + dir * 3.2, Layers.WORLD)
		var hit := space.intersect_ray(query)
		if hit:
			var width := randf_range(0.5, 1.1) * size
			if surface:
				drop(&"ichor" if weak else kind, at, hit.position, hit.normal, width * 0.12)
			else:
				decal(kind, hit.position, hit.normal, width * 0.34)

func _show_contact(at: Vector3) -> bool:
	var eye := get_viewport().get_camera_3d()
	return Settings.values.quality > 0 and eye and eye.global_position.distance_squared_to(at) < 144.0

func drop(kind: StringName, at: Vector3, to: Vector3, normal: Vector3, size: float) -> void:
	if _hidden(&"drop", [kind, at, to, normal, size]):
		return
	# Keep the same choices and random draw count as decal(), even if culled.
	var tex := {&"blood": "blood_%d" % (randi() % 4), &"ichor": "ichor_%d" % (randi() % 2)}
	var turn := randf() * TAU
	if not _show_contact(at):
		return
	var bead: ImpactDrop
	if _drops.size() < DROPS:
		bead = ImpactDrop.new()
		add_child(bead)
		_drops.append(bead)
	else:
		bead = _drops[_drop_next]
		_drop_next = (_drop_next + 1) % DROPS
	var basis_ := _facing(normal) * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, turn)
	var tint: Material = _materials[&"meat" if kind == &"blood" else &"ichor"]
	bead.launch(at, Transform3D(basis_, to), size, tint, load(TEX % tex[kind]))

# ---- debris ------------------------------------------------------------

func gibs(at: Vector3, direction: Vector3, count: int, pale := false, power := 5.0) -> void:
	var hidden := _hidden(&"gibs", [at, direction, count, pale, power])
	_inner += 1
	burst(&"gore" if not pale else &"ichor", at, Vector3.UP, 1.3)
	_inner -= 1
	if hidden:
		return
	for i in count:
		var g := _next_gib()
		g.wet = not pale
		g.sound = &"gib"
		var away := (direction + Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 1.1), randf_range(-0.8, 0.8))).normalized()
		var size := randf_range(0.07, 0.17)
		g.throw(Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE), at + away * 0.2),
			away * power * randf_range(0.5, 1.2), _gib_meshes[randi() % _gib_meshes.size()], _materials[&"ichor" if pale else &"meat"], size * 0.7, 9.0, size)

## Throw any mesh as debris, for example a torn-off limb or an ejected casing.
func scrap(mesh: Mesh, material: Material, from: Transform3D, velocity: Vector3, radius := 0.06, life := 8.0, sound := &"", wet := false) -> void:
	if _off or not mesh:
		return
	var g := _next_gib()
	g.wet = wet
	g.sound = sound
	g.throw(from, velocity, mesh, material, radius, life)

## A torn-off part that brings its own meshes. False when nothing is shown: it then remains the caller's.
func limb(part: Node3D, from: Transform3D, velocity: Vector3, radius: float, life: float, sound: StringName, wet: bool) -> bool:
	if _off:
		return false
	var g := _next_gib()
	g.wet = wet
	g.sound = sound
	g.throw(from, velocity, null, null, radius, life)
	g.carry(part)
	return true

## What a gun throws out: &"collar" from the rivet gun, &"shell" from the breacher.
func casing(kind: StringName, from: Vector3, velocity: Vector3) -> void:
	if _off:
		return
	scrap(case(kind), null, Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)), from),
		velocity, 0.02, 5.0, &"casing")

func case(kind: StringName) -> Mesh:
	if not _casings.has(kind):
		_casings[kind] = Spent.build(kind == &"shell")
	return _casings[kind]

func _next_gib() -> Gib:
	if _gibs.size() < GIBS:
		var fresh := Gib.new()
		add_child(fresh)
		_gibs.append(fresh)
		return fresh
	_gib_next = (_gib_next + 1) % GIBS
	return _gibs[_gib_next]

func _make_gib_parts() -> void:
	for i in 4:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 7
		sphere.rings = 4
		var tool := SurfaceTool.new()
		tool.create_from(sphere, 0)
		var arrays := tool.commit_to_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j in points.size():
			var v := points[j] * 1.6
			var n := sin(v.x * 5.1 + i * 2.0) * cos(v.y * 6.3 + i) * 0.35 + sin(v.z * 7.7 + i * 1.3) * 0.2
			points[j] = v * (1.0 + n) * Vector3(1.0, 0.62 + 0.1 * i, 0.8)
		arrays[Mesh.ARRAY_VERTEX] = points
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_gib_meshes.append(mesh)
	for spec: Array in [[&"meat", "5a0f0e", 0.25], [&"ichor", "b8ad93", 0.4]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(spec[1])
		m.roughness = spec[2]
		_materials[spec[0]] = m

# ---- bigger things -----------------------------------------------------

## Damage everything hurtable in a sphere, falling off to the edge, blocked by walls. It looks at 48 things within reach, and pieces of
## floor and wall count: among many of them it misses whoever stands there. `sure` asks only for what can be hurt, and misses nobody.
func explosion(at: Vector3, radius: float, damage: float, source: Node = null, kind := &"blast", acid := false, sure := false) -> void:
	if acid:
		burst(&"acid", at, Vector3.UP, 1.6)
		burst(&"acid_haze", at, Vector3.UP, 1.2)
		flash(at, Color("b8ff40"), 4.0, radius * 1.8, 0.3)
	else:
		burst(&"fireball", at, Vector3.UP)
		burst(&"black_smoke", at + Vector3.UP * 0.4, Vector3.UP)
		burst(&"sparks_big", at, Vector3.UP)
		burst(&"embers", at, Vector3.UP)
		flash(at + Vector3.UP * 0.3, Color("ffa848"), 14.0, radius * 3.0, 0.5)
	decal(&"acid" if acid else &"scorch", at, Vector3.UP, radius * 1.1)
	Sfx.play(&"acid_burst" if acid else &"explosion", at, 4.0)
	shake(0.9, at, radius * 4.0)
	rumble_at(at, 0.7, 1.0, 0.45, radius * 4.0)
	Game.make_noise(at, 45.0, source)
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = (Layers.FRAGILE if sure else Layers.WORLD) | Layers.BODIES
	for found in space.intersect_shape(query, 48):
		var body: Node3D = found.collider
		if not body.has_method("take_hit") or body == source:
			continue
		var centre := body.global_position + Vector3.UP * (0.0 if body.is_in_group("scenery") else 0.7)
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, centre, Layers.WORLD)
		if body is CollisionObject3D:
			ray.exclude = [(body as CollisionObject3D).get_rid()]
		if space.intersect_ray(ray):
			continue
		var near := 1.0 - clampf(at.distance_to(centre) / (radius + 0.6), 0.0, 1.0)
		var hit := Hit.make(damage * (0.35 + 0.65 * near), kind, source, centre, (centre - at).normalized(), 12.0 * near)
		hit.stagger = damage
		body.take_hit(hit)

func _glow(color: Color, energy: float) -> StandardMaterial3D:
	if not _materials.has(color):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy)
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_materials[color] = m
	return _materials[color]

## A basis whose -Z points along `direction`.
static func _facing(direction: Vector3) -> Basis:
	if direction.length_squared() < 0.0001:
		return Basis.IDENTITY
	var d := direction.normalized()
	return Basis.looking_at(d, Vector3.RIGHT if absf(d.y) > 0.98 else Vector3.UP)
