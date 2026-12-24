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
		Game.loadout = kit
	if opt.has("seed"):
		seed(int(opt.seed))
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
		for item: String in opt.spawn.split(";" if ";" in opt.spawn else ","):
			var bits: PackedStringArray = item.split("@")
			var name_: PackedStringArray = bits[0].split("*")
			for i in maxi(1, int(name_[1]) if name_.size() > 1 else 1):
				var at := _vec(bits[1]) + Vector3(i * 1.2, 0, 0) if bits.size() > 1 else Vector3.INF
				Game.level.spawn(StringName(name_[0]), at, opt.get("wait") != "0")
	if opt.has("open"):
		var args_ := {}
		match opt.open:
			"bench": args_ = {player = player}
			"summary": args_ = {level = Game.level}
			"death_screen": args_ = {hit = Hit.make(5, StringName(opt.get("by", "acid")), null, Vector3.ZERO, Vector3.ZERO)}
			"reader": args_ = {title = "Notice to all shifts", text = "The walls in the east spur are warm.\n\nThis is normal. Halden has surveyed it. Do not put your hands on them, do not put your ears to them, and do not write to the office about it again."}
		(Game.level as Level).hud.open_screen("res://ui/%s.gd" % opt.open, args_)
	if opt.has("bot"):
		var bot := Bot.new()
		bot.setup(player, StringName(opt.bot), int(opt.get("seed", "1")))
		add_child(bot)
	var actions: Array = []
	for item: String in String(opt.get("do", "")).split(",", false):
		var bits := item.split(":")
		actions.append([float(bits[0]), bits[1]])
	var times: PackedStringArray = opt.at.split(",")
	var clock := 0.0
	var shot := 0
	while shot < times.size():
		await get_tree().process_frame
		clock += get_process_delta_time() / maxf(Engine.time_scale, 0.01)
		for act: Array in actions.duplicate():
			if clock >= act[0]:
				actions.erase(act)
				_act(act[1])
		if clock >= float(times[shot]):
			await RenderingServer.frame_post_draw
			var path := "%s_%d.png" % [opt.out, shot]
			get_viewport().get_texture().get_image().save_png(path)
			print("FRAME %s t=%.2f fps=%d hp=%s draws=%d" % [path, clock, Engine.get_frames_per_second(), str(player.health) if player else "-",
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			shot += 1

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

func _act(what: String) -> void:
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
