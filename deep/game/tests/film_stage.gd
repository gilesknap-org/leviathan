extends Node

func film(args: PackedStringArray) -> void:
	var opt := {out = "/tmp/film", at = "1", scene = "res://tests/arena.tscn"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://film.json"
	SaveFile.erase()
	if opt.has("save"):
		_pretend(opt.save == "after")
	if opt.has("quality"):
		Settings.put(&"quality", int(opt.quality))
	if opt.has("pad"):
		Controls.pad_active = true
	if opt.has("difficulty"):
		Game.difficulty = int(opt.difficulty)
	if opt.get("kit") == "all":
		var kit := Loadout.new()
		for id in WeaponData.ALL:
			kit.weapons.append(id)
			kit.loaded[id] = WeaponData.load_id(id).magazine
		kit.reserve = {rivets = 60, shells = 16}
		kit.injectors = 3
		kit.flares = 5
		kit.amber = 14
		kit.current = StringName(opt.get("weapon", "rivet_gun"))
		if opt.has("have"):
			kit.injectors = int(opt.have.get_slice("/", 0))
			kit.flares = int(opt.have.get_slice("/", 1))
			kit.learn([&"had_injector", &"had_flare"])
		Game.loadout = kit
	if opt.has("seed"):
		seed(int(opt.seed))
	for flag: String in opt.get("flags", "").split(",", false):
		Game.flags[flag] = true
	if opt.has("size"):
		Settings.put(&"hud_size", float(opt.size))
	Game.checkpoint_id = opt.get("stop", "")
	if opt.has("enter"):
		# The way the game does it: black, load, warm up, fade.
		await Game._enter(StringName(opt.enter), 0.1)
	else:
		get_tree().change_scene_to_file(opt.scene)
	for i in 4:
		await get_tree().process_frame
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if player:
		if opt.has("place"):
			player.global_position = _vec(opt.place)
			player.reset_physics_interpolation()
		if opt.has("face"):
			var f: PackedStringArray = opt.face.split(",")
			player.view.set_facing(deg_to_rad(float(f[0])), deg_to_rad(float(f[1])))
		player.invulnerable = opt.has("calm")
	if opt.has("spawn"):
		for item: String in opt.spawn.split(";" if ";" in opt.spawn or "@" in opt.spawn else ","):
			var bits: PackedStringArray = item.split("@")
			var name_: PackedStringArray = bits[0].split("*")
			for i in maxi(1, int(name_[1]) if name_.size() > 1 else 1):
				var at := _vec(bits[1]) + Vector3(i * 1.2, 0, 0) if bits.size() > 1 else Vector3.INF
				Game.level.spawn(StringName(name_[0]), at, opt.get("wait") != "0")
	if opt.has("measured"):
		for who: String in opt.measured.split(","):
			Game.measure(StringName(who))
	if opt.has("open"):
		var args_ := {}
		match opt.open:
			"notebook": args_ = {page = int(opt.get("page", "0"))}
			"bench": args_ = {player = player}
			"summary": args_ = {level = Game.level}
			"death_screen": args_ = {hit = Hit.make(5, StringName(opt.get("by", "acid")), null, Vector3.ZERO, Vector3.ZERO)}
			"reader": args_ = {title = "Notice to all shifts", text = "The walls in the east spur are warm.\n\nThis is normal. Halden has surveyed it. Do not put your hands on them, do not put your ears to them, and do not write to the office about it again."}
		(Game.level as Level).hud.open_screen("res://ui/%s.gd" % opt.open, args_)
	if opt.has("bot"):
		var bot := Bot.new()
		bot.setup(player, StringName(opt.bot), int(opt.get("seed", "1")))
		add_child(bot)
	if opt.has("cam"):
		var ends: PackedStringArray = opt.cam.split(">")
		var cam := Camera3D.new()
		cam.fov = float(opt.get("fov", "50"))
		add_child(cam)
		cam.look_at_from_position(_vec(ends[0]), _vec(ends[1]))
		cam.make_current()
		(Game.level as Level).hud.hide()
		var lamp := OmniLight3D.new()
		lamp.omni_range = 14.0
		lamp.light_energy = 2.5
		cam.add_child(lamp)
	if opt.has("boxes"):
		_draw_boxes()
	var actions: Array = []
	for item: String in String(opt.get("do", "")).split(",", false):
		var bits := item.split(":")
		actions.append([float(bits[0]), bits[1]])
	var times: PackedStringArray = opt.at.split(",")
	var clock := 0.0
	var shot := 0
	var watch := Stopwatch.new()
	add_child(watch)
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var worst := 0.0
	var last := Time.get_ticks_usec()
	while shot < times.size():
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		clock += get_process_delta_time() / maxf(Engine.time_scale, 0.01)
		for act: Array in actions.duplicate():
			if clock >= act[0]:
				actions.erase(act)
				_act(act[1])
		if clock >= float(times[shot]):
			await RenderingServer.frame_post_draw
			var path := "%s_%d.png" % [opt.out, shot]
			get_viewport().get_texture().get_image().save_png(path)
			var lap := watch.lap()
			print("FRAME %s t=%.2f fps=%d worst=%.0fms gpu=%.1fms render=%.1fms script=%.1fms tick=%.1fms hp=%s draws=%d" % [path, clock, Engine.get_frames_per_second(), worst,
				RenderingServer.viewport_get_measured_render_time_gpu(view), RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu(),
				lap[0], lap[1], str(player.health) if player else "-",
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			shot += 1
			worst = 0.0
			last = Time.get_ticks_usec()

## A save part way through (or after the reveal), for looking at menus.
func _pretend(after: bool) -> void:
	Game.level_id = &"l4_fever" if after else &"l2_workings"
	Game.reached = ["l1_station", "l2_workings", "l3_cisterns", "l4_fever"].slice(0, 4 if after else 2)
	Game.completed = {l1_station = {secrets = 2, of = 4}}
	Game.flags.revealed = after
	Game.seconds = 5230.0
	for id: String in ["iri_01", "iri_02", "dunmore_01"]:
		var r := Story.line("recordings", StringName(id))
		Game.journal.append({id = id, title = r.title, text = r.text})
	Settings.volatile = false
	SaveFile.write(Game.snapshot())
	Settings.volatile = true

func _draw_boxes() -> void:
	for box: Hitbox in get_tree().root.find_children("*", "Hitbox", true, false):
		var m := MeshInstance3D.new()
		m.mesh = (box.get_child(0) as CollisionShape3D).shape.get_debug_mesh()
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = Color(1, 1, 1, 0.3) * {&"head": Color.YELLOW, &"weak": Color.RED, &"body": Color.CYAN}.get(box.part, Color.GREEN)
		m.material_override = paint
		box.add_child(m)

## kill/<kind>/<x_y_z push>[/<weak part>]
func _kill(kind: StringName, push: Vector3, part: StringName) -> void:
	for enemy: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		var hit := Hit.make(9999.0, kind, get_tree().get_first_node_in_group(&"player"), enemy.aim_point(), push.normalized())
		hit.force = push.length()
		if part:
			hit.part = part
			hit.weak = true
		enemy.take_hit(hit)

func _act(what: String) -> void:
	if what.begins_with("+"):
		Game.set_flag(StringName(what.trim_prefix("+")))
		return
	if what.begins_with("fight/"):
		(Game.level.find_child(what.get_slice("/", 1)) as EncounterZone).start()
		return
	if what.begins_with("kill/"):
		_kill(StringName(what.split("/")[1]), _vec(what.split("/")[2]), StringName(what.get_slice("/", 3)) if what.count("/") > 2 else &"")
		return
	if what.begins_with("climb/"):
		for brood: Node in get_tree().get_nodes_in_group(&"enemy"):
			if brood is Brood:
				(brood as Brood)._climb((brood as Brood).perches.get_child(int(what.get_slice("/", 1))))
		return
	if what in ["lie", "wake", "unhook"]:
		for enemy: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			match what:
				"lie":
					enemy.dormant = true
					enemy._lie_down()
				"wake": enemy.wake()
				"unhook": enemy.lose(&"arm_r", Hit.make(40, &"pellet", null, enemy.aim_point(), Vector3.LEFT))
		return
	if what.begins_with("hurt/"):
		var victim: Player = get_tree().get_first_node_in_group(&"player")
		victim.health = maxf(victim.health - float(what.get_slice("/", 1)), 1.0)
		return
	var on := not what.begins_with("!")
	what = what.trim_prefix("!")
	if what.contains("/"):
		# look/yaw/pitch in degrees
		var bits := what.split("/")
		var player: Player = get_tree().get_first_node_in_group(&"player")
		player.view.set_facing(deg_to_rad(float(bits[1])), deg_to_rad(float(bits[2])))
		return
	var event := InputEventAction.new()
	event.action = what
	event.pressed = on
	Input.parse_input_event(event)
	if on and what not in ["fire", "aim", "crouch", "sprint", "move_forward", "move_back", "move_left", "move_right", "interact", "weapon_wheel"]:
		await get_tree().create_timer(0.08).timeout
		_act("!" + what)

func _vec(text: String) -> Vector3:
	var p := text.split(",") if "," in text else text.split("_")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
