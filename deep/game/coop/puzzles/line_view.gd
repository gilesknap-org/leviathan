class_name LineView extends MeshInstance3D
# Draws the Line: a steel cable that sags when slack, straightens and hums when loaded, and glows a little when live.
# Only what is drawn: whoever has it on sees it come up from the left hip, well clear of the eye. The sums have it at the
# chest, which is where the eyes are when a player braces.

const SIDES := 12
const THICK := 0.01
## Pieces from one bend to the next, and round each bend.
const STEPS := 12
const TURNS := 6
## How far from a bend the cable begins to go round it.
const ROUND := 0.13
## One's own end, about the belt: this much of the eye's height below the eye, this far to the left, and this far out,
## towards where the cable goes and otherwise in front.
const DROP := 0.4
const LEFT := 0.22
const OUT := 0.38
## And on its way it keeps this far from the eye.
const CLEAR := 0.34
## From there it goes round to the back, so that nobody ever looks at the end of it.
const BACK := 0.7
## Never drawn thinner than this many pixels: a finer line breaks up into crawling dots.
const LEAST := 1.5
## Up to this many metres from the eye it trembles in full.
const SHAKES := 4.0
## Metres of cable to one turn of its strands.
const LAY := 0.14

var _cable := ArrayMesh.new()
var _steel := StandardMaterial3D.new()
var _hum: Node
var _load := 0.0
var _thrum := 0.0
## From the middle of one's own belt to where the cable leaves it.
var _out := Vector3.ZERO

func _ready() -> void:
	top_level = true
	mesh = _cable
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steel.albedo_color = Color("b9c2c6")
	_steel.albedo_texture = _strands()
	_steel.metallic = 0.55
	_steel.roughness = 0.45
	_steel.emission_enabled = true
	_steel.emission = Color("8fd0ff")
	_steel.emission_energy_multiplier = 0.0
	var line := get_parent() as CoopLine
	line.clipped.connect(func(_slot: int) -> void: _thrum = 1.0)

func _process(delta: float) -> void:
	var line := get_parent() as CoopLine
	_cable.clear_surfaces()
	visible = line.strung() and line.points.size() > 1
	if not visible:
		_out = Vector3.ZERO
		_quiet()
		return
	var pull := 0.0
	for slot in 2:
		if line.holds(slot):
			pull = maxf(pull, line.grips[slot].load)
	_load = lerpf(_load, pull, 1.0 - exp(-8.0 * delta))
	_thrum = maxf(_thrum - delta * 2.5, 0.0)
	_steel.emission_energy_multiplier = 0.55 if line.energised() else 0.006
	_sing(line)
	var bends := line.points.duplicate()
	bends[0] = _shown(line, line.ends[0], bends[0])
	bends[-1] = _shown(line, line.ends[1], bends[-1])
	var me := _seen_by(line)
	if me:
		if line.ends[1] == "@%d" % Pair.slot_of(me):
			bends.reverse()
		bends[0] = _belt(me) + _leaving(me, bends[1], delta)
	_tube(_laid(bends, maxf(line.length - line.used, 0.0) if line.locked else 0.12, me))

## The player through whose eyes this is seen, if they have the Line on.
func _seen_by(line: CoopLine) -> Player:
	var camera := get_viewport().get_camera_3d()
	for slot in 2:
		var who := Pair.by_slot(slot) if line.holds(slot) else null
		if who and who.view.camera == camera:
			return who
	return null

## Where an end is drawn: a player's belt, a little forward, between the physics ticks.
func _shown(line: CoopLine, end: String, at: Vector3) -> Vector3:
	if end.begins_with("@"):
		var who := Pair.by_slot(int(end.substr(1)))
		if who:
			var here := who.get_global_transform_interpolated().origin + Vector3.UP * CoopLine.belt(who)
			return here + (at - here).normalized() * 0.05
	var ring := line.ring(end)
	return ring.get_global_transform_interpolated().origin if ring else at

## The middle of one's own belt.
static func _belt(me: Player) -> Vector3:
	var eye := me.view.camera.global_position
	return eye + Vector3.DOWN * (eye.y - me.get_global_transform_interpolated().origin.y) * DROP

