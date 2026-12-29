extends "res://coop/tests/pair_bodies.gd"
# The guest shoots a barrel with both of them beside it, and it sets off the next: each goes off once for both, and hurts each player once
# and alike. The enemy beside it is hurt as well, and the crate by the second one is broken.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_barrels.gd rooms=all delay=40 loss=2

const HERE := "res://coop/tests/pair_barrels.tscn"

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	Game.level_paths = {&"l1_station": HERE, &"kettle": HERE}
	if host:
		_good(Coop.open_game(int(args[1])) == "", "the host opens a game")
		Game.new_game(Tuning.STANDARD)
		await _until(func() -> bool: return Game.level is Level and not Game.is_busy() and Game.level.player.controlled, 60.0)
		Game.loadout.give_weapon(&"rivet_gun")
		_note("come")
	else:
		await _until(func() -> bool: return _noted("come"), 90.0)
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			if await _until(func() -> bool: return Coop.active, 3.0):
				break
	if not _good(await _until(_both, 90.0), "both are in the level"):
		return
	var level: Level = Game.level
	var me := level.player
	var went := {First = 0, Second = 0}
	for id: String in went:
		(level.get_node(id) as ExplosiveBarrel).exploded.connect(func() -> void: went[id] += 1)
	var first := level.get_node("First") as ExplosiveBarrel
	var foe := await _come("host", Vector3(-2, 0.1, 12.4)) if host else null
	if host:
		foe.set_physics_process(false)
	# Beside the first, out of reach of the second
	me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 10.8 if host else 9.2)))
	me.invulnerable = false
	me.health = 100.0
	var blows: Array[float] = []
	me.hurt.connect(func(amount: float, _angle: float, hit: Hit) -> void:
		if hit.kind == &"blast":
			blows.append(amount))
	await _wait(1.0)
	await _meet("beside it")
	if not host:
		for i in 3:
			if is_instance_valid(first):
				first.take_hit(Hit.make(9.0, &"rivet", me, first.global_position + Vector3.UP * 0.4, Vector3.LEFT))
			await _wait(0.1)
	await _wait(4.0)
	await _meet("after it")
	_good(went == {First = 1, Second = 1}, "each barrel goes off once: %s" % went)
	_good(level.get_node_or_null("First") == null and level.get_node_or_null("Second") == null, "and is gone")
	_good(level.get_node_or_null("Crate") == null, "the crate is broken")
	_good(blows.size() == 1, "one blast hurts this player once: %s" % [blows])
	var theirs: Variant = await _swap("blows", blows)
	_good(theirs != null and theirs.size() == 1 and blows.size() == 1 and absf(theirs[0] - blows[0]) < 6.0, "and both alike: %s here, %s there" % [blows, theirs])
	if host:
		_good(not foe.alive or foe.health < foe.max_health, "the enemy beside it is hurt")
