extends Node
# SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/creature_film.gd -- <folder> [id]
# Identical trajectories and lighting for both builds. Each strip samples eight frames.

# Measure inside the skeleton pass, between two empty modifiers. Includes
# the existing hider and spin. No test branches or clock reads in gameplay.
class Probe extends SkeletonModifier3D:
	var start: Probe
	var stamp := 0
	var samples := PackedInt32Array()
	var last := -1
	var zero_time := 0
	var calls := 0

	func _process_modification_with_delta(_dt: float) -> void:
		if start:
			var cost := Time.get_ticks_usec() - start.stamp
			calls += 1
			zero_time += int(_dt <= 0.0)
			var frame := Engine.get_process_frames()
			if frame == last:
				samples[-1] += cost
			else:
				samples.append(cost)
			last = frame
		else:
			stamp = Time.get_ticks_usec()

var camera: Camera3D
var folder: String
var kind := "host"
var stage: Node3D
var height: float

func run() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	if args.size() > 1:
		kind = args[1]
	var prefs := get_tree().root.get_node("Settings")
	prefs.volatile = true
	prefs.put(&"quality", 2)
	prefs.put(&"resolution", 1.0)
	prefs.put(&"vsync", false)
	# Xvfb presentation can take far longer than drawing the actual scene.
	RenderingServer.render_loop_enabled = false
	if kind == "review":
		for id: String in ["bench", "host", "skitter", "marks", "station"]:
			kind = id
			folder = args[0].path_join(id)
			await _take()
			await get_tree().process_frame
	else:
		await _take()

