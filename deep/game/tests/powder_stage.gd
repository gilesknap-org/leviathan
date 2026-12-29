extends Node
# Film real rivets striking test panels in the arena and both guns directly
# through the player's camera. Drive the same burst clock on both versions.
const MATERIALS := {metal = "steel", stone = "concrete", wood = "wood", water = "water", flesh = "flesh_prop"}
const IMPACT := [0, 1, 2, 4, 7, 11, 16, 25]
const FIRE := [0, 1, 2, 3, 5, 9, 15, 24]
const DETAIL := [0, 2, 5, 15]
var detail := false
var last := false
var out: String
var level: Level
var player: Player
var camera := Camera3D.new()
var center := Vector3(0, 1.55, 12)
var panel: StaticBody3D
var _start_us := 0
var _nodes_us := 0
var _benchmark := false

func _begin_frame() -> void:
	_start_us = Time.get_ticks_usec()

func _process(_delta: float) -> void:
	if lens:
		_track_lens()
	if _start_us:
		_nodes_us = Time.get_ticks_usec() - _start_us
	# Draw each moving frame, skipping the slow copy to the virtual display.
	# At 4K that copy can leave the GPU at its idle clock even throughout a fight.
	if _benchmark:
		RenderingServer.force_draw(false, 1.0 / 60.0)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	_benchmark = "cost" in args
	if _benchmark:
		RenderingServer.render_loop_enabled = false
	last = "last" in args
	detail = last or "detail" in args
	DirAccess.make_dir_recursive_absolute(out)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"vsync", false)
	SaveFile.path = "user://powder_%s.json" % OS.get_process_id()
	seed(180)
	Game.loadout.weapons.assign([&"spanner", &"rivet_gun", &"breacher"])
	Game.loadout.loaded = {rivet_gun = 12, breacher = 2}
	get_tree().change_scene_to_file("res://tests/arena.tscn")
	for i in 12:
		await get_tree().physics_frame
	level = get_tree().current_scene
	player = level.player
	player.invulnerable = true
	player.set_control(false)
	player.view.hands.hide()
	player.view.lamp_on = false
	level.add_child(camera)
	camera.fov = 42.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.make_current()
	Quality.set_tier(Quality.HIGH, get_tree())
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	player.arsenal._equip(&"rivet_gun")
	await _wait(40)
	print("VIEW ", get_tree().root.size, " scale ", get_tree().root.scaling_3d_scale, " tier ", Quality.tier)
	if "distance" in args:
		await _distance()
	elif "aimed" in args:
		await _aimed()
	elif "shells" in args:
		await _shells()
	elif "trace" in args:
		await _trace()
	elif "cases" in args:
		await _cases()
	elif "volley" in args:
		await _volley()
	elif "cost" in args:
		await _cost()
	else:
		await _film()
	SaveFile.erase()

func _film() -> void:
	var key := OmniLight3D.new()
	key.light_color = Color("fff2db")
	key.light_energy = 3.0
	key.omni_range = 5
	level.add_child(key)
	key.global_position = center + Vector3(-1.4, 1.1, 1.3)
	for kind: StringName in MATERIALS:
		if (last and kind != &"water") or (detail and kind == &"flesh"):
			continue
		var water := kind == &"water"
		var at := center - Vector3.UP * (0.65 if water else 0.0)
		var normal := Vector3.UP if water else Vector3.BACK
		var material: String = "scan_pier_planks" if detail and kind == &"wood" else MATERIALS[kind]
		var mat := load("res://world/materials/%s.tres" % material) as Material
		panel = level.solid(Vector3(5, 0.2, 5) if water else Vector3(6, 5, 0.2), at - normal * 0.1, mat, kind)
		var aim := at + (Vector3.UP * 0.3 if water else Vector3.BACK * 0.18)
		camera.look_at_from_position(aim + Vector3(0.7, 0.44 if water else 0.2, 1.2), aim)
		await _wait(6)
		seed(331)
		var eye := player.view.aim_origin()
		player.arsenal.gun._trace(eye, eye.direction_to(at), player.arsenal.data, player.arsenal.hands.muzzle_position(), 0)
		print("HIT ", kind, " ", Fx._particles.keys(), " ", randi())
		await _take(kind, DETAIL if detail else IMPACT)
		panel.free()
		Fx.clear()
		Fx.warmed()
	if detail:
		await _creatures(key)
	key.hide()
	if last:
		await _aimed()
		return
	player.view.camera.make_current()
	player.view.hands.show()
	player.view.lamp_on = true
	for id: StringName in [&"rivet_gun", &"breacher"]:
		player.arsenal._equip(id)
		await _wait(64)
		seed(157)
		player.arsenal.gun._rng.seed = 471
		player.arsenal.gun.fire(1)
		print("FIRE ", id, " ", player.arsenal.gun._rng.state, " ", randi())
		await _take(id, DETAIL if detail else FIRE)
		Fx.clear()
		Fx.warmed()

