class_name LineView extends MeshInstance3D
# Draws the Line: a thin steel tube that sags when slack, straightens and hums when loaded, and glows a little when live.

const SIDES := 5
const THICK := 0.013

var _im := ImmediateMesh.new()
var _steel := StandardMaterial3D.new()
var _hum: Node
var _load := 0.0
var _thrum := 0.0

func _ready() -> void:
	top_level = true
	mesh = _im
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steel.albedo_color = Color("b9c2c6")
	_steel.metallic = 0.7
	_steel.roughness = 0.35
	_steel.emission_enabled = true
	_steel.emission = Color("8fd0ff")
	_steel.emission_energy_multiplier = 0.0
	var line := get_parent() as CoopLine
	line.clipped.connect(func(_slot: int) -> void: _thrum = 1.0)

func _process(delta: float) -> void:
	var line := get_parent() as CoopLine
	_im.clear_surfaces()
	visible = line.strung() and line.points.size() > 1
	if not visible:
		_quiet()
		return
	var pull := 0.0
	for slot in 2:
		if line.holds(slot):
			pull = maxf(pull, line.grips[slot].load)
	_load = lerpf(_load, pull, 1.0 - exp(-8.0 * delta))
	_thrum = maxf(_thrum - delta * 2.5, 0.0)
	_steel.emission_energy_multiplier = 0.55 if line.energised() else 0.03
	_sing(line)
	var rough := line.points.duplicate()
	rough[0] = _shown(line, line.ends[0], rough[0])
	rough[-1] = _shown(line, line.ends[1], rough[-1])
	var slack := maxf(line.length - line.used, 0.0) if line.locked else 0.12
	var path := RopePath.hang(rough, slack, 12)
	if _load > 0.2 or _thrum > 0.0:
		var shake := 0.012 * minf(_load, 1.5) + 0.05 * _thrum
		var t := Time.get_ticks_msec() * 0.001
		for i in range(1, path.size() - 1):
			path[i] += Vector3(sin(t * 71.0 + i), cos(t * 83.0 + i * 1.7), 0) * shake * sin(PI * float(i) / path.size())
	_tube(path)

## Where an end is drawn: a player's belt, a little forward, between the physics ticks.
func _shown(line: CoopLine, end: String, at: Vector3) -> Vector3:
	if end.begins_with("@"):
		var who := Pair.by_slot(int(end.substr(1)))
		if who:
			var here := who.get_global_transform_interpolated().origin + Vector3.UP * (CoopLine.CHEST - 0.08)
			return here + (at - here).normalized() * 0.05
	var ring := line.ring(end)
	return ring.get_global_transform_interpolated().origin if ring else at

func _tube(path: PackedVector3Array) -> void:
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _steel)
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := side.cross(along)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for k in SIDES:
			var a := TAU * k / SIDES
			var n := side * cos(a) + up * sin(a)
			out.append(n)
			ring.append(path[i] + n * THICK)
		rings.append(ring)
		normals.append(out)
	for i in path.size() - 1:
		for k in SIDES:
			var j := (k + 1) % SIDES
			for corner: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i, j), Vector2i(i, j), Vector2i(i + 1, k), Vector2i(i + 1, j)]:
				_im.surface_set_normal(normals[corner.x][corner.y])
				_im.surface_add_vertex(rings[corner.x][corner.y])
	_im.surface_end()

func _sing(line: CoopLine) -> void:
	var reeling := absf(line.grips[0].reel) > 0.1 or absf(line.grips[1].reel) > 0.1
	if reeling and line.locked and not is_instance_valid(_hum):
		_hum = Sfx.loop(&"grapple_reel", self)
	elif not reeling:
		_quiet()
	if is_instance_valid(_hum):
		# The sound alone: the rope is drawn in the world's own places, and would go along.
		if _hum is Node3D:
			(_hum as Node3D).global_position = line.points[0]
		_hum.set("volume_db", -10.0)
		_hum.set("pitch_scale", 0.8 + 0.15 * _load)

func _quiet() -> void:
	if is_instance_valid(_hum):
		_hum.queue_free()
	_hum = null
