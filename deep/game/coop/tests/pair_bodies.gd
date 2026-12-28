extends Node
# What is left of an enemy lies the same for both players: every kind of them, fallen limp or by its death clip, blown to bits or
# short of a limb, sinking away, and still there when somebody joins or the level is loaded again.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_bodies.gd rooms=all delay=40 loss=2
#   run.sh render --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_bodies.gd rooms=all show=<folder>    and pictures

const LEVEL := "res://coop/tests/pair_level.tscn"
## How each is killed: "clip" is a hit to a weak spot, which some kinds answer with their death clip and others by going limp all the same.
const KINDS := {skitter = ["limp", "burst"], spitter = ["limp"], stalker = ["limp"], host = ["limp", "clip", "lame"], warden = ["limp"], brood = ["limp"], foreman = ["limp"]}
const AT := Vector3(-2, 0.1, 9)

var host := false
var folder := ""
var _survivor := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	Game.level_paths = {&"l1_station": LEVEL, &"kettle": LEVEL}
	if host:
		_good(Coop.open_game(int(args[1])) == "", "the host opens a game")
		Game.new_game(Tuning.STANDARD)
		await _until(func() -> bool: return Game.level is Level and not Game.is_busy() and Game.level.player.controlled, 60.0)
		_ready_to_look()
		# One that the level came with and one that came later, both dead before anybody joins
		_kill(_resident(), "limp")
		_kill(_add("host", Vector3(-5, 0.1, 6)), "clip")
		# A living, already marked miner also precedes the joining player.
		var survivor := Host.new()
		survivor.model.look = EnemyModel.Looks.named(&"host", "7")
		survivor.position = Vector3(-6, 0.1, -4)
		Game.level.add_child(survivor)
		survivor.set_physics_process(false)
		survivor.damaged.emit(Hit.make(2, &"rivet", null, survivor.aim_point(), Vector3.LEFT))
		await _wait(2.0)
		_survivor = Coop.foes.id_of(survivor)
		_note("come")
	else:
		await _until(func() -> bool: return _noted("come"), 90.0)
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			if await _until(func() -> bool: return Coop.active, 3.0):
				break
	if not _good(await _until(_both, 90.0), "both are in the level"):
		return
	_ready_to_look()
	await _none_stands("after joining")
	_survivor = maxi(_survivor, int(await _swap("late id", _survivor)))
	var copy := Coop.foes.foe(_survivor) as Enemy
	if _good(copy != null and copy.model.look_name() == "7", "late arrival sees the named look"):
		var history := copy.model.wounds.history
		var other: Variant = await _swap("late marks", history)
		_good(history.size() == 1 and history == other, "late arrival sees the existing mark")
	await _meet("late done")
	if host and copy:
		copy.queue_free()
	for kind: String in KINDS:
		for way: String in KINDS[kind]:
			await _death(kind, way)
	await _many()
	var was: int = Coop.tale.epoch
	if host:
		Game.save()
		Game.continue_game()
	_good(await _until(func() -> bool: return Coop.tale.epoch > was and _both(), 90.0), "the level is loaded again")
	_ready_to_look()
	await _none_stands("after loading")