func _creatures(key: OmniLight3D) -> void:
	var heights := {host = 1.26, skitter = 0.37, spitter = 0.97}
	for id: StringName in heights:
		seed(180)
		var actor: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
		actor.name = "Target"
		actor.position = Vector3(0, 0, 12)
		level.add_child(actor)
		actor.look_at(player.global_position)
		actor.set_physics_process(false)
		actor.damaged.connect(func(hit: Hit) -> void: print("TARGET ", id, " ", hit.part, " ", hit.position))
		var aim: Vector3 = actor.position + Vector3.UP * heights[id]
		var small := id == &"skitter"
		var eye := player.view.aim_origin()
		var focus := aim + aim.direction_to(eye) * (0.27 if small else 0.35)
		camera.look_at_from_position(focus + Vector3(0.47, 0.38 if small else 0.12, 1.0 if small else 1.39), focus)
		key.global_position = aim + Vector3(-1.2, 0.86, 1.43)
		key.light_energy = 4.2
		await _wait(14)
		seed(331)
		player.arsenal.gun._trace(eye, eye.direction_to(aim), player.arsenal.data, player.arsenal.hands.muzzle_position(), 0)
		print("CONTACT ", id, " ", Fx._particles.keys(), " ", randi())
		await _take(id, DETAIL)
		actor.free()
		Fx.clear()
		Fx.warmed()

func _take(kind: String, frames: Array) -> void:
	for batch: Array in Fx._particles.values():
		for p: GPUParticles3D in batch:
			p.use_fixed_seed = true
			p.seed = 411 + batch.find(p)
			p.restart(true)
	for i in int(frames.back()) + 1:
		await RenderingServer.frame_post_draw
		if i in frames:
			var image := get_viewport().get_texture().get_image()
			image.save_jpg(out.path_join("%s_%d.jpg" % [kind, frames.find(i)]), 0.96)

func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

# Six animated miners, staggered swings and a lane through them into the steel pier.
# Use the same cadence, seed, light and rig for the full run. Exclude load and warmup.
func _cost() -> void:
	var crowd: Array[Enemy] = []
	for i in 6:
		var e := Host.new()
		e.name = "Miner%d" % i
		e.position = Vector3((-1 if i % 2 == 0 else 1) * (0.84 + floori(i / 2.0) * 1.26), 0.0, 13.1 - floori(i / 2.0) * 0.98)
		level.add_child(e)
		e.set_physics_process(false)
		e.look_at(player.global_position)
		e.model.move(1.0, 1.0 / 60.0)
		crowd.append(e)
	player.view.camera.make_current()
	player.view.hands.show()
	player.view.lamp_on = true
	await _wait(30)
	player.view.set_process(false)
	process_priority = 100000
	get_tree().physics_frame.connect(_begin_frame)
	var port := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	for id: StringName in [&"rivet_gun", &"breacher"]:
		Fx.clear()
		player.arsenal._equip(id)
		await _wait(64)
		var interval := 11 if id == &"rivet_gun" else 20
		for block in 7:
			seed(1024 + block)
			player.arsenal.gun._rng.seed = 471 + block
			var gpu := PackedFloat32Array()
			var cpu := PackedFloat32Array()
			var shot := PackedFloat32Array()
			var nodes := PackedFloat32Array()
			for frame in 120:
				var fired := 0
				if frame % 20 == 0:
					crowd[frame / 20].model.play_attack(&"attack_a", 0.4)
				if frame % interval == 0:
					var start := Time.get_ticks_usec()
					player.arsenal.gun.fire(1)
					fired = Time.get_ticks_usec() - start
					shot.append(fired)
				await RenderingServer.frame_post_draw
				if block == 0 and frame == 0:
					get_viewport().get_texture().get_image().save_jpg(out.path_join(id + "_cost.jpg"), 0.95)
				nodes.append((_nodes_us + fired) * 0.001)
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(port) + RenderingServer.get_frame_setup_time_cpu())
			gpu.sort()
			cpu.sort()
			shot.sort()
			nodes.sort()
			print("COST ", id, " ", block, " ", gpu[60], " ", cpu[60], " ", gpu[114], " ", shot[shot.size() / 2], " ", nodes[60], " ", nodes[114], " ", randi())

