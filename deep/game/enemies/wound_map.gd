extends SkeletonModifier3D
# A ring of oriented stamps in bone space. The host sends that address, so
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
# The projection frame follows the hit bone, including when it goes limp.
var _axes: Array[Basis] = []
var _tiles := PackedVector2Array()
var _across := PackedVector4Array()
var _down := PackedVector4Array()
var _serial := 0
enum Stamp { SHOT, BLOW, BLAST, BURN }
var _clock := 0.0
var _frame := -1
var _shown := 0
var _sent_clock := -1.0
var _cooldown := 0.0
var _dirty := false

func bind(to: EnemyModel) -> void:
	model = to
	_centres.resize(LIMIT)
	_born.resize(LIMIT)
	_across.resize(LIMIT)
	_down.resize(LIMIT)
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
	var style := Stamp.SHOT
	var radius := 0.12
	match hit.kind:
		&"pellet": radius = 0.089
		&"melee", &"blunt":
			style = Stamp.BLOW
			radius = 0.19
		&"blast":
			style = Stamp.BLAST
			radius = clampf(model.body.body_radius, 0.24, 0.64)
		&"fire", &"arc":
			style = Stamp.BURN
			radius = -0.125 if hit.kind == &"arc" else -clampf(model.body.body_radius * 0.93, 0.21, 0.62)
	# Repeated burn ticks share a single charred area.
	if hit.kind == &"fire" and history and history.back()[2] == radius:
		return
	var ray := hit.direction.normalized()
	if ray.is_zero_approx() or (style == Stamp.BURN and absf(ray.y) > 0.99):
		ray = model.body.global_basis.z.normalized()
	var across := ray.cross(Vector3.DOWN if absf(ray.y) < 0.96 else Vector3.FORWARD).normalized()
	var down := across.cross(ray)
	# The spanner reports the forward aim ray. Its head travels down and left.
	# Preserve the vertical for a shot so the wet thread follows gravity at impact.
	_serial += 1
	var salt := absi(hash(at) ^ (_serial * 197))
	var turn := (float(salt % 137) / 136.0 - 0.5) * (0.12 if style == Stamp.SHOT else 0.58)
	if style == Stamp.BLOW:
		turn += 0.64
	elif style == Stamp.BLAST:
		turn *= 9.0
	var u := (across * cos(turn) + down * sin(turn)) * (0.5 / absf(radius))
	var v := (down * cos(turn) - across * sin(turn)) * (0.5 / absf(radius))
	# Project along the incoming ray through the padding around the hitbox.
	var inset := 0.065 if style == Stamp.SHOT or style == Stamp.BLOW else 0.0
	var mark := [sk.get_bone_name(bone), at, radius, local.basis * ray * inset,
		local.basis * u, local.basis * v, style, salt % 4]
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
		_axes.pop_front()
		_tiles.remove_at(0)
		_born.remove_at(0)
		_born.append(0.0)
	_born[history.size()] = _clock / DRY - age
	history.append(mark)
	_indices.append(bone)
	# Keep the original address for replay. The inset never changes in bone space.
	_offsets.append((mark[1] as Vector3) + (mark[3] as Vector3))
	_radii.append(mark[2])
	_axes.append(Basis(mark[4], mark[5], Vector3.ZERO))
	_tiles.append(Vector2(mark[7], mark[6]))
	active = not surfaces.is_empty()
	_cooldown = 0.0
	_dirty = true
	for paint in surfaces:
		paint.set_shader_parameter(&"born", _born)

func _process_modification_with_delta(delta: float) -> void:
	var frame := Engine.get_process_frames()
	if _frame == frame:
		return
	if delta <= 0.0 and model._ground and model.body.alive and model._ground.budget.count > 6:
		return
	_frame = frame
	if delta <= 0.0:
		delta = get_process_delta_time()
	_clock += delta
	_cooldown -= delta
	if _shown and _cooldown > 0.0 and Settings.values.quality > 0:
		return
	var cam := get_viewport().get_camera_3d()
	var dist := cam.global_position.distance_squared_to(model.global_position) if cam else INF
	var near: bool = dist < 225.0 and Settings.values.quality > 0 and model.is_visible_in_tree()
	if not near:
		if _shown:
			for paint in surfaces:
				paint.set_shader_parameter(&"count", 0)
			_shown = 0
		return
	var ground := model._ground
	if ground and model.body.alive and ground.budget.count >= 6:
		# Defer old marks on skipped poses. Bound the wait for parts moving
		# with the clip (e.g. a hand) and always apply a new hit immediately.
		if _shown and not _dirty and ground.reused and (frame + get_instance_id()) % 4 != 0:
			return
		_cooldown = 0.0
	else:
		_cooldown = 0.05 if dist > 25.0 else (0.033 if dist > 9.0 else 0.0)
	var sk := get_skeleton()
	for i in history.size():
		var pose := sk.get_bone_global_pose(_indices[i])
		var point := pose * _offsets[i]
		var u := pose.basis * _axes[i].x
		var v := pose.basis * _axes[i].y
		var extent := absf(_radii[i]) + 0.055
		_centres[i] = Vector4(point.x, point.y, point.z, extent * extent)
		_across[i] = Vector4(u.x, u.y, u.z, _tiles[i].x)
		_down[i] = Vector4(v.x, v.y, v.z, _tiles[i].y)
	# Wetness changes over 24 seconds. Upload ten times a second until the
	# newest mark has dried, without resending an unchanged stamp count.
	var drying := _clock - _sent_clock >= 0.1 and _sent_clock / DRY < _born[history.size() - 1] + 1.0
	if drying:
		_sent_clock = _clock
	for paint in surfaces:
		paint.set_shader_parameter(&"centres", _centres)
		paint.set_shader_parameter(&"across", _across)
		paint.set_shader_parameter(&"down_axis", _down)
		if _shown != history.size():
			paint.set_shader_parameter(&"count", history.size())
		if drying:
			paint.set_shader_parameter(&"clock", _clock / DRY)
	_dirty = false
	_shown = history.size()