func _death(kind: String, way: String) -> void:
	var called := "%s, %s" % [kind, way]
	var id := Coop.foes.id_of(await _come(kind)) if host else 0
	id = maxi(id, int(await _swap(called, id)))
	_good(await _until(func() -> bool: return Coop.foes.foe(id) != null, 10.0), "%s: it is there" % called)
	var e := Coop.foes.foe(id) as Enemy
	_awake(e)
	await _wait(0.7)
	var up := _height(e)
	await _picture(called + " 1 alive", e)
	await _meet(called + " alive")
	if host:
		if way == "lame":
			e.lose(&"arm_r", Hit.make(50.0, &"rivet", null, e.aim_point(), Vector3.FORWARD))
		_kill(e, way)
	_good(await _until(func() -> bool: return not e.alive, 5.0), "%s: it is dead" % called)
	if way == "burst":
		await _wait(0.2)
		_good(not e.model.visible, "%s: nothing is left to be seen" % called)
		await _meet(called + " over")
		return
	await _wait(0.3)
	var clip: String = e.model.player.assigned_animation
	await _wait(0.7)
	await _picture(called + " 2 after a second", e)
	# Longer than any death clip, or what they were doing before
	await _wait(e.model.length(&"death_a"))
	await _picture(called + " 3 later", e)
	var mine := {marks = e.model.wounds.history, look = e.model.look_name(), state = e.state, shown = e.model.visible, gone = e.model._hider._bones.keys()}
	var fallen := e.model._doll != null or clip.begins_with("death")
	var high := _height(e)
	var theirs: Variant = await _swap(called + " body", mine)
	if theirs == null:
		return
	print("      %s: %.2f m high alive, %.2f dead, limp %s, clip %s, %s" % [called, up, high, e.model._doll != null, e.model.player.assigned_animation, mine])
	_good(mine.hash() == theirs.hash(), "%s: the body is the same for both%s" % [called, "" if mine.hash() == theirs.hash() else ": %s here, %s there" % [mine, theirs]])
	_good(fallen and e.model.player.assigned_animation == clip and not e.model.player.is_playing() and e.state == Enemy.State.DEAD, "%s: it lies as it fell" % called)
	await _meet(called + " over")
	if host:
		e.queue_free()
	await _until(func() -> bool: return Coop.foes.foe(id) == null, 5.0)

## More than may lie about: the oldest sink away and are gone, for both.
func _many() -> void:
	var ids: Array = []
	if host:
		for i in Corpses.LIMIT:
			ids.append(Coop.foes.id_of(await _come("skitter", Vector3(-6 + i % 7 * 2, 0.1, -4 - i / 7 * 3))))
	ids += await _swap("many", ids)
	_good(await _until(func() -> bool: return ids.all(func(id: int) -> bool: return Coop.foes.foe(id) != null), 10.0), "many: they are there")
	var all := ids.map(func(id: int) -> Enemy: return Coop.foes.foe(id))
	for e: Enemy in all:
		_awake(e)
	await _meet("many alive")
	if host:
		for e: Enemy in all:
			_kill(e, "limp")
	await _until(func() -> bool: return all.all(func(e: Enemy) -> bool: return not e.alive), 5.0)
	await _wait(3.0)
	await _meet("many dead")
	var first: Enemy = all[0]
	if host:
		# However many the acts before have left lying
		while not first.is_queued_for_deletion() and first.model.position.y == 0.0:
			_kill(await _come("host", Vector3(3, 0.1, 12)), "limp")
	await _meet("many sink")
	var clip := first.model.player.assigned_animation
	_good(await _until(func() -> bool: return first.model.position.y < -0.4, 2.0) and first.model.player.assigned_animation == clip and clip == &"death_a", "many: the oldest sinks away as it lies")
	_good(await _until(func() -> bool: return Coop.foes.foe(ids[0]) == null, 8.0), "many: and is gone")
	await _meet("many over")

## Nothing that is dead stands about as if it lived, and both know of the same that live.
func _none_stands(when: String) -> void:
	await _wait(2.0)
	var odd: Array[String] = []
	var live := 0
	for e: Enemy in Game.level.find_children("*", "Enemy", true, false):
		live += int(e.alive)
		if not e.is_queued_for_deletion() and (Coop.foes.id_of(e) == 0 or not e.alive and not e.model._doll and not (e.model.player.assigned_animation as String).begins_with("death")):
			odd.append("%s at %s, alive %s" % [e.id, e.global_position, e.alive])
	_good(odd.is_empty(), "%s: no dead one stands about %s" % [when, ", ".join(odd)])
	var theirs: Variant = await _swap(when, live)
	_good(theirs == live, "%s: as many live for both: %s and %s" % [when, live, theirs])
	await _picture(when, null)