func _cases() -> void:
	var key := OmniLight3D.new()
	key.light_color = Color("ffe9c6")
	key.omni_range = 1.6
	key.light_energy = 0.68
	level.add_child(key)
	RenderingServer.render_loop_enabled = false
	for kind: StringName in [&"shell", &"collar"]:
		seed(719)
		player.arsenal.eject(kind)
		var body: Gib = Fx._gibs.back()
		for frame in 420:
			await get_tree().physics_frame
			if frame in [0, 32, 50, 72, 108, 150, 220, 380]:
				var at := body.mesh.global_position
				print("CASE ", kind, " ", frame, " ", at, " ", body.linear_velocity, " asleep ", body.sleeping, " axis ", body.mesh.global_basis.y, " hits ", body._hits, " showing ", body.visible)
				if body.visible:
					camera.look_at_from_position(at + Vector3(0.06, 0.067, 0.113), at)
					key.global_position = at + Vector3(-0.38, 0.35, 0.28)
					for j in 4:
						RenderingServer.force_draw(false, 1.0 / 60)
					get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%d.jpg" % [kind, frame]), 0.96)
	RenderingServer.render_loop_enabled = true

func _volley() -> void:
	player.view.camera.make_current()
	player.view.hands.show()
	player.view.lamp_on = false
	var screen: StaticBody3D = level.solid(Vector3(4, 3.5, 0.25), center, load("res://world/materials/steel.tres"), &"metal")
	seed(278)
	for id: StringName in [&"rivet_gun", &"breacher"]:
		player.arsenal._equip(id)
		await _wait(55)
		for frame in 5:
			Settings.values.reduce_motion = frame == 4
			player.arsenal.gun.fire(1)
			for i in 4:
				await RenderingServer.frame_post_draw
				if i < 3:
					get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%d_%d.jpg" % [id, frame, i]), 0.96)
			await _wait(27)
		Settings.values.reduce_motion = false
	screen.free()

# Replay identically on the two revisions and diff the TRACE lines.
# Fire the actual gun. Keep a fresh miner for each aim height.
func _trace() -> void:
	player.view.set_process(false)
	player.view.camera.make_current()
	player.view.hands.show()
	for id: StringName in [&"rivet_gun", &"breacher"]:
		player.arsenal._equip(id)
		for height: float in [0.38, 0.83, 1.16, 1.46, 1.64]:
			seed(940)
			var miner := Host.new()
			miner.name = "Sample"
			miner.position = Vector3(0, 0, 12)
			level.add_child(miner)
			miner.look_at(player.global_position)
			miner.set_physics_process(false)
			await _wait(6)
			miner.damaged.connect(func(hit: Hit) -> void:
				print("TRACE hit ", hit.kind, " ", hit.part, " ", hit.damage, " ", hit.position, " ", hit.direction))
			player.view.camera.look_at(miner.position + Vector3.UP * height)
			player.arsenal.gun._rng.seed = 471
			seed(751)
			print("TRACE aim ", id, " ", height)
			Sfx.asked.connect(_listen)
			player.arsenal.gun.fire(1)
			Sfx.asked.disconnect(_listen)
			print("TRACE left ", miner.health, " spread ", player.arsenal.gun._rng.state, " next ", randi())
			miner.free()
			Fx.clear()

func _listen(sound: StringName, _at: Variant, volume: float, pitch: float, _carry: float) -> void:
	print("TRACE sound ", sound, " ", volume, " ", pitch)

# A grazing shot to armour, separate from the weak-point impacts.
func _shells() -> void:
	var key := OmniLight3D.new()
	key.light_color = Color("ffe4c3")
	key.light_energy = 5
	key.omni_range = 5
	level.add_child(key)
	for id: StringName in [&"host", &"skitter", &"spitter"]:
		seed(180)
		var actor: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
		actor.name = "Target"
		actor.position = Vector3(0, 0, 12)
		level.add_child(actor)
		actor.look_at(player.global_position)
		actor.set_physics_process(false)
		await _wait(8)
		var at := actor.position + Vector3(0, actor.body_height * 0.58, actor.body_radius)
		if id == &"host":
			at += Vector3(0.25, 0.06, -0.12)
		var eye := at + Vector3(0.28, 0.14, 0.62)
		camera.look_at_from_position(eye, at)
		key.global_position = at + Vector3(-1.2, 0.86, 1.43)
		await _wait(6)
		var hit := Hit.make(12, &"rivet", player, at, Vector3.FORWARD, 2.0)
		hit.part = &"arm_l" if id == &"host" else &"body"
		seed(331)
		actor._bleed(hit)
		print("SHELL ", id, " ", Fx._particles.keys(), " ", randi())
		await _take(id, [1, 3, 5, 8])
		actor.free()
		Fx.clear()
		Fx.warmed()

