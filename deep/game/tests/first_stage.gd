extends Node
# See first.gd.

const BURST := 14

var opt := {out = "/tmp/first", part = "arrive", every = "1.0", skill = "average", limit = "240"}
var pad := false
var bot: Bot
var clock := 0.0

var _next := 0.0
var _burst := 0
var _burst_name := ""
var _bursts := {}
var _shot := 0
var _said := {}
var _doors: Array[Node] = []
var _jobs: Array[int] = []
var _filming := false
var _gpu: Array[float] = []

func film(args: PackedStringArray) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	pad = opt.has("pad")
	DirAccess.make_dir_recursive_absolute(opt.out)
	Settings.volatile = true
	SaveFile.path = "user://first_%d.json" % OS.get_process_id()
	SaveFile.erase()
	RenderingServer.frame_post_draw.connect(_after_draw)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Sfx.played.connect(func(sound: StringName, _at: Variant) -> void:
		if opt.has("sounds"):
			_say("sound %s" % sound))
	if opt.part == "arrive":
		await _arrive()
	else:
		Game.new_game(Tuning.STANDARD)
		await _until(func() -> bool: return Game.level != null and not Game._busy)
		await _skip_scene()
		_take_over()
		if opt.part == "bite":
			await _bite()
		else:
			await _gun()
	RenderingServer.frame_post_draw.disconnect(_after_draw)
	for job in _jobs:
		WorkerThreadPool.wait_for_task_completion(job)
	SaveFile.erase()
	_gpu.sort()
	if _gpu:
		print("GPU at %s: middle %.1f ms, one in twenty over %.1f ms" % [DisplayServer.window_get_size(), _gpu[_gpu.size() / 2], _gpu[_gpu.size() * 19 / 20]])
	print("DONE %.1f s, %d frames" % [clock, _shot])

# ---- the story ---------------------------------------------------------

func _arrive() -> void:
	get_tree().change_scene_to_file("res://ui/title.tscn")
	_filming = true
	await _wait(3.0)
	await _accept()
	await _wait(1.0)
	await _accept()
	await _until(func() -> bool: return Game.level != null and not Game._busy, 60.0)
	_say("level is up")
	await _wait(float(opt.get("scene", "9")))
	if opt.has("only_scene"):
		return
	await _skip_scene()
	_take_over()
	await _wait(3.0)
	await _go(Vector3(2, 0, 71), 1.5)
	await _leap_gap()
	await _go(Vector3(2, 0, 10), 2.0)
	await _go(Vector3(2, 0, -8), 1.5)
	await _wait(1.0)
	await _take("Spanner")
	await _wait(3.0)
	_say("swing at nothing")
	await _blow()
	await _wait(1.2)
	bot.stare = bot.player.global_position + Vector3(0, 1.2, -8)
	await _wait(1.0)
	_say("swing at the desk")
	await _blow()
	await _wait(2.0)
	await _go(Vector3(2, 0, -21.8), 1.5)
	await _wait(1.0)
	await _go(Vector3(2, 0, -26.4), 1.5)
	await _wait(9.0)

func _bite() -> void:
	_give(&"spanner")
	_put(Vector3(-5, 0, -30), 90)
	_filming = true
	await _go(Vector3(-15.2, 0, -25.5), 1.0, 25.0)
	await _until(func() -> bool: return Game.in_combat(), 6.0)
	await _until(func() -> bool: return not Game.in_combat() or not bot.player.alive, 30.0)
	await _wait(3.0)

