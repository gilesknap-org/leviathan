extends "res://levels/garden/test/pair_stroll.gd"
# Two games in the last glade of the Garden, and the test hurts them: one falls and is helped up, one falls and nobody comes, both
# fall. After each they have what they had, and at the end the level goes on.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/garden/test/pair_falls.gd delay=40 loss=2 most=600 rooms=falls

const GLADE := 10

func play(args: PackedStringArray) -> void:
	await super(PackedStringArray([args[0], args[1], "calm+from9"]))

func _what_they_bring() -> void:
	super()
	for id: StringName in [&"garden_seen", &"garden_light", &"garden_water", &"puzzle_duet", &"garden_whole"]:
		Game.flags[id] = true

func _all_steps(to: int) -> void:
	await _whole_step(9)
	at_step = GLADE
	_good(await _until(func() -> bool: return not host or Game.checkpoint_id.get_file() == "BeforeLast", 5.0), "it was saved before the glade: %s" % Game.checkpoint_id)
	var before := _belongings()
	await _meet("saved")
	for by_host: bool in [true, false]:
		await _into_the_fight()
		await _helped(by_host)
	for who: Array in [[true], [false], [true, false]]:
		var what: String = "both fall" if who.size() == 2 else "%s falls and nobody comes" % ("the host" if who[0] else "the guest")
		await _into_the_fight()
		await _back_again(what, host in who, before)
	await super(to)

func _zone() -> EncounterZone:
	return _find("Defend") as EncounterZone

func _into_the_fight() -> void:
	_hands(true)
	_bot.goal = steps[GLADE][2]
	_good(await _ticks_until(func() -> bool: return _zone().running, 40.0), "the fight in the glade begins, %s" % _here())
	_bot.goal = Vector3.INF
	_hands(false)
	await _meet("fighting %s" % _turn())

var _turns := 0
func _turn() -> String:
	_turns += 1
	return str(_turns)

## What nobody may lose by falling.
func _belongings() -> Dictionary:
	var l := Game.loadout
	var flags := Game.flags.keys().filter(func(id: Variant) -> bool: return Game.flags[id] and not String(id).begins_with("hint_")).map(func(id: Variant) -> String: return String(id))
	flags.sort()
	# The guest's lance comes back with 99 of 100: the host believes no more than two figures (coop/people.gd)
	var loaded := l.loaded.duplicate()
	if loaded.get(&"arc_lance", 0) >= 99:
		loaded[&"arc_lance"] = 99
	for empty: StringName in [&"grapple", &"spanner"]:
		loaded.erase(empty)
	loaded.sort()
	return {weapons = l.weapons.duplicate(), loaded = loaded, reserve = l.reserve.duplicate(), injectors = l.injectors, flares = l.flares, flags = flags, objective = Game.objective}

func _hurt() -> void:
	var me := _player as CoopPlayer
	await _until(func() -> bool: return me._shield <= 0.0, 10.0)
	me.invulnerable = false
	# The guest's own machine only believes the host
	Coop.people.hurting = true
	for i in 2:
		me.take_hit(Hit.make(80.0, &"melee", null, me.aim_point(), Vector3.BACK))
	Coop.people.hurting = false
	_good(await _until(func() -> bool: return me.down, 2.0), "hurt so much, one falls and is not dead")

func _helped(by_host: bool) -> void:
	var name_ := "the host" if by_host else "the guest"
	var me := _player as CoopPlayer
	var was := Coop.tale.epoch
	if by_host == host:
		await _hurt()
		_good(await _ticks_until(func() -> bool: return not me.down and me.controlled, 25.0), "%s is helped up" % name_)
		_good(me.alive and me.health >= 30.0, "with some health: %d" % me.health)
		me.invulnerable = true
	else:
		_good(await _until(func() -> bool: return _pal().down, 8.0), "%s is seen to fall" % name_)
		await _ticks_until(func() -> bool: return not _pal().down, 25.0)
		_good(not _pal().down and _pal().alive, "%s stands again, by hand" % name_)
	_hands(false)
	await _meet("up %s" % _turn())
	_good(Coop.tale.epoch == was and _zone().running, "and the fight goes on")

func _back_again(what: String, falls: bool, before: Dictionary) -> void:
	var was := Coop.tale.epoch
	var from := clock
	_say(what)
	# Whoever stands lets the other one lie
	helping = true
	if falls:
		await _hurt()
	_good(await _until(func() -> bool: return Coop.tale.epoch == was + 1, 60.0), "%s: the level goes back" % what)
	_good(await _until(func() -> bool: return _both() and Game.level != _level and is_instance_valid(Game.level) and Coop.tale.begun(), 60.0), "both are in it again")
	helping = false
	dead = false
	retries += 1
	_take_over()
	for i in 60:
		await get_tree().physics_frame
	var me := _player as CoopPlayer
	var save := _find("BeforeLast") as Node3D
	_good(me.alive and not me.down and me.controlled and me.health >= Game.RETRY_HEALTH, "on their feet, with %d health" % me.health)
	_good(me.global_position.distance_to(save.global_position) < 5.0, "at the save before the glade: %s, it is at %s" % [_here(), save.global_position.snappedf(0.1)])
	var now := _belongings()
	for k: String in before:
		_good(var_to_str(now[k]) == var_to_str(before[k]), "%s: the same %s: %s" % [what, k, "" if var_to_str(now[k]) == var_to_str(before[k]) else "%s, before %s" % [now[k], before[k]]])
	_good(not _zone().running and not _zone().done, "the fight is still to come")
	await _meet("back %s" % _turn())
	await _compare("back %d" % retries)
