extends Node
# What set_apart.gd does, once the game's autoloads are there.

func run(args: PackedStringArray) -> void:
	if args[0] == "kit":
		_kit(Array(args.slice(1)))
	else:
		await _level(args[0])

func _kit(files: Array) -> void:
	if files.is_empty():
		for file in DirAccess.get_files_at("res://world/kit"):
			# Containers stand on one another, so their roofs and floors stay as they are
			if file.ends_with(".res") and not file.ends_with(".shape.res") and not file.begins_with("container"):
				files.append("res://world/kit/" + file)
	var meshes := files.map(func(f: String) -> Resource: return load(f))
	var said := _part(meshes)
	var total := 0
	for i in files.size():
		if said[i] and said[i].moved:
			Apart.put(meshes[i], said[i])
			ResourceSaver.save(meshes[i], files[i], ResourceSaver.FLAG_COMPRESS)
			total += 1
		_tell(files[i].get_file(), said[i])
	print("APART kit: %d pieces changed" % total)

func _part(meshes: Array) -> Array:
	var said := []
	said.resize(meshes.size())
	var scan := Apart.new()
	# A few at a time, or their corners fill the memory
	for from in range(0, meshes.size(), 48):
		var some := meshes.slice(from, from + 48).map(func(m: Mesh) -> Dictionary: return Apart.take(m) if m is ArrayMesh else {})
		var job := WorkerThreadPool.add_group_task(func(i: int) -> void: said[from + i] = scan.part(some[i]) if some[i] else {}, some.size())
		WorkerThreadPool.wait_for_group_task_completion(job)
	return said

func _tell(title: String, done: Dictionary) -> void:
	if done and done.first > 1e-5:
		print("apart: %s %.1f cm2 in one place, %.1f left, %d corners moved" % [title, done.first * 1e4, done.left * 1e4, done.moved])

func _level(id: String) -> void:
	var file := "res://levels/%s/geo.scn" % id
	Coop.active = OS.get_environment("FOR_TWO") != ""
	Coop.paired = Coop.active
	var level := await Afloat.open(id, get_tree())
	var scan := Apart.new()
	await scan.look(level)
	var geo := level.get_node("Geo")
	# Read anew: what the running level has hung into its own copy must not be saved
	var made: Node = (ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var shared: Node = (load(file) as PackedScene).instantiate()
	# What a level's scripts move about is often a mesh out of geo.scn as well
	var held := {}
	for m: MeshInstance3D in shared.find_children("*", "MeshInstance3D", true, false):
		held[m.mesh] = shared.get_path_to(m)
	shared.free()
	var own := {}
	for fight in scan.fights:
		if fight.one == fight.two and fight.one.node is MeshInstance3D and not fight.one.form.title and held.has((fight.one.node as MeshInstance3D).mesh):
			own[held[(fight.one.node as MeshInstance3D).mesh]] = true
	var paths := own.keys()
	var meshes := paths.map(func(p: NodePath) -> Mesh: return (made.get_node(p) as MeshInstance3D).mesh)
	var said := _part(meshes)
	var drawn := 0
	var stuck := 0
	for i in paths.size():
		_tell(String(paths[i]), said[i])
		if said[i] and said[i].left < said[i].first * 0.9:
			Apart.put(meshes[i], said[i])
			drawn += 1
		else:
			stuck += 1
			print("STUCK %s" % paths[i])
	var ways := scan.steps(geo)
	var stepped := 0
	for node: Node3D in ways:
		var twin: Node3D = made.get_node(geo.get_path_to(node))
		for slot: int in ways[node]:
			var way: Vector3 = ways[node][slot]
			stepped += 1
			if twin is MultiMeshInstance3D:
				way = twin.global_basis.inverse() * way if twin.is_inside_tree() else twin.basis.inverse() * way
				var mm := (twin as MultiMeshInstance3D).multimesh
				var wide := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
				var buffer := mm.buffer
				for k in 3:
					buffer[slot * wide + 3 + 4 * k] += way[k]
				mm.buffer = buffer
			else:
				twin.position += way
	for fight in scan.fights:
		if fight.one == fight.two and fight.one.node is MeshInstance3D and held.has((fight.one.node as MeshInstance3D).mesh):
			continue
		if not geo.is_ancestor_of(fight.one.node) and not geo.is_ancestor_of(fight.two.node):
			print("LEFT %s at %s, %.1f cm2 (%s)" % [scan.title_of(fight), fight.where.snappedf(0.01), fight.area * 1e4, fight.paints])
	# build.sh goes round again until these three are nothing
	print("APART %s: %d seen; to do: %d meshes drawn apart, %d pieces stepped back, %d meshes it cannot part" % [id, scan.fights.size(), drawn, stepped, stuck])
	if drawn or stepped:
		var packed := PackedScene.new()
		packed.pack(made)
		ResourceSaver.save(packed, file, ResourceSaver.FLAG_COMPRESS)
	made.free()
	scan.free_space()
	level.queue_free()
	Game.level = null
	Coop.active = false
	Coop.paired = false