func _gun() -> void:
	_give(&"spanner")
	_put(Vector3(17, 0, -30), -90)
	_filming = true
	await _take("RivetGun", 40.0)
	await _until(func() -> bool: return Game.in_combat(), 25.0)
	await _until(func() -> bool: return not Game.in_combat() or not bot.player.alive, 45.0)
	await _wait(2.0)
	_say("stand still and be killed")
	bot.active = false
	bot.release_all()
	Game.loadout.injectors = 0
	if bot.player.alive:
		bot.player.health = minf(bot.player.health, 50.0)
		var ahead := bot.player.global_position + bot.player.view.forward() * Vector3(1, 0, 1) * 6.0
		var map := bot.player.get_world_3d().navigation_map
		for i in 2:
			var foe: Enemy = (load("res://enemies/host.tscn") as PackedScene).instantiate()
			Game.level.add_child(foe)
			foe.global_position = NavigationServer3D.map_get_closest_point(map, ahead)
			foe.alert(bot.player.global_position)
	await _until(func() -> bool: return not bot.player.alive, 40.0)
	_say("dead")
	await _wait(4.0)
	await _accept()
	await _wait(0.5)
	await _until(func() -> bool: return not Game._busy and is_instance_valid(Game.level) and Game.level.player.alive, 40.0)
	_say("back")
	await _wait(5.0)

# ---- hands -------------------------------------------------------------

func _take_over() -> void:
	var player: Player = (Game.level as Level).player
	bot = PadBot.new() if pad else Bot.new()
	bot.setup(player, StringName(opt.skill), int(opt.get("seed", "3")))
	add_child(bot)
	_doors = Game.level.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Door)
	player.hit_landed.connect(func(hit: Hit, killed: bool) -> void:
		_say("HIT %s %s %.0f weak %s %s" % [hit.kind, hit.part, hit.damage, hit.weak, "KILLED" if killed else ""])
		_keep("kill" if killed else "hit"))
	player.hurt.connect(func(amount: float, _a: float, hit: Hit) -> void:
		_say("HURT %.0f by %s, %.0f left" % [amount, hit.kind, player.health])
		_keep("hurt"))
	player.died.connect(func(_h: Hit) -> void: _keep("death"))

func _give(what: StringName) -> void:
	Game.loadout.give_weapon(what)
	if bot.player.arsenal.current != what:
		bot.player.arsenal._equip(what)

func _put(at: Vector3, yaw: float) -> void:
	bot.player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at + Vector3.UP * 0.05))

func _go(at: Vector3, near: float, patience := 40.0) -> void:
	_say("going to %s" % at)
	bot.goal = at
	var ok := await _until(func() -> bool: return (bot.player.global_position - at).slide(Vector3.UP).length() < near or not bot.player.alive, patience)
	bot.goal = Vector3.INF
	if not ok:
		_say("STUCK at %s on the way to %s" % [bot.player.global_position.snapped(Vector3.ONE * 0.1), at])

func _leap_gap() -> void:
	_say("the gap")
	bot.stare = Vector3(2, 1.4, 40)
	await _wait(0.8)
	bot._key("forward", true)
	bot._key("sprint", true)
	bot.set_physics_process(false)
	for i in 300:
		await get_tree().physics_frame
		var p := bot.player
		if i == 20 and pad:
			bot._key("sprint", false)
		if p.global_position.z < 70.0 and i % 24 == 0:
			bot._key("jump", true)
		elif i % 24 == 9:
			bot._key("jump", false)
		if p.global_position.z < 55.0:
			break
	bot.set_physics_process(true)
	bot.release_all()
	bot.stare = Vector3.INF
	_say("across, at %s" % bot.player.global_position.snapped(Vector3.ONE * 0.1))

func _take(name_: String, patience := 20.0) -> void:
	var thing := Game.level.find_child(name_, true, false) as Node3D
	var at := thing.global_position
	bot.goal = at
	await _until(func() -> bool: return bot.player.global_position.distance_to(at) < 2.1 or not bot.player.alive, patience)
	bot.goal = Vector3.INF
	bot.stare = at
	await _until(func() -> bool: return bot.player.interact.target != null, 4.0)
	await _wait(1.5)
	bot.tap("use", 0.25)
	await _wait(0.5)
	bot.stare = Vector3.INF
	_say("tried to take %s: %s" % [name_, Game.loadout.weapons])

func _blow() -> void:
	_keep("swing")
	bot._mouse(MOUSE_BUTTON_LEFT, true)
	await _wait(0.12)
	bot._mouse(MOUSE_BUTTON_LEFT, false)

