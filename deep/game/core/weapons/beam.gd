class_name Beam extends Node3D
# The arc lance: a held arc that jumps between nearby targets, further when they are wet.

const TICK := 0.1
const CONE := 7.0
const CHAIN := 4.0
const CHAIN_WET := 8.0

var arsenal: Arsenal
var active := false
var _was := false
var _clock := 0.0
var _held := 0.0
var _mesh := ImmediateMesh.new()
var _arc := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _sound: AudioStreamPlayer3D
var _path: Array = []

func setup(owner_arsenal: Arsenal) -> void:
	arsenal = owner_arsenal
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arc.mesh = _mesh
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.material_override = Fx._glow(Color("9fd0ff"), 5.0)
	add_child(_arc)
	_light.light_color = Color("8ecbff")
	_light.omni_range = 9.0
	_light.visible = false
	add_child(_light)

func tick(delta: float) -> void:
	if active != _was:
		_was = active
		_held = 0.0
		_clock = 0.0
		if active:
			Sfx.play(&"arc_lance_fire")
			arsenal.hands.hold(&"fire_hold")
			_sound = Sfx.loop(&"arc_lance_loop", arsenal.hands)
		else:
			if arsenal.venting <= 0.0 and arsenal.current == &"arc_lance":
				arsenal.hands.stop()
			if is_instance_valid(_sound):
				_sound.queue_free()
				Sfx.play(&"arc_stop")
	if not active:
		_path.clear()
		return
	var data := arsenal.info(&"arc_lance")
	_held += delta
	arsenal.heat += data.heat_rate * delta
	_clock -= delta
	if _clock <= 0.0:
		_clock = TICK
		_zap(data)
		arsenal.hands.discharge(_held * 3.82)
	if arsenal.heat >= 1.0:
		active = false
		arsenal.overheat()

func _zap(data: WeaponData) -> void:
	var player := arsenal.player
	var eye := player.view.aim_origin()
	var ahead := player.view.forward()
	var space := player.get_world_3d().direct_space_state
	Game.make_noise(player.global_position, data.noise, player)
	Settings.rumble(data.rumble_weak, data.rumble_strong, data.rumble_time)
	_path = []
	var first := _nearest_in_cone(eye, ahead, data.reach)
	if not first:
		var ray := PhysicsRayQueryParameters3D.create(eye, eye + ahead * data.reach, Layers.WORLD)
		var wall := space.intersect_ray(ray)
		var end: Vector3 = wall.position if wall else eye + ahead * data.reach
		_path.append(end)
		if wall:
			Fx.burst(&"arc", end, wall.normal)
			if wall.collider.has_method("take_hit"):
				wall.collider.take_hit(_hit(data, end, ahead, 1.0))
		return
	var power := 1.0
	if arsenal.has_effect(&"arc_lance", &"overcharge"):
		power = lerpf(1.0, 1.8, clampf(_held / 2.5, 0.0, 1.0))
	var struck: Array[Node3D] = [first]
	var from := eye
	var index := 0
	while index < struck.size():
		var who := struck[index]
		var box := _touched(eye, ahead, data.reach) if index == 0 else null
		var at: Vector3 = box.global_position if box and box.owner_body == who else who.aim_point()
		_path.append(at)
		Fx.burst(&"arc", at, (from - at).normalized())
		if struck.size() < 3 + data.pierce:
			var next := _nearest_to(who, struck)
			if next:
				struck.append(next)
		var hit := _hit(data, at, (at - from).normalized(), power * pow(0.7, index))
		if box and box.owner_body == who:
			box.take_hit(hit)
		else:
			who.take_hit(hit)
		from = at
		index += 1

## The body part the lance is pointed straight at.
func _touched(eye: Vector3, ahead: Vector3, reach: float) -> Hitbox:
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + ahead * reach, Layers.HITBOX)
	ray.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.collider as Hitbox if hit else null

func _hit(data: WeaponData, at: Vector3, dir: Vector3, power: float) -> Hit:
	var hit := Hit.make(data.damage * TICK * power * Tuning.value(&"player_damage"), data.hit_kind, arsenal.player, at, dir, data.force)
	hit.stagger = data.stagger * TICK * 3.0
	return hit

func _nearest_in_cone(eye: Vector3, ahead: Vector3, reach: float) -> Node3D:
	var best: Node3D
	var least := CONE
	for e: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if not e.targetable() or not e.hostile_to_player():
			continue
		var to: Vector3 = e.aim_point() - eye
		if to.length() > reach + e.aim_radius():
			continue
		var off := rad_to_deg(ahead.angle_to(to.normalized())) - rad_to_deg(atan2(e.aim_radius(), to.length()))
		if off < least and AimAssist._clear(arsenal.player, eye, e.aim_point()):
			least = off
			best = e
	return best

func _nearest_to(who: Node3D, taken: Array[Node3D]) -> Node3D:
	var best: Node3D
	var least := CHAIN_WET if who.is_wet() else CHAIN
	for e: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if e in taken or not e.targetable() or not e.hostile_to_player():
			continue
		var gap: float = who.global_position.distance_to(e.global_position)
		if gap < least:
			least = gap
			best = e
	return best

func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	_light.visible = active and not _path.is_empty()
	if not _light.visible:
		return
	var from := arsenal.hands.muzzle_position()
	_light.global_position = from.lerp(_path[0], 0.35)
	_light.light_energy = randf_range(1.6, 3.4) * (0.26 if Settings.on(&"reduce_motion") else 1.0)
	var eye := arsenal.player.view.aim_origin()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for to: Vector3 in _path:
		for strand in 3:
			_bolt(from, to, eye, 0.016 if strand == 0 else 0.006)
		from = to
	_mesh.surface_end()

func _bolt(a: Vector3, b: Vector3, eye: Vector3, width: float) -> void:
	var steps := maxi(4, int(a.distance_to(b) * 1.8))
	var along := (b - a).normalized()
	var side := along.cross(((a + b) * 0.5 - eye).normalized()).normalized()
	var up := side.cross(along)
	var last := a
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var wild := sin(t * PI) * minf(a.distance_to(b) * 0.05, 0.28)
		var here := a.lerp(b, t) + side * randf_range(-wild, wild) + up * randf_range(-wild, wild)
		var w := side * width
		for v: Vector3 in [last - w, last + w, here + w, last - w, here + w, here - w]:
			_mesh.surface_add_vertex(v)
		last = here
