extends Node
# See pauses.gd.

var opt := {level = "l1_station", only = "", rounds = "3", most = "25"}
var _here: Vector3
var _who: Enemy
var _last := 0
## Milliseconds from each picture to the next.
var _times: Array[float] = []

func play(args: PackedStringArray) -> int:
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://pauses_%d.json" % OS.get_process_id()
	Settings.auto_resolution.set_process(false)
	await Game.enter_level(StringName(opt.level))
	await _wait(1.0)
	Story.stop()
	var player: Player = Game.level.player
	player.set_control(false)
	player.set_physics_process(false)
	_here = player.global_position + player.view.forward() * Vector3(1, 0, 1) * 4.0
	_who = _enemy(&"skitter", player.global_position - player.view.forward() * 3.0)
	# The rest of the start: scenes read ahead, sounds, lights
	await _wait(6.0)
	RenderingServer.frame_post_draw.connect(_drawn)
	var parent: Node = Game.level
	var things := {
		nothing = func() -> void: pass,
		pool = func() -> void: AcidPool.spill(parent, _here + Vector3.UP * 0.3, 1.6, 1.2),
		glob = func() -> void: _glob(&"acid"),
		globs5 = func() -> void:
			for i in 5:
				_glob(&"acid"),
		slag = func() -> void: _glob(&"slag"),
		ring = func() -> void: ShockRing.strike(_who, _here, 0.0),
		blast = func() -> void: Fx.explosion(_here + Vector3.UP, 2.0, 0.0),
		acid_blast = func() -> void: Fx.explosion(_here + Vector3.UP, 2.0, 0.0, null, &"blast", true),
		gibs = func() -> void: Fx.gibs(_here + Vector3.UP, Vector3.UP, 5),
		shell = func() -> void: Fx.casing(&"shell", _here + Vector3.UP, Vector3.UP),
		collar = func() -> void: Fx.casing(&"collar", _here + Vector3.UP, Vector3.UP),
		flare = func() -> void:
			var f := Flare.new()
			parent.add_child(f)
			f.global_position = _here + Vector3.UP
			get_tree().create_timer(2.0).timeout.connect(f.queue_free),
	}
	for id: StringName in [&"skitter", &"spitter", &"stalker", &"host", &"warden", &"brood", &"foreman"]:
		things["enemy_" + id] = func() -> void:
			var e := _enemy(id, _here)
			get_tree().create_timer(1.5).timeout.connect(e.queue_free)
		things["death_" + id] = func() -> void: _death(id)
	var bad := 0
	for title: String in things:
		if opt.only and not Array(opt.only.split(",")).any(func(o: String) -> bool: return title.begins_with(o)):
			continue
		var found: Array[String] = []
		var worst := 0.0
		for i in int(opt.rounds):
			_times.clear()
			while _times.size() < 40:
				await get_tree().process_frame
			var usual := _times.slice(10)
			usual.sort()
			await get_tree().process_frame
			_times.clear()
			var from := Time.get_ticks_usec()
			things[title].call()
			var made := (Time.get_ticks_usec() - from) / 1000.0
			while _times.size() < 12:
				await get_tree().process_frame
			var longest: float = _times.max()
			var extra: float = longest - usual[usual.size() / 2]
			worst = maxf(worst, extra)
			found.append("%.1f in picture %d (making %.1f)" % [extra, _times.find(longest), made])
			await _wait(3.2)
		print("  %-16s ms more than usual: %s" % [title, "   ".join(found)])
		if worst > float(opt.most):
			bad += 1
	SaveFile.erase()
	return bad

func _drawn() -> void:
	var now := Time.get_ticks_usec()
	if _last:
		_times.append((now - _last) / 1000.0)
	_last = now

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _glob(kind: StringName) -> void:
	var s := Spit.lob(_here + Vector3.UP * 2.0, _here + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), _who, 5.0, kind)
	s.pool_life = 1.0
	s.damage = 0.0

func _enemy(id: StringName, at: Vector3) -> Enemy:
	var e: Enemy = (load("res://enemies/%s.tscn" % id) as PackedScene).instantiate()
	Game.level.add_child(e)
	e.global_position = at
	e.process_mode = Node.PROCESS_MODE_DISABLED
	return e

func _death(id: StringName) -> void:
	var e := _enemy(id, _here)
	e.process_mode = Node.PROCESS_MODE_INHERIT
	e.take_hit(Hit.make(99999.0, &"blast", null, _here + Vector3.UP, Vector3.UP, 5.0))
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if is_instance_valid(e):
			e.queue_free())
