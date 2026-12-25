class_name Rehearsal
# Draws what a level is made of before the level is there, a few things in each picture, in a small view that nobody sees. The engine
# gets the shaders of every surface ready when it first draws a level, seen or not, and that held the loading screen still for 3 to 4 s.

## Milliseconds a picture may take. The next one has fewer things in it if this one took longer.
const LONG := 80.0
## What of an Environment has shaders of its own.
const EFFECTS: Array[StringName] = [&"sdfgi", &"volumetric_fog", &"ssr", &"ssao", &"ssil", &"glow"]

static func draw(level: Node, under: Node) -> void:
	var tree := under.get_tree()
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	view.add_child(camera)
	under.add_child(view)
	camera.current = true
	var worlds := level.find_children("*", "WorldEnvironment", true, false)
	if worlds and (worlds[0] as WorldEnvironment).environment:
		var air: Environment = (worlds[0] as WorldEnvironment).environment.duplicate()
		Settings.apply_environment(air)
		var on := EFFECTS.filter(func(e: StringName) -> bool: return air.get(e + "_enabled"))
		for effect: StringName in on:
			air.set(effect + "_enabled", false)
		camera.environment = air
		await tree.process_frame
		for effect: StringName in on:
			air.set(effect + "_enabled", true)
			await tree.process_frame
		# They have theirs now. Bounced light would be worked out anew for all that appears.
		for effect: StringName in on:
			air.set(effect + "_enabled", false)
	# Behind the camera first. The engine starts on their shaders, all at once in its threads, and no picture waits for them.
	var parts := _parts(level)
	for i in parts.size():
		camera.add_child(parts[i])
		if i % 40 == 39:
			await tree.process_frame
	# Then in front of it, where the picture does wait for what is not ready yet
	var share := 16
	var next := 0
	while next < parts.size():
		var last := mini(next + share, parts.size())
		for i in range(next, last):
			parts[i].position.z = -2.0
		var from := Time.get_ticks_msec()
		await tree.process_frame
		share = clampi(share * 2 if Time.get_ticks_msec() - from < LONG else share / 2, 8, 64)
		for i in range(next, last):
			parts[i].hide()
		next = last
	view.queue_free()
	await tree.process_frame
	if OS.has_environment("IDLE"):
		await tree.create_timer(float(OS.get_environment("IDLE"))).timeout

## Each mesh once with each paint it wears.
static func _parts(level: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var had := {}
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh
		var paints: Array[Material] = []
		if node is MeshInstance3D:
			mesh = node.mesh
			for i in (node as MeshInstance3D).get_surface_override_material_count():
				paints.append((node as MeshInstance3D).get_surface_override_material(i))
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		if not mesh:
			continue
		var key := [mesh, node.material_override, node.material_overlay, paints]
		if had.has(key):
			continue
		had[key] = true
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = node.material_override
		part.material_overlay = node.material_overlay
		for i in paints.size():
			part.set_surface_override_material(i, paints[i])
		part.cast_shadow = node.cast_shadow
		part.position.z = 2.0
		part.scale = Vector3.ONE * 0.01
		out.append(part)
	return out
