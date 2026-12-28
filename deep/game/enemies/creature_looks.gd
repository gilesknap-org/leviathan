extends RefCounted
# A look is chosen before the model enters the tree. No gameplay random numbers, physics
# transforms or shared materials are changed. Index -1 always means the original art.

static var _files := {}

static func rows(id: StringName) -> Array:
	if not _files.has(id):
		var path := "%s%s.looks.json" % [EnemyModel.DIR, id]
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		_files[id] = data.looks if data is Dictionary and data.get("looks") is Array else []
	return _files[id]

static func pick(looks: Array, level: StringName, spawn: String) -> int:
	var total := 0.0
	var weights := PackedFloat64Array()
	for row: Variant in looks:
		var weight := 0.0
		if row is Dictionary and (not row.has("levels") or String(level) in row.levels):
			weight = maxf(0, float(row.get("weight", 1)))
		weights.append(weight)
		total += weight
	if total <= 0.0:
		return -1
	# Adjacent spawn numbers otherwise have adjacent string hashes.
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%s" % [level, spawn]).hash()
	var roll := rng.randi() / 4294967296.0 * total
	for i in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return i
	return -1

static func select(model: EnemyModel) -> Dictionary:
	var body := model.body
	var looks := rows(body.id)
	if looks.is_empty():
		return {}
	if model.look == -2:
		var level := Game.level as Level
		var key := model.spawn_key
		if not key:
			key = str(level.get_path_to(body)) if level and level.is_ancestor_of(body) else String(body.name)
		model.look = pick(looks, Game.level_id, key)
	return looks[model.look] if model.look >= 0 and model.look < looks.size() else {}

static func dress(skeleton: Skeleton3D, look: Dictionary) -> void:
	var tints: Dictionary = look.get("tints", {})
	var materials: Dictionary = look.get("materials", {})
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name) in look.get("hide", []):
			mesh.hide()
		elif String(mesh.name) in look.get("show", []):
			mesh.show()
		for i in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var paint := mesh.get_active_material(i)
			if not paint:
				continue
			var key := paint.resource_name
			if materials.has(key) and ResourceLoader.exists(materials[key], "Material"):
				paint = load(materials[key])
				mesh.set_surface_override_material(i, paint)
			if tints.has(key) and paint is BaseMaterial3D:
				var copy := paint.duplicate() as BaseMaterial3D
				copy.albedo_color *= Color.from_string(tints[key], Color.WHITE)
				mesh.set_surface_override_material(i, copy)
	var size := clampf(float(look.get("size", 1.0)), 0.96, 1.04)
	if size != 1.0:
		var scale_skin := ScaleSkin.new()
		scale_skin.size = size
		scale_skin.roots = skeleton.get_parentless_bones()
		skeleton.add_child(scale_skin)

# Godot restores the authored pose after rendering modifiers. Physics always sees that pose.
class ScaleSkin extends SkeletonModifier3D:
	var size: float
	var roots: PackedInt32Array

	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		for bone in roots:
			sk.set_bone_pose_scale(bone, sk.get_bone_pose_scale(bone) * size)