func _take() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	seed(127)
	camera = Camera3D.new()
	stage = Node3D.new()
	get_tree().root.add_child(stage)
	stage.add_child(camera)
	camera.fov = 51
	if kind in ["station", "shop"]:
		await _station()
		stage.queue_free()
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("27343a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("afc5d2")
	env.ambient_light_energy = 0.57
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	camera.environment = env
	for spec: Array in [[Vector3(-41, -138, 0), "fff0dc", 2.35], [Vector3(-17, 50, 0), "95c6ff", 1.8]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_color = Color(spec[1])
		sun.light_energy = spec[2]
		sun.shadow_enabled = true
		stage.add_child(sun)
	_floor(Vector3(14, 0.1, 14), Vector3(0, -0.05, 0))
	_floor(Vector3(4, 0.1, 10), Vector3(10, -0.054, 0), atan(0.36))
	for i in range(-12, 13):
		_floor(Vector3(4, 0.16, 0.4), Vector3(20, i * 0.16 - 0.08, -i * 0.4))
	await get_tree().physics_frame
	print("VIEW ", get_tree().root.size, " scale ", get_tree().root.scaling_3d_scale, " ", RenderingServer.get_video_adapter_name())
	if kind in ["detail", "impacts"]:
		await _details("studio", Vector3.ZERO, 0.0)
		# Replace the studio entirely before loading the workshop and its lighting.
		var old := stage
		stage = Node3D.new()
		get_tree().root.add_child(stage)
		camera.reparent(stage)
		camera.environment = null
		old.free()
		await _workshop()
	elif kind == "marks":
		await _marks()
	elif kind in ["bench", "bench_wounds"]:
		await _bench()
	else:
		var e := _make(kind)
		height = e.model.info.height
		e.model.move(0, 1.0 / 60)
		_frame(e, 0.0, 2.5)
		for i in 45:
			await get_tree().process_frame
			RenderingServer.force_draw(false, 1.0 / 60)
		for d: float in [1.0, 2.5, 6.0, 10.0, 15.0, 25.0]:
			for yaw: int in [0, 45, 90, 180]:
				_frame(e, deg_to_rad(yaw), d)
				for i in 4:
					await get_tree().process_frame
				await _shot("view_%s_%d" % [d, yaw])
				if yaw == 0:
					var rid := get_tree().root.get_viewport_rid()
					print("LOD ", kind, " ", d, " scene primitives ", RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		e.free()
		for x: int in [10, 20]:
			for action: String in ["walk", "run", "turn", "attack_a", "hit", "death"]:
				await _strip(action, x)
	stage.queue_free()
	await get_tree().process_frame

func _make(id: String) -> Enemy:
	var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
	e.name = "Subject_" + id
	stage.add_child(e)
	e.set_physics_process(false)
	e.agent.avoidance_enabled = false
	e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return e

func _floor(size: Vector3, at: Vector3, pitch := 0.0) -> void:
	var ground := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	holder.shape = shape
	ground.add_child(holder)
	ground.position = at
	ground.rotation.x = pitch
	Build.part(ground, Build.block(size, 0.012), Build.paint("445259", 0.26, 0.76))
	stage.add_child(ground)

func _frame(e: Enemy, yaw: float, distance: float, elevation := 0.14) -> void:
	var at := e.position + Vector3.UP * height * (0.68 if distance == 1.0 else 0.49)
	camera.look_at_from_position(at + Vector3(sin(yaw), elevation, -cos(yaw)).normalized() * distance, at)

func _strip(action: String, x: int) -> void:
	var e := _make(kind)
	var m := e.model
	var speed := m._stride(action, 0.0) if action in ["walk", "run"] else 0.0
	var ticks := int(m.length(action) * 60.0) if m.has_clip(action) else 78
	if action == "death":
		ticks = 92
	for i in range(-18, ticks):
		await get_tree().physics_frame
		if e.alive:
			var z := speed * (ticks * 0.5 - i) / 60.0
			e.position = Vector3(x, -z * (0.36 if x == 10 else 0.4), z)
			if action == "turn":
				e.rotation.y = maxf(i, 0) * 1.75 / ticks
			m.move(speed, 1.0 / 60.0)
			if height < 0.8:
				_frame(e, 1.22, 2.05, 0.55)
			else:
				_frame(e, 0.95, height * 1.46)
			if i == 1:
				var h := _impact(e, e.position + Vector3(0.09, height * 0.69, -0.13), &"rivet")
				match action:
					"attack_a": m.play_attack(&"attack_a", m.contact(&"attack_a"))
					"hit":
						e.damaged.emit(h)
						m.flinch(h)
					"death":
						e.damaged.emit(h)
						e.alive = false
						m.disable_hitboxes()
						m.die(h)
		if i >= 0 and i % maxi(1, ticks / 8) == 0 and i / (ticks / 8) < 8:
			await _shot("%s_%s_%d" % ["slope" if x == 10 else "stairs", action, i / (ticks / 8)])
	e.free()

func _shot(label: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false, 1.0 / 60)
	get_tree().root.get_texture().get_image().save_jpg(folder.path_join(label + ".jpg"), 0.94)

# Use the same world/area query as the spanner. No painted-on screen coordinates.
func _impact(e: Enemy, point: Vector3, cause: StringName) -> Hit:
	var eye := camera.global_position
	var dir := eye.direction_to(point)
	var ray := PhysicsRayQueryParameters3D.create(eye, point + dir * 0.35, Layers.HITBOX)
	ray.collide_with_bodies = false
	ray.collide_with_areas = true
	var found := e.get_world_3d().direct_space_state.intersect_ray(ray)
	var hit := Hit.make(22, cause, null, found.position if found else point, dir, 3.0)
	if found and found.collider is Hitbox:
		if kind == "impacts":
			return hit.scaled(found.collider.multiplier, found.collider.part)
		hit.part = found.collider.part
	return hit

func _marks() -> void:
	var e := _make("host")
	e.model.move(0, 1.0 / 60.0)
	var at := Vector3(0, 1.17, -0.11)
	camera.look_at_from_position(at + Vector3(0.14, 0.06, -0.84), at)
	for i in 30:
		await get_tree().physics_frame
		e.model.move(0, 1.0 / 60.0)
		RenderingServer.force_draw(false, 1.0 / 60.0)
	e.model.player.pause()
	for i in 2:
		await get_tree().physics_frame
		e.model.move(0, 1.0 / 60.0)
	await _shot("marks_0")
	var spots := [Vector3(0.07, 1.34, -0.11), Vector3(-0.13, 1.18, -0.11), Vector3(0.16, 1.02, -0.09), Vector3(-0.1, 0.84, -0.09)]
	for i in spots.size():
		var hit := _impact(e, spots[i], [&"rivet", &"melee", &"blast", &"fire"][i])
		print("MARK ", hit.kind, " ", hit.part, " ", hit.position)
		e.damaged.emit(hit)
		for frame in 3:
			await get_tree().process_frame
		await _shot("marks_%d" % (i + 1))
	for i in 1480:
		await get_tree().process_frame
	await _shot("marks_5")
	e.free()

func _bench() -> void:
	var crowd: Array[Enemy] = []
	var probes: Array[Probe] = []
	for i in 10:
		var e := _make(["host", "skitter", "spitter", "stalker", "warden"][i % 5])
		e.position = Vector3((i % 5 - 2) * 1.9 + (i / 5) * 0.6, 0, i / 5 * 2)
		if kind == "bench_wounds":
			# Fill the ring before timing. Exercise every material without
			# changing movement, health, aggro or the number of living actors.
			for slot in 12:
				var box := e.model.hitboxes[slot % e.model.hitboxes.size()]
				var at := box.global_position + Vector3.RIGHT * (slot - 6) * 0.012
				var mark := Hit.make(2, &"fire" if slot % 4 == 0 else &"rivet", null, at, Vector3.BACK)
				mark.part = box.part
				e.damaged.emit(mark)
		crowd.append(e)
		var start := Probe.new()
		var end := Probe.new()
		end.start = start
		var sk := e.model.skeleton
		sk.add_child(start)
		sk.move_child(start, 0)
		sk.add_child(end)
		probes.append(end)
	camera.look_at_from_position(Vector3(0, 2.6, -6.3), Vector3(0, 0.9, 0))
	var port := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var samples: Array[float] = []
	var begin := 0
	for i in 300:
		await get_tree().physics_frame
		if i == 60:
			begin = Time.get_ticks_usec()
		for e in crowd:
			e.position.z -= 0.012
			e.model.move(0.72, 1.0 / 60)
		RenderingServer.force_draw(false, 1.0 / 60)
		if i >= 60:
			samples.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
	samples.sort()
	print("TEN wall ms ", (Time.get_ticks_usec() - begin) / 240000.0, " GPU ms median ", samples[120], " p95 ", samples[228], " max ", samples.back())
	var all := 0.0
	for i in probes.size():
		var us := probes[i].samples.slice(60)
		us.sort()
		if not us:
			push_error("No modifier callback")
			continue
		var total := 0
		for sample in us:
			total += sample
		all += float(total) / us.size()
		print("POSE ", crowd[i].id, " N ", us.size(), " mean us ", float(total) / us.size(), " median ", us[us.size() / 2], " p95 ", us[int(us.size() * 0.95)])
	print("TEN mean us per skeleton ", all / probes.size())
	print("CALLBACKS ", probes[0].calls, " with zero dt ", probes[0].zero_time)
	var fitter: Variant = crowd[0].model.get("_ground")
	if fitter:
		print("SOLVE weight ", fitter._share, " interval left ", fitter._next, " step ", fitter._tick)
	if kind == "bench_wounds":
		var count := 0
		for e in crowd:
			var wounds: Variant = e.model.get("wounds")
			if wounds and wounds.surfaces:
				count += int(wounds.surfaces[0].get_shader_parameter(&"count"))
		print("TEN active wound slots ", count)
	await _shot("ten")

# The light in three fights from the first chapter. Keep the camera and its actual
# lamp fixed, rotate the subject through four angles. Seek a clear floor and sight line
# within each fight, opening the workshop entrance in this test instance.
func _station() -> void:
	var level: Level = load("res://levels/l1_station/l1_station.tscn").instantiate()
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	level.player.invulnerable = true
	level.hud.visible = false
	level.player.view.lamp_on = false
	var lamp := level.player.view.lamp.duplicate() as SpotLight3D
	camera.add_child(lamp)
	camera.make_current()
	for i in 10:
		await get_tree().physics_frame
	var space := level.get_world_3d().direct_space_state
	for fight: String in ["CommonFight", "ShopFight", "PumpFight"]:
		if kind == "shop" and fight != "ShopFight":
			continue
		if fight == "ShopFight":
			# Look down the actual entrance aisle with the split door open.
			# The closed leaves can meet exactly on the centre ray.
			var door := level.get_node("Play/DoorShop") as Door
			door.load_state(true)
			await get_tree().physics_frame
		var zone := level.get_node("Play/" + fight) as EncounterZone
		var best := -1.0
		var place := Vector3.ZERO
		var angle := 0.0
		var offsets := range(-6, 7) if fight == "ShopFight" else range(-3, 4, 2)
		var steps := 48 if fight == "ShopFight" else 16
		for dx: int in offsets:
			for dz: int in offsets:
				var at := zone.global_position + Vector3(dx, 0, dz)
				at.y = 1.5
				var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.0, Layers.WORLD))
				if not floor_hit or floor_hit.normal.y < 0.95 or absf(floor_hit.position.y) > 0.25:
					continue
				for i in steps:
					var direction := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / steps)
					var room := 16.0
					for h: float in [0.34, 1.28, 1.7]:
						var p: Vector3 = floor_hit.position + Vector3.UP * h
						var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + direction * room, Layers.WORLD))
						if wall:
							room = p.distance_to(wall.position)
					if room > best:
						best = room
						place = floor_hit.position
						angle = i * TAU / steps
		print("STATION ", fight, " ", place, " yaw ", angle, " clear ", best)
		for id: String in ["host", "skitter"]:
			var e := _make(id)
			e.position = place
			height = e.model.info.height
			e.model.move(0.0, 1.0 / 60.0)
			for d: float in [1.0, 2.5, 6.0, 15.0]:
				var at := place + Vector3.UP * minf(1.32, height * 0.62)
				var direction := Vector3.FORWARD.rotated(Vector3.UP, angle)
				camera.look_at_from_position(at + direction * d + Vector3.UP * 0.24, at)
				for i in 18:
					RenderingServer.force_draw(false, 1.0 / 60.0)
				for yaw: int in [0, 45, 90, 180]:
					e.rotation.y = angle + deg_to_rad(yaw)
					for i in 4:
						await get_tree().process_frame
					for on: bool in [false, true]:
						lamp.visible = on
						RenderingServer.force_draw(false, 1.0 / 60.0)
						await _shot("%s_%s_%s_%d_%d" % [fight, id, d, yaw, int(on)])
			e.free()
	level.queue_free()
	await get_tree().process_frame