func _resident() -> Enemy:
	return Game.level.get_node("Fight/Resident")

func _come(kind: String, at := AT) -> Enemy:
	var e := _add(kind, at)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return e

func _add(kind: String, at: Vector3) -> Enemy:
	var e: Enemy = (load("res://enemies/%s.tscn" % kind) as PackedScene).instantiate()
	# So that its script has somewhere to go
	if e is Brood:
		e.perches = Node3D.new()
		Game.level.add_child(e.perches)
	e.position = at
	Game.level.add_child(e)
	_awake(e)
	return e

## Without a picture bodies do not trouble to fall. Here they do, but what comes off cannot be cut out of the skin.
func _awake(e: Enemy) -> void:
	if e.model._silent:
		e.model._silent = false
		e.loose_parts = {}

func _kill(e: Enemy, way: String) -> void:
	# Not a shot, or the parasite of a host might come out.
	var hit := Hit.make(9999.0 if way == "burst" else 10.0, &"blast" if way == "burst" else &"fire", null, e.aim_point(), -e.forward(), 6.0)
	hit.weak = way == "clip"
	if hit.weak:
		hit.part = &"head"
	_awake(e)
	e.damaged.emit(hit)
	e._die(hit)

func _height(e: Enemy) -> float:
	if e.model._doll:
		return e.model._doll.get_children().map(func(b: Node) -> float: return b.global_position.y if b is PhysicalBone3D else -INF).max() - e.global_position.y
	var skeleton := e.model.skeleton
	return range(skeleton.get_bone_count()).map(func(i: int) -> float: return (skeleton.global_transform * skeleton.get_bone_global_pose(i).origin).y).max() - e.global_position.y

func _ready_to_look() -> void:
	var me: Player = Game.level.player
	me.invulnerable = true
	me.place(Transform3D(Basis.IDENTITY, Vector3(-1.0 if host else -3.0, 0.1, 14)))

func _picture(what: String, e: Enemy) -> void:
	var to := OS.get_environment("PICTURES")
	if not to:
		return
	DirAccess.make_dir_recursive_absolute(to)
	var me: Player = Game.level.player
	var far := 19.0 if e and e.body_height > 2.4 else 12.6
	me.place(Transform3D(Basis.IDENTITY, Vector3(-1.0 if host else -3.0, 0.1, far)))
	me.view.set_facing(0.25 if host else -0.25, -0.22)
	Game.level.hud.visible = false
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(to.path_join(("%s %s.png" % [what, "host" if host else "guest"]).replace(", ", " ").replace(" ", "_")))

# ---- the two of them ---------------------------------------------------

func _good(ok: bool, what: String) -> bool:
	print(("ok   " if ok else "FAIL ") + what)
	return ok

func _both() -> bool:
	return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and is_instance_valid(Game.level) and Game.level.player.controlled

func _until(what: Callable, longest: float) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > longest * 1000.0:
			return false
		await get_tree().process_frame
	return true

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _base(what: String) -> String:
	return folder.path_join(what.validate_filename().replace(" ", "_") + ".")

func _note(what: String, mine: Variant = true) -> void:
	var file := FileAccess.open(_base(what) + "tmp%d" % int(host), FileAccess.WRITE)
	file.store_var(mine)
	file.close()
	DirAccess.rename_absolute(_base(what) + "tmp%d" % int(host), _base(what) + str(int(host)))

func _noted(what: String) -> bool:
	return FileAccess.file_exists(_base(what) + str(int(not host)))

func _meet(what: String) -> void:
	await _swap(what, true)

func _swap(what: String, mine: Variant) -> Variant:
	_note(what, mine)
	if not await _until(func() -> bool: return _noted(what), 60.0):
		_good(false, "the other one never came to '%s'" % what)
		return null
	return FileAccess.open(_base(what) + str(int(not host)), FileAccess.READ).get_var()
