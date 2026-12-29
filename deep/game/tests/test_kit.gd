extends Node
# Injectors and flares: when they are shown over their corners (ui/vitals.gd), and what Hints says of flares, once and to each player
# for themselves. For two: coop/tests/pair_flares.gd. Whether skitters do keep out of the light: flare_light.gd.

var bad: Array[String] = []
var arena: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func open_arena(kit := {}) -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	for told in ["hint_sprint", "hint_sense", "hint_swing", "hint_aim", "hint_wheel", "hint_heal"]:
		Game.flags[told] = true
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], current = "rivet_gun", loaded = {rivet_gun = 12}, reserve = {rivets = 40}}.merged(kit))
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await frames(4)
	arena.player.set_control(true)
	arena.player.invulnerable = true
	hints()._gap = 0.0

func close_arena() -> void:
	Game.reached = []
	Game.flags = {warden_truce = false, revealed = false}
	Game.loadout = Loadout.new()
	arena.queue_free()
	await frames(3)

func hints() -> Hints:
	return arena.hud.hints

func says() -> String:
	return hints()._source if hints()._left > 0.0 else ""

## Let whatever is up go, and see what comes next.
func then() -> String:
	hints()._left = 0.0
	hints()._gap = 100.0
	await frames(2)
	# As if the last fight were long over
	Game._calm_for = 100.0
	hints()._gap = 0.0
	await frames(3)
	return says()

func run() -> Array[String]:
	var first := "Press {flare} to throw a flare. Stay close while it burns and the little ones won’t attack."
	await _shown()
	await _keys()
	await _told(first)
	await _packs(first)
	await _elsewhere(first)
	_kept()
	await _words(first)
	return bad

func _shown() -> void:
	await open_arena()
	var v: Vitals = arena.hud.vitals
	v._on_loadout()
	await frames(3)
	check(v.injector_key.modulate.a == 0.0 and v.flare_key.modulate.a == 0.0, "something is shown of what the player never had")
	Game.loadout.give(&"injectors", 1, Loadout.MAX_INJECTORS)
	Game.loadout.give(&"flares", 2, Loadout.MAX_FLARES)
	await frames(3)
	check(v.injector_key.modulate.a > 0.6 and v.flare_key.modulate.a > 0.6, "what was picked up is not shown")
	check(v._lit.flares > 0.5 and v._lit.injectors > 0.5, "what was picked up does not stand out")
	v._ammo_seen = 0.0
	v._health_seen = 0.0
	await frames(3)
	check(v.flare_key.modulate.a == 0.0 and v.injector_key.modulate.a == 0.0, "they do not go with their corner")
	arena.player.sensed.emit(Vector3.ZERO, 1.0)
	await frames(3)
	check(v.flare_key.modulate.a > 0.6 and v.injector_key.modulate.a > 0.6, "asking for the objective does not show them")
	v._asked = 0.0
	# Nothing moves: nothing is drawn
	var count := [0]
	v.draw.connect(func() -> void: count[0] += 1)
	# What was picked up stands out for a while
	await get_tree().create_timer(Vitals.NEWS + 0.5).timeout
	v._asked = 100.0
	await frames(3)
	count[0] = 0
	await frames(10)
	check(count[0] == 0, "the corners are drawn %d times though nothing changes" % count[0])
	Game.loadout.give(&"flares", 1, Loadout.MAX_FLARES)
	await frames(3)
	check(count[0] > 0, "another flare does not draw them again")
	v._asked = 0.0
	# Along with what is carried
	var level := Game.level_id
	Game.level_id = &"l2_workings"
	Game.set_flag(&"l2_fuse_east")
	await get_tree().create_timer(1.0).timeout
	v._ammo_seen = 0.0
	v._health_seen = 0.0
	await frames(3)
	check(v.flare_key.modulate.a > 0.4 and v.injector_key.modulate.a > 0.4, "they are not shown along with the fuses")
	Game.flags.erase("l2_fuse_east")
	Game.level_id = level
	Game.loadout.injectors = 0
	Game.loadout.flares = 0
	v._on_loadout()
	await frames(3)
	check(v.flare_key.modulate.a > 0.15 and v.flare_key.modulate.a < 0.5 and v.injector_key.modulate.a < 0.5, "none left is not shown dim: %s" % v.flare_key.modulate.a)
	# Nothing leaves the picture or runs into its neighbour, at any size
	var size_ := Settings.num(&"hud_size")
	Game.loadout.injectors = 4
	Game.loadout.flares = 6
	Game.loadout.amber = 99
	for big: float in [0.9, 1.25, 1.7]:
		Settings.put(&"hud_size", big)
		v._on_loadout()
		await frames(3)
		for key: Glyph in [v.injector_key, v.flare_key]:
			var box := Rect2(key.position, key.size * key.scale)
			check(Rect2(Vector2.ZERO, v.size).grow(-6.0).encloses(box), "at size %s a button is at %s of %s" % [big, box, v.size])
		check(v.injector_key.position.y > v.size.y - 66, "at size %s the injectors stand in the health" % big)
		check(v.flare_key.position.y + v.flare_key.size.y * big < v.size.y - 66 - 44 * big, "at size %s the flares stand in the ammunition" % big)
	Settings.put(&"hud_size", size_)
	await close_arena()

	# Nobody sees the corners of somebody dead
	await open_arena({injectors = 1, flares = 1})
	v = arena.hud.vitals
	var drawn := [0]
	v.draw.connect(func() -> void: drawn[0] += 1)
	arena.player.health = 0.0
	arena.player.alive = false
	await frames(20)
	drawn[0] = 0
	await frames(20)
	check(drawn[0] == 0, "the corners of a dead player are drawn %d times" % drawn[0])
	await close_arena()