# One isolated hit per actor. Keep the 4K pixel scale at both distances.
func _workshop() -> void:
	var level: Level = load("res://levels/l1_station/l1_station.tscn").instantiate()
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	level.player.invulnerable = true
	level.hud.visible = false
	level.player.view.lamp_on = false
	var lamp := level.player.view.lamp.duplicate() as SpotLight3D
	camera.add_child(lamp)
	lamp.visible = true
	camera.make_current()
	(level.get_node("Play/DoorShop") as Door).load_state(true)
	for i in 12:
		await get_tree().physics_frame
		RenderingServer.force_draw(false, 1.0 / 60)
	await _details("room", Vector3(22, 0, -30), PI * 0.5)
	level.queue_free()
	await get_tree().process_frame

func _details(light: String, place: Vector3, angle: float) -> void:
	var cases := ["rivet", "melee", "blast", "fire", "front", "back", "shell", "sac", "crack"]
	if kind == "impacts":
		cases = ["dust", "chips"]
	for which: String in cases:
		var small := which in ["shell", "crack", "chips"]
		var id := "skitter" if small else ("spitter" if which == "sac" else "host")
		var e := _make(id)
		e.position = place
		var turn := {"back": 2.86, "shell": 2.52, "sac": 1.1, "front": 0.35}.get(which, 0.0) as float
		e.rotation.y = angle + turn
		e.model.move(0.0, 1.0 / 60)
		var focus := Vector3(0.02, 1.22, -0.11)
		if small:
			focus = Vector3(0, 0.29, -0.08)
		elif which == "sac":
			focus = Vector3(0, 1.07, 0)
		elif which == "back":
			focus = Vector3(0, 1.47, -0.12)
		var target := place + focus.rotated(Vector3.UP, angle)
		var view := Vector3(0, 0.22 if small else 0.02, -1).rotated(Vector3.UP, angle).normalized()
		camera.look_at_from_position(target + view * 2.5, target)
		for i in 10:
			await get_tree().physics_frame
		e.model.freeze(true)
		for i in 2:
			await get_tree().physics_frame
			RenderingServer.force_draw(false, 1.0 / 60)
		for distance: float in [2.5, 6.0]:
			camera.look_at_from_position(target + view * distance, target)
			var label := "%s_%s_%s" % [light, which, distance]
			if which in ["front", "back", "shell", "sac"]:
				await _shot(label)
				continue
			var cause := &"rivet" if kind == "impacts" else (&"melee" if which == "crack" else StringName(which))
			var hit := _impact(e, target, cause)
			print("ADDRESS ", label, " ", hit.part, " ", hit.position)
			if kind == "impacts":
				Fx.clear()
				if distance == 2.5:
					e.damaged.emit(hit)
				# A second player can see the forward fan that the target
				# itself hides from a shooter looking down the shot axis.
				var offset := -0.65 if light == "studio" else 0.08
				var side := view.rotated(Vector3.UP, offset)
				while absf(offset) > 0.01:
					var wall := PhysicsRayQueryParameters3D.create(target, target + side * (distance + 0.25), Layers.WORLD)
					if not e.get_world_3d().direct_space_state.intersect_ray(wall):
						break
					offset = move_toward(offset, 0.0, 0.065)
					side = view.rotated(Vector3.UP, offset)
				camera.look_at_from_position(target + side * distance, target)
				camera.reset_physics_interpolation()
				e._bleed(hit)
				print("IMPACT ", label, " ", Fx._particles.keys())
				for frame in 43:
					await get_tree().physics_frame
					RenderingServer.force_draw(false, 1.0 / 60)
					if frame in [3, 9]:
						await _shot(label + "_%d" % frame)
				var floor_at := place + Vector3.BACK.rotated(Vector3.UP, angle) * (-0.28 if small else 0.32)
				var above := (view.rotated(Vector3.UP, 1.23) + Vector3.UP * (0.08 if small and light == "studio" else 0.83)).normalized()
				camera.look_at_from_position(floor_at + above * distance, floor_at)
				camera.reset_physics_interpolation()
				for i in 3:
					await get_tree().physics_frame
				await _shot(label + "_floor")
				Fx.clear()
			else:
				if distance == 2.5:
					e.damaged.emit(hit)
					for frame in 4:
						await get_tree().process_frame
				await _shot(label)
		e.free()
