extends RefCounted
# A look is chosen before the model enters the tree. No gameplay random numbers, physics
# transforms or shared materials are changed. Index -1 always means the original art.

static var _files := {}
static var _fixed := {}

static func rows(id: StringName) -> Array:
	if not _files.has(id):
		var path := "%s%s.looks.json" % [EnemyModel.DIR, id]
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
		_fixed[id] = data.get("fixed", {}) if data is Dictionary else {}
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

static func named(id: StringName, label: String) -> int:
	var looks := rows(id)
	for i in looks.size():
		if str(looks[i].get("name", i)) == label:
			return i
	return -1

static func label(id: StringName, index: int) -> String:
	var looks := rows(id)
	return str(looks[index].get("name", index)) if index >= 0 and index < looks.size() else ""

static func choose(id: StringName, level: StringName, key: String) -> int:
	var looks := rows(id)
	var fixed: Dictionary = _fixed[id].get(String(level), {})
	if fixed.has(key):
		return named(id, str(fixed[key]))
	# A final star covers all numbered arrivals in that wave or boss call.
	# A release ends in /release and must never inherit its host's choice.
	if key.get_file().is_valid_int():
		var group := key.get_base_dir() + "/*"
		if fixed.has(group):
			return named(id, str(fixed[group]))
	return pick(looks, level, key)

## Names of the looks that may turn up on this level.
static func _worn(id: StringName, level: StringName) -> Array[String]:
	var out: Array[String] = []
	var looks := rows(id)
	for i in looks.size():
		var row: Dictionary = looks[i]
		var open: bool = not row.has("levels") or String(level) in row.levels
		if (open and float(row.get("weight", 1)) > 0.0) or label(id, i) in _fixed[id].get(String(level), {}).values():
			out.append(label(id, i))
	return out

static func usual(id: StringName, level: StringName) -> String:
	var worn := _worn(id, level)
	return worn[0] if worn else ""

## The files those looks are read from.
static func costumes(id: StringName, level: StringName) -> Array[String]:
	var out: Array[String] = []
	for choice in _worn(id, level):
		var stem: String = rows(id)[named(id, choice)].get("model", "")
		if stem:
			out.append("%s%s.glb" % [EnemyModel.DIR, stem])
	return out

static func select(model: EnemyModel) -> Dictionary:
	var body := model.body
	var looks := rows(body.id)
	if model.look == -2:
		model.look = -1
		if looks and not Coop.guest:
			if not model.spawn_key:
				model.spawn_key = Persistent.key(body)
			model.look = choose(body.id, Game.level_id, model.spawn_key)
	return looks[model.look] if model.look >= 0 and model.look < looks.size() else {}

## A costume supplies only meshes. Keep the original scene's skeleton and clips,
## even if the artist accidentally exports other animations with the new skin.
static func _costume(sk: Skeleton3D, stem: String, inherit_materials: bool = false) -> void:
	var path := "%s%s.glb" % [EnemyModel.DIR, stem]
	if not ResourceLoader.exists(path):
		return
	var donor: Node3D = load(path).instantiate()
	var rigs := donor.find_children("*", "Skeleton3D", true, false)
	if rigs:
		var source := rigs[0] as Skeleton3D
		var meshes := source.find_children("*", "MeshInstance3D", true, false)
		var valid := not meshes.is_empty()
		for existing: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
			if "__" not in String(existing.name) and not source.find_child(existing.name, true, false):
				valid = false
		for mesh: MeshInstance3D in meshes:
			if mesh.skin:
				for bind in mesh.skin.get_bind_count():
					var label := mesh.skin.get_bind_name(bind)
					if label == &"" and sk.get_bone_name(mesh.skin.get_bind_bone(bind)) != source.get_bone_name(mesh.skin.get_bind_bone(bind)):
						valid = false
		for i in source.get_bone_count():
			if sk.find_bone(source.get_bone_name(i)) < 0:
				valid = false
		# Some wardrobes are shaped and dyed geometry cut to the base UV atlas.
		# Reuse its paints before releasing the old meshes. Keep donor resources
		# untouched so appearances can coexist and be reloaded in either order.
		if valid and inherit_materials:
			for mesh: MeshInstance3D in meshes:
				var original := sk.find_child(mesh.name, true, false) as MeshInstance3D
				if not original or not original.mesh or original.mesh.get_surface_count() != mesh.mesh.get_surface_count():
					valid = false
					break
				mesh.set_meta(&"original_skin", [original.mesh, original.skin])
				for i in mesh.mesh.get_surface_count():
					mesh.set_surface_override_material(i, original.mesh.surface_get_material(i))
		if valid:
			for old in sk.find_children("*", "MeshInstance3D", true, false):
				old.free()
			for mesh: MeshInstance3D in meshes:
				mesh.owner = null
				mesh.get_parent().remove_child(mesh)
				sk.add_child(mesh)
				mesh.skeleton = mesh.get_path_to(sk)
	donor.free()