func _keys() -> void:
	await open_arena({injectors = 1, flares = 1})
	var v: Vitals = arena.hud.vitals
	var style: int = int(Settings.num(&"pad_style"))
	for layout in 2:
		Settings.put(&"pad_style", layout)
		for pad: bool in [false, true]:
			Controls.pad_active = pad
			Settings.device_changed.emit()
			await frames(2)
			check(v.flare_key.code() == Controls.current_code(&"flare") and v.injector_key.code() == Controls.current_code(&"heal"), "the button shown is not the one in use")
			check(str(v.flare_key.code()) == (["b13", "a4+"][layout] if pad else str(KEY_G)), "layout %d, pad %s: flares are thrown with %s" % [layout, pad, v.flare_key.code()])
	Controls.pad_active = false
	Settings.put(&"pad_style", style)
	await close_arena()

func _told(first: String) -> void:
	await open_arena()
	check(await then() == "", "something is said of flares before there is one: %s" % says())
	Game.loadout.give(&"flares", 1, Loadout.MAX_FLARES)
	var foe := Node.new()
	add_child(foe)
	Game.enter_combat(foe)
	check(await then() == "", "it is said in a fight")
	Game.leave_combat(foe)
	foe.free()
	check(await then() == first, "the first flare is not explained: '%s'" % says())
	check(await then() == "", "it is explained twice")
	Game.loadout.give(&"flares", 1, Loadout.MAX_FLARES)
	check(await then() == "", "it is explained again with the next flare")
	var kept := Game.loadout.to_dict()
	await close_arena()
	await open_arena({flares = 2, known = JSON.parse_string(JSON.stringify(kept.known))})
	check(await then() == "", "it is explained again after loading")
	await close_arena()
	# An older save knows nothing of this
	await open_arena({flares = 2})
	check(await then() == first, "an older save is not told")
	await close_arena()
	await open_arena({flares = 2})
	arena.player.arsenal.flares.throw()
	check(Game.loadout.knows(&"threw_flare"), "nobody knows that one was thrown")
	check(await then() == first, "whoever threw one by mistake is not told what it is for")
	await close_arena()

func _pack(count: int, known: Array, during := Callable()) -> void:
	await open_arena({flares = 2, known = known})
	var all: Array[Enemy] = []
	for i in count:
		all.append(arena.spawn(&"skitter", Vector3(i * 2 - 3, 0.1, -10), false))
	for s in all:
		s.alert(arena.player.global_position)
	await get_tree().create_timer(0.8).timeout
	check(says() == "", "flares are explained in the middle of a fight")
	if during:
		during.call()
	for s in all:
		s.queue_free()

func _packs(first: String) -> void:
	await _pack(3, ["hint_flare"])
	check(await then() == first, "nothing is said after a fight with a pack")
	check(await then() == "", "it is said twice after a pack")
	await close_arena()
	await _pack(3, ["hint_flare", "hint_flare_again"])
	check(await then() == "", "it is said after every pack")
	await close_arena()
	await _pack(1, ["hint_flare"])
	check(await then() == "", "one skitter counts as a pack")
	await close_arena()
	await _pack(3, ["hint_flare", "threw_flare"])
	check(await then() == "", "it is said again to whoever has thrown one")
	await close_arena()
	await _pack(3, ["hint_flare"], func() -> void: arena.player.arsenal.flares.throw())
	check(await then() == "", "it is said again after one was thrown in the fight")
	await close_arena()
	await _pack(3, [])
	check(await then() == first, "nothing is said to somebody new after a pack")
	check(await then() == "", "it is said twice in a row")
	await close_arena()