# A transparent viewport sharing the main camera and world. Render only
# muzzle smoke here to measure opacity even on a moving sight picture.
const SMOKE_LAYER := 1 << 18
var meter: SubViewport
var lens: Camera3D

func _track_lens() -> void:
	lens.global_transform = player.view.camera.global_transform
	lens.fov = player.view.camera.fov

func _aimed() -> void:
	player.view.camera.make_current()
	player.view.hands.show()
	player.view.lamp_on = true
	meter = SubViewport.new()
	meter.size = Vector2i(384, 216)
	meter.transparent_bg = true
	meter.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(meter)
	lens = Camera3D.new()
	lens.cull_mask = SMOKE_LAYER
	lens.environment = Environment.new()
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	meter.add_child(lens)
	lens.make_current()
	process_priority = 100000
	Settings.values.toggle_aim = false
	player.set_control(true)
	for id: StringName in [&"rivet_gun", &"breacher"]:
		player.view.set_facing(0.0)
		player.arsenal._equip(id)
		await _wait(48)
		Input.action_press(&"aim")
		await _wait(26)
		var gap := 11 if id == &"rivet_gun" else 20
		var count := 5 if id == &"rivet_gun" else 2
		var end := (count - 1) * gap
		var peak := 0.0
		var outside := 0.0
		var after := 0.0
		var captures := [0, 5, end + 5, end + 12]
		seed(751)
		player.arsenal.gun._rng.seed = 471
		for frame in end + 17:
			if frame <= end and frame % gap == 0:
				player.arsenal.gun.fire(1)
				for puff: GPUParticles3D in Fx._particles[&"muzzle_smoke"]:
					puff.layers = SMOKE_LAYER
			await RenderingServer.frame_post_draw
			var img := meter.get_texture().get_image()
			var center_alpha := 0.0
			for x in range(190, 194):
				for y in range(106, 110):
					center_alpha = maxf(center_alpha, img.get_pixel(x, y).a)
			peak = maxf(peak, center_alpha)
			if frame >= end + 12:
				after = maxf(after, center_alpha)
			if frame in captures:
				for y in range(0, 216, 3):
					for x in range(0, 384, 3):
						outside = maxf(outside, img.get_pixel(x, y).a)
				var label := "%s_%d" % [id, captures.find(frame)]
				get_viewport().get_texture().get_image().save_jpg(out.path_join(label + ".jpg"), 0.96)
				img.save_png(out.path_join(label + "_alpha.png"))
		print("COVER ", id, " rounds ", count, " aim ", player.arsenal.aim_amount, " peak ", peak, " after ", after, " off axis ", outside)
		Input.action_release(&"aim")
		Fx.clear()
		Fx.warmed()
	lens = null
	meter.queue_free()

# The same impacts at gameplay distance and field of view. Capture an
# ordinary hit and a weak point on each, including the real reactions.
func _distance() -> void:
	player.view.camera.make_current()
	player.view.hands.show()
	player.view.lamp_on = true
	player.view.set_process(false)
	var eye := player.view.aim_origin()
	for id: StringName in [&"host", &"skitter", &"spitter"]:
		for high: int in 2:
			seed(180)
			var actor: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
			actor.name = "Target"
			actor.position = Vector3(0, 0, 8)
			level.add_child(actor)
			actor.look_at(player.global_position)
			actor.set_physics_process(false)
			actor.damaged.connect(func(hit: Hit) -> void: print("RANGE ", id, " ", hit.part, " ", hit.position))
			var aim := actor.position + Vector3.UP * float({host = [1.03, 1.26], skitter = [0.2, 0.37], spitter = [0.52, 1.02]}[id][high])
			if id == &"skitter" and high == 0:
				aim.x += 0.23
			player.view.camera.look_at(aim)
			await _wait(12)
			seed(331)
			player.arsenal.gun._trace(eye, eye.direction_to(aim), player.arsenal.data, player.arsenal.hands.muzzle_position(), 0)
			print("SEQUENCE ", id, " ", Fx._particles.keys(), " ", randi())
			await _take("%s_%d" % [id, high], [2, 5, 13])
			actor.free()
			Fx.clear()
			Fx.warmed()