## A separate cutscene figure can use the same wardrobe, without an Enemy.
static func actor(id: StringName, choice: String) -> Node3D:
	var scene: Node3D = load("%s%s.glb" % [EnemyModel.DIR, id]).instantiate()
	var index := named(id, choice)
	var rigs := scene.find_children("*", "Skeleton3D", true, false)
	if rigs:
		dress(rigs[0], rows(id)[index] if index >= 0 else {})
	return scene

static func dress(skeleton: Skeleton3D, look: Dictionary) -> void:
	# A later network choice can follow an already dressed resident. Restore
	# the original source before resolving the next costume or the plain look.
	for child in skeleton.get_children():
		if child is ScaleSkin:
			child.free()
		elif child is MeshInstance3D and child.has_meta(&"original_skin"):
			var original: Array = child.get_meta(&"original_skin")
			child.mesh = original[0]
			child.skin = original[1]
			child.remove_meta(&"original_skin")
	if look.get("model"):
		_costume(skeleton, look.model, look.get("inherit_materials", false))
	var parts: Dictionary = look.get("parts", {})
	var tints: Dictionary = look.get("tints", {})
	var materials: Dictionary = look.get("materials", {})
	var dyes := {}
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		# One mesh per optional insert. Only selected meshes draw.
		# The parent piece controls removal and restoration of the whole group.
		var fields := String(mesh.name).split("__")
		if fields.size() == 3:
			if parts.get(fields[1], "") != fields[2]:
				mesh.hide()
				continue
			mesh.set_meta(&"piece", fields[0])
			mesh.show()
		if String(mesh.name) in look.get("hide", []):
			mesh.hide()
		elif String(mesh.name) in look.get("show", []):
			mesh.show()
		for i in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var paint := mesh.get_active_material(i)
			if not paint:
				continue
			var key := paint.resource_name
			# The miner's imported LODs have different error scales. Keep the
			# hooked edge and head detailed for longer than the broad cloth.
			if key == "host_body":
				mesh.lod_bias = 0.23
			elif key == "host_parasite":
				mesh.lod_bias = 0.35 if mesh.name == &"arm_hook" else 0.28
			if materials.has(key) and ResourceLoader.exists(materials[key], "Material"):
				paint = load(materials[key])
				mesh.set_surface_override_material(i, paint)
			if tints.has(key) and paint is BaseMaterial3D:
				if not dyes.has(paint):
					var copy := paint.duplicate() as BaseMaterial3D
					copy.albedo_color *= Color.from_string(tints[key], Color.WHITE)
					dyes[paint] = copy
				mesh.set_surface_override_material(i, dyes[paint])
	var size := clampf(float(look.get("size", 1.0)), 0.96, 1.04)
	if size != 1.0:
		var scale_skin := ScaleSkin.new()
		scale_skin.size = size
		scale_skin.roots = skeleton.get_parentless_bones()
		skeleton.add_child(scale_skin)
		# The guest may already have ground, wound and hide modifiers.
		skeleton.move_child(scale_skin, 0)

# Godot restores the authored pose after rendering modifiers. Physics always sees that pose.
class ScaleSkin extends SkeletonModifier3D:
	var size: float
	var roots: PackedInt32Array

	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		for bone in roots:
			sk.set_bone_pose_scale(bone, sk.get_bone_pose_scale(bone) * size)