func _accept() -> void:
	for on: bool in [true, false]:
		if pad:
			var button := InputEventJoypadButton.new()
			button.button_index = JOY_BUTTON_A
			button.pressed = on
			Input.parse_input_event(button)
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
			key.pressed = on
			Input.parse_input_event(key)
		await _wait(0.12)

func _hold_use(on: bool) -> void:
	if pad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_X
		button.pressed = on
		Input.parse_input_event(button)
	else:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.keycode = KEY_E
		key.pressed = on
		Input.parse_input_event(key)

func _skip_scene() -> void:
	await _until(func() -> bool: return Story.in_cutscene, 3.0)
	for i in 6:
		if not Story.in_cutscene:
			break
		_hold_use(true)
		await _until(func() -> bool: return not Story.in_cutscene, 3.0)
		_hold_use(false)
		await _wait(0.3)

# ---- watching ----------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(bot) or not is_instance_valid(bot.player) or bot.goal == Vector3.INF:
		return
	var player := bot.player
	bot.stare = Vector3.INF
	for door: Door in _doors:
		if is_instance_valid(door) and not door.is_open and not door.automatic and (not door.locked() or door is JammedDoor and (door as JammedDoor).has_tool()) and door.global_position.distance_to(player.global_position) < 2.4:
			bot.stare = door.global_position + Vector3.UP * 1.15
			if player.interact.busy() and not bot._tap.has("use"):
				bot.tap("use", 0.1 + door._handles[0].hold_time * 1.2)
				_say("opens %s" % door.name)

func _process(delta: float) -> void:
	clock += delta / maxf(Engine.time_scale, 0.01)
	if clock > float(opt.limit):
		print("OUT OF TIME at %.0f s" % clock)
		get_tree().quit()
	_read_screen()

## Every piece of writing as it appears.
func _read_screen() -> void:
	var level := Game.level as Level if is_instance_valid(Game.level) else null
	if not level or not is_instance_valid(level.hud):
		return
	var hud := level.hud
	_note("prompt", hud.prompt._source if hud.prompt.visible else "")
	_note("hint", hud.hints._source if hud.hints.modulate.a > 0.1 else "")
	_note("objective", hud._objective_text.text if hud._objective.modulate.a > 0.1 else "")
	for l: Node in hud._notices.get_children():
		_note("notice %d" % l.get_instance_id(), (l as Label).text)

func _note(what: String, text: String) -> void:
	if _said.get(what, "") != text:
		_said[what] = text
		_say("%s: %s" % [what.get_slice(" ", 0), text if text else "-"])

func _say(text: String) -> void:
	print("%7.2f %s" % [clock, text])

func _keep(why: String) -> void:
	if _burst > 0 or _bursts.get(why, 0) >= int(opt.get("bursts", "2")):
		return
	_bursts[why] = _bursts.get(why, 0) + 1
	_burst = BURST
	_burst_name = "%s%d" % [why, _bursts[why]]

func _after_draw() -> void:
	if _filming:
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	if not _filming:
		return
	if _burst > 0:
		_burst -= 1
		_save("%s/%s_%02d.jpg" % [opt.out, _burst_name, BURST - _burst])
	# dense=5.8-7.2 keeps every third frame between those times.
	var dense: PackedStringArray = String(opt.get("dense", "0-0")).split("-")
	if clock > float(dense[0]) and clock < float(dense[1]) and Engine.get_process_frames() % 3 == 0:
		_save("%s/d%07.2f.jpg" % [opt.out, clock])
	if clock >= _next:
		_next = clock + float(opt.every)
		_save("%s/t%06.1f.jpg" % [opt.out, clock])

func _save(path: String) -> void:
	_shot += 1
	var image := get_viewport().get_texture().get_image()
	_jobs.append(WorkerThreadPool.add_task(func() -> void: image.save_jpg(path, 0.88)))

func _wait(seconds: float) -> void:
	var end := clock + seconds
	while clock < end:
		await get_tree().process_frame

func _until(done: Callable, patience := 30.0) -> bool:
	var end := clock + patience
	while clock < end:
		if done.call():
			return true
		await get_tree().process_frame
	return false