## From there to where the cable leaves it for `to`.
func _leaving(me: Player, to: Vector3, delta: float) -> Vector3:
	var from := _belt(me)
	var turned := Basis(Vector3.UP, me.view.yaw)
	var way := (to - from).normalized() * Vector3(1, 0, 1) + turned * Vector3.FORWARD * 0.25
	way *= OUT / maxf(way.length(), 0.2)
	# What leaves at the back does so beyond the lower edge of any view.
	way += turned * Vector3.BACK * maxf(way.dot(turned * Vector3.BACK), 0.0) * 0.7
	way += turned * Vector3.LEFT * LEFT
	var wall := RopePath._ray(get_world_3d().direct_space_state, from, from + way * 1.2)
	if wall:
		way = way.limit_length(maxf(from.distance_to(wall.position) - 0.06, 0.0))
	_out = _out.lerp(way, 1.0 - exp(-14.0 * delta)) if _out else way
	# On its way up it goes past the face, and not through it.
	var eye := me.view.camera.global_position
	var hip := from + _out
	var past := Geometry3D.get_closest_point_to_segment(eye, hip, to)
	var short := maxf(CLEAR - past.distance_to(eye), 0.0)
	var part := past.distance_to(hip) / maxf(to.distance_to(hip), 0.01)
	return _out + ((past - eye) * Vector3(1, 0, 1)).normalized() * short / maxf(1.0 - part, 0.3)

## The cable from bend to bend, trembling under load.
func _laid(bends: PackedVector3Array, slack: float, me: Player) -> PackedVector3Array:
	var total := maxf(RopePath.measure(bends), 0.01)
	var shake := 0.012 * minf(_load, 1.5) + 0.05 * _thrum if _load > 0.2 or _thrum > 0.0 else 0.0
	var t := Time.get_ticks_msec() * 0.001
	var out := PackedVector3Array()
	if me:
		out.append(_belt(me) + Basis(Vector3.UP, me.view.yaw) * Vector3(-LEFT, 0, BACK))
		out.append(bends[0])
	var gone := 0.0
	var eye := get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.ZERO
	for i in bends.size() - 1:
		var far := bends[i].distance_to(bends[i + 1])
		var span := RopePath.hang(PackedVector3Array([bends[i], bends[i + 1]]), slack * far / total, STEPS)
		for k in span.size():
			var s := gone + far * k / STEPS
			# From afar it would be seen as flicker and not as trembling.
			var seen := sin(PI * minf(s / total, 1.0)) * minf(SHAKES / maxf(span[k].distance_to(eye), 0.1), 1.0)
			span[k] += Vector3(sin(t * 71.0 + s * 1.3), cos(t * 83.0 + s * 1.7), 0) * shake * seen
		gone += far
		out = _joined(out, span)
	return out

## One piece after another, and round the corner where they meet.
static func _joined(a: PackedVector3Array, b: PackedVector3Array) -> PackedVector3Array:
	if a.is_empty():
		return b
	var corner := b[0]
	var near := minf(ROUND, minf(a[-1].distance_to(a[maxi(a.size() - STEPS, 0)]), corner.distance_to(b[-1])) * 0.45)
	while a.size() > 1 and a[-1].distance_to(corner) < near:
		a.remove_at(a.size() - 1)
	while b.size() > 1 and b[0].distance_to(corner) < near:
		b.remove_at(0)
	var from := corner.move_toward(a[-1], near)
	var to := corner.move_toward(b[0], near)
	for k in TURNS + 1:
		var u := float(k) / TURNS
		a.append(from.lerp(corner, u).lerp(corner.lerp(to, u), u))
	a.append_array(b)
	return a

func _tube(path: PackedVector3Array) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.ZERO
	# Half of LEAST at one metre
	var least := 0.0
	if camera:
		least = LEAST * tan(deg_to_rad(camera.fov) * 0.5) / (get_window().size.y * get_viewport().scaling_3d_scale)
	var round_ := PackedVector2Array()
	for k in SIDES + 1:
		round_.append(Vector2.from_angle(TAU * k / SIDES))
	var n := path.size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	# The strands run through the hand as the winch does, so they are counted from the far end.
	var gone := -RopePath.measure(path)
	var side := Vector3(0.62, 0.1, 0.78)
	for i in n:
		var along := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		# Carried on from the ring before, so that it never twists.
		side = (side - along * side.dot(along)).normalized()
		var up := side.cross(along)
		var at := path[i]
		var thick := maxf(THICK, least * at.distance_to(eye))
		if i > 0:
			gone += at.distance_to(path[i - 1])
		for k in SIDES + 1:
			var out := side * round_[k].x + up * round_[k].y
			points.append(at + out * thick)
			normals.append(out)
			uvs.append(Vector2(float(k) / SIDES, gone / LAY))
		if i > 0:
			for k in SIDES:
				var b := i * (SIDES + 1) + k
				var a := b - SIDES - 1
				faces.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = faces
	_cable.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cable.surface_set_material(0, _steel)

## Six strands laid round each other: dark in the grooves, and from afar nothing but steel.
static func _strands() -> ImageTexture:
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var strand := absf(sin(PI * (6.0 * x + 6.0 * y) / 64.0))
			image.set_pixel(x, y, Color.WHITE * lerpf(0.42, 1.0, sqrt(strand)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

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