## It waits for the end of a conversation, of a voice and of the moments after a fight, and leaves the screen to them when it is up.
func _elsewhere(first: String) -> void:
	await open_arena({flares = 2})
	hints()._gap = 0.0
	var partner := Survivor.new()
	partner.solid = false
	partner.position = arena.player.position + Vector3(1, 0, 0)
	arena.add_child(partner)
	var talk := Chat.start(partner, arena.player, [{who = "olwen", text = "Come on in. Here is a nice hot cup of tea, before you get to work."}])
	check(await then() == "", "it is said in the middle of a conversation")
	# Not in between
	hints()._gap = 100.0
	talk.stop()
	await frames(2)
	Story.hush()
	Story.say_line({who = "olwen", text = "Come on in. Here is a nice hot cup of tea, before you get to work."})
	check(await then() == "", "it is said while somebody speaks")
	Story.hush()
	check(await then() == first, "it is not said once all is quiet: '%s'" % says())
	await get_tree().create_timer(0.5).timeout
	check(hints().modulate.a > 0.9, "it cannot be seen")
	Story.say_line({who = "olwen", text = "Come on in. Here is a nice hot cup of tea, before you get to work."})
	await get_tree().create_timer(0.5).timeout
	var left := hints()._left
	check(hints().modulate.a < 0.05, "it stays up while somebody speaks")
	await frames(10)
	check(says() == first and is_equal_approx(hints()._left, left), "a voice uses it up")
	Story.hush()
	await get_tree().create_timer(0.5).timeout
	check(hints().modulate.a > 0.9, "it does not come back after the voice")
	# After a fight
	var foe := Node.new()
	add_child(foe)
	Game.enter_combat(foe)
	await get_tree().create_timer(0.5).timeout
	Game.leave_combat(foe)
	foe.free()
	await get_tree().create_timer(0.7).timeout
	check(hints().modulate.a < 0.05, "it is back as soon as a fight is over")
	Game._calm_for = Story.AFTER_COMBAT
	await get_tree().create_timer(0.5).timeout
	check(hints().modulate.a > 0.9, "it does not come back after a fight")
	await close_arena()
	# Thrown, or none left, while somebody speaks: it is not said again
	for thrown: bool in [true, false]:
		await open_arena({flares = 2})
		check(await then() == first, "it is not said")
		Story.say_line({who = "olwen", text = "Come on in. Here is a nice hot cup of tea, before you get to work."})
		await frames(5)
		if thrown:
			# With the weapon drawn
			while arena.player.arsenal._busy > 0.0:
				await get_tree().physics_frame
			Input.action_press(&"flare")
			for i in 3:
				await get_tree().physics_frame
			Input.action_release(&"flare")
			check(Game.loadout.knows(&"threw_flare"), "none was thrown")
		else:
			Game.loadout.flares = 0
			await frames(3)
		Story.hush()
		await get_tree().create_timer(0.5).timeout
		check(says() == "" and hints().modulate.a < 0.05, "it comes back %s" % ("though one was thrown" if thrown else "though none is left"))
		await close_arena()
	await _pack(3, ["hint_flare"])
	await frames(2)
	hints()._gap = 0.0
	await get_tree().create_timer(0.7).timeout
	check(says() == "", "it is said as soon as a pack is dead")
	await close_arena()

## Dying or playing a chapter again does not make anybody forget, and a new partner has not heard what the first player has.
func _kept() -> void:
	Game.loadout = Loadout.from_dict({flares = 1, known = ["hint_flare", "nonsense"]})
	check(Game.loadout.known == ([&"hint_flare"] as Array[StringName]), "it knows %s" % [Game.loadout.known])
	Game.level_states = {coop = {flares = 1, known = ["threw_flare"]}}
	var known := Game._known()
	Game.loadout = Loadout.new()
	Game.level_states = {coop = {flares = 1}}
	Game._still_know(known)
	check(Game.loadout.knows(&"hint_flare") and Loadout.from_dict(Game.level_states.coop).knows(&"threw_flare"), "going back made somebody forget")
	check(Game.loadout.for_another().known.is_empty() and Game.loadout.knows(&"hint_flare"), "a new partner is taken to have been told")
	Game.level_states = {}
	Game.loadout = Loadout.new()

func _words(first: String) -> void:
	var said := " ".join(HowTo.lines("fighting"))
	check(first in said, "the journal does not say what the hint said")
	check(Loadout.MAX_FLARES == 6 and "six" in said, "the journal says how many can be carried, and it is another number")
	var flare := WeaponData.load_id(&"flare")
	check(flare.vent_time == 20.0 and "20 seconds" in said, "the journal says how long one burns, and it is another time")
	# All of it can be read, whatever the device
	await open_arena()
	var book := arena.hud.open_screen("res://ui/notebook.gd", {page = Notebook.JOURNAL}) as Notebook
	for pad: bool in [false, true]:
		Controls.pad_active = pad
		Settings.device_changed.emit()
		for part in HowTo.parts():
			(book._leaf as JournalScreen)._explain(part)
			await frames(3)
			for row: Control in (book._leaf as JournalScreen)._rows.get_children():
				check(row.get_global_rect().end.x < book.size.x - 100.0, "in the journal this runs off the page (%d of %d): %s" % [row.get_global_rect().end.x, book.size.x, row._source])
	Controls.pad_active = false
	Settings.device_changed.emit()
	book.close()
	await frames(3)
	await close_arena()
