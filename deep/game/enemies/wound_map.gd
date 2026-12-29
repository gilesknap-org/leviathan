extends SkeletonModifier3D
# A small ring of spherical stamps in bone space. The host sends that address, so
# interpolation delay, rig pose and where the guest is standing make no difference.
const LIMIT := 12
const DRY := 24.0
var model: EnemyModel
var surfaces: Array[ShaderMaterial] = []
var history: Array = []
var _indices := PackedInt32Array()
var _offsets := PackedVector3Array()
var _radii := PackedFloat32Array()
var _centres := PackedVector4Array()
var _born := PackedFloat32Array()
var _clock := 0.0
var _frame := -1
var _shown := 0
var _sent_clock := -1.0
var _cooldown := 0.0

func bind(to: EnemyModel) -> void:
	model = to
	_centres.resize(LIMIT)
	_born.resize(LIMIT)
	active = false
	model.skeleton.add_child(self)
	model.body.damaged.connect(_hit)

func _hit(hit: Hit) -> void:
	if hit.kind in [&"fall", &"acid"] or hit.damage <= 0.0:
		return
	var bone := model.near_bone(hit)
	if bone < 0:
		return
	var sk := model.skeleton
	var local := (sk.global_transform * sk.get_bone_global_pose(bone)).affine_inverse()
	var at := local * hit.position
	var radius := 0.074
	match hit.kind:
		&"pellet": radius = 0.056
		&"melee", &"blunt": radius = 0.124
		&"blast": radius = clampf(model.body.body_radius * 0.86, 0.22, 0.64)
		&"fire": radius = -clampf(model.body.body_radius * 0.82, 0.18, 0.56)
		&"arc": radius = -0.10
	# Repeated burn ticks share a single charred area.
	if hit.kind == &"fire" and history and history.back()[2] == radius:
		return
	# A box encloses the skin. Sink the centre along the incident ray so
	# corner hits reach the surface, retaining the actual point for replay.
	var inset := minf(0.061, radius * 0.78) if radius > 0 and hit.kind != &"blast" else 0.0
	var mark := [sk.get_bone_name(bone), at, radius, local.basis * hit.direction.normalized() * inset]
	add_mark(mark)
	model.did.emit(&"wound", mark)

func snapshot() -> Array:
	var out := []
	for i in history.size():
		out.append([history[i], clampf(_clock / DRY - _born[i], 0.0, 1.0)])
	return out

func add_mark(mark: Array, age := 0.0) -> void:
	var bone := model.skeleton.find_bone(mark[0])
	if bone < 0:
		return
	if history.size() == LIMIT:
		history.pop_front()
		_indices.remove_at(0)
		_offsets.remove_at(0)
		_radii.remove_at(0)
		_born.remove_at(0)
		_born.append(0.0)
	_born[history.size()] = _clock / DRY - age
	history.append(mark)
	_indices.append(bone)
	# Keep the original address for replay. The inset never changes in bone space.
	_offsets.append((mark[1] as Vector3) + (mark[3] as Vector3))
	_radii.append(mark[2])
	active = not surfaces.is_empty()
	_cooldown = 0.0
	for paint in surfaces:
		paint.set_shader_parameter(&"born", _born)

func _process_modification_with_delta(delta: float) -> void:
	var frame := Engine.get_process_frames()
	if _frame == frame:
		return
	_frame = frame
	if delta <= 0.0:
		delta = get_process_delta_time()
	_clock += delta
	_cooldown -= delta
	var cam := get_viewport().get_camera_3d()
	var dist := cam.global_position.distance_squared_to(model.global_position) if cam else INF
	var near: bool = dist < 225.0 and Settings.values.quality > 0 and model.is_visible_in_tree()
	if not near:
		if _shown:
			for paint in surfaces:
				paint.set_shader_parameter(&"count", 0)
			_shown = 0
		return
	if _shown and _cooldown > 0.0:
		return
	_cooldown = 0.05 if dist > 25.0 else (0.033 if dist > 9.0 else 0.0)
	var sk := get_skeleton()
	for i in history.size():
		var point: Vector3 = sk.get_bone_global_pose(_indices[i]) * _offsets[i]
		_centres[i] = Vector4(point.x, point.y, point.z, _radii[i])
	# Wetness changes over 24 seconds. Upload ten times a second until the
	# newest mark has dried, without resending an unchanged stamp count.
	var drying := _clock - _sent_clock >= 0.1 and _sent_clock / DRY < _born[history.size() - 1] + 1.0
	if drying:
		_sent_clock = _clock
	for paint in surfaces:
		paint.set_shader_parameter(&"centres", _centres)
		if _shown != history.size():
			paint.set_shader_parameter(&"count", history.size())
		if drying:
			paint.set_shader_parameter(&"clock", _clock / DRY)
	_shown = history.size()
