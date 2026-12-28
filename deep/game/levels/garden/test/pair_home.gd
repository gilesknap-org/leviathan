extends "res://levels/garden/test/pair_stroll.gd"
# Two stand in the Engine and go back up by the later doors, the Garden, the Fever, Topside, and down again to where the story is, with
# keys and mouse only. Whoever is alone at a door cannot leave; both arrive side by side, nothing plays or fights there, and the story
# stands where it stood. On the way both fall once, the guest leaves and comes back, and the host is alone for long.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/garden/test/pair_home.gd delay=40 loss=2 most=2400 rooms=one[+swap][+trace]
#   one: only one of them came through all that before, so nothing that takes two was ever done
#   two: they come through the end of the Fever and the whole Garden together first, and go back to what they left

const Cleared := preload("res://tests/test_look_around_levels.gd")
const STORY := &"l5_engine"

var chapter := &"l4_fever"
var both_came := false
var _goal := ""
## Level -> the names of those who were alive there when both left it by its end, and then at the first visit.
var _at_the_end := {}
var _left_there := {}
var _at_port := 0
var _turns := 0
## Scenes that began since the last arrival.
var _scenes: Array[StringName] = []

func _chapter() -> StringName:
	return chapter

func _route() -> Array:
	return DESCENT if chapter == &"l4_fever" else STROLL

func _pick_up() -> Dictionary:
	return PICK_UP if chapter == &"l4_fever" else SAVES

## Notes with one name would be found again from the time before.
func _turn() -> String:
	_turns += 1
	return str(_turns)

func play(args: PackedStringArray) -> void:
	_at_port = int(args[1])
	Story.cutscene_started.connect(func(id: StringName) -> void: _scenes.append(id))
	var words := args[2].split("+")
	both_came = "two" in words
	if both_came:
		await super(PackedStringArray([args[0], args[1], "calm+from17" + "".join(Array(words).filter(func(w: String) -> bool: return w in ["swap", "trace"]).map(func(w: String) -> String: return "+" + w))]))
		chapter = &"garden"
		steps = _route().duplicate()
		at_step = 0
		retries += 1
		if not await _in(chapter):
			return
		reached = {"": 0}
		await _all_steps(99)
	else:
		host = args[0] == "host"
		folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
		swapped = int("swap" in words)
		trace = "trace" in words
		calm = true
		Settings.volatile = true
		if host:
			if not _good(Coop.open_game(_at_port) == "", "the host opens a game"):
				return
			if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
				return
			_what_they_bring()
			Game.start_level(STORY, Game.level_index(STORY))
		elif not _good(await _join(_at_port), "the guest is let in"):
			return
		_skip_scenes()
	# From here on every new level is to come
	for c: Dictionary in Game.entering.get_connections():
		if c.callable.get_object() == self:
			Game.entering.disconnect(c.callable)
	retries += 1
	# Whose turn it is goes by the step
	steps = []
	for i in 20:
		steps.append(["the way back", "go", Vector3.ZERO, ""])
	at_step = 0
	if not await _in(STORY):
		return
	await _secs(2.0)
	_goal = Game.objective
	_good(_goal != "", "what the story wants: %s" % _goal)
	await _go_home()
	_good(stuck == 0, "nobody needed help from outside: %d times" % stuck)
	_say("there and back in %.0f s" % clock)
	await _meet("over")

func _what_they_bring() -> void:
	super()
	var all := not both_came
	for entry: Dictionary in Game.LEVELS.slice(0, 9 if all else 8):
		if all or entry.id != &"l4_fever":
			Game.note_cleared(entry.id, Vector2i.ZERO)
		for flag: String in Cleared.DONE[String(entry.id)]:
			if all or flag not in ["l4_bore", "l4_end"]:
				Game.flags[StringName(flag)] = true
	if all:
		# Nobody comes through the ring without them
		for id: StringName in [&"garden_light", &"garden_water", &"puzzle_duet", &"garden_whole", &"garden_crossed"]:
			Game.flags[id] = true

## Nobody leaves a level without being asked to. There is nothing to wait for then.
func _tick() -> void:
	if not is_instance_valid(_player):
		_good(false, "still in the level, in %s" % Game.level_id)
		get_tree().quit(1)
		await _never
	await super()

func _in(id: StringName) -> bool:
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == id and Coop.tale.begun() and not Story.in_cutscene, 160.0), "both are in %s: %s" % [id, Game.level_id]):
		return false
	dead = false
	helping = false
	_take_over()
	_hands(false)
	for i in 60:
		await get_tree().physics_frame
	return true

func _go_home() -> void:
	if not await _through_the_door(&"garden"):
		return
	await _garden_back()
	if not await _through_the_door(&"l4_fever"):
		return
	await _both_fall("At_garden")
	await _foot(Vector3(12, 0, 13), "the hall")
	await _foot(Vector3(0, 9.5, 74), "the court")
	await _up_the_rope()
	if not await _through_the_door(&"topside"):
		return
	_good(_level.get_node_or_null(^"Back") == null, "from Topside nothing leads further back")
	await _guest_comes_anew()
	if not await _down_the_blowhole():
		return
	await _off_the_rope(["the rope", "do", Vector3(-13, 13.5, 121)])
	await _foot(Vector3(0, 9.5, 74), "the court")
	await _foot(Vector3(12, 0, 13), "the hall")
	await _foot(_stop(&"garden"), "the tear")
	if not await _by_the_end(&"garden"):
		return
	await _host_alone()
	await _foot(Vector3(0, -6, -99), "the ring")
	await _ferry(false)
	await _foot(_stop(&"l5_engine"), "the thin wall")
	if not await _by_the_end(STORY):
		return
	await _secs(2.0)
	_good(not Coop.cleared() and Game.step == Game.level_index(STORY) and Game.objective == _goal, "it is the story again: %s, step %d, '%s'" % [Game.looking, Game.step, Game.objective])
	if host:
		Game.set_flag(&"l5_answered")
	var door := _level.get_node(^"Back") as WayBack
	_good(await _ticks_until(func() -> bool: return not door.can_use(_player), 8.0), "after the answer the Garden is shut")

func _stop(there: StringName) -> Vector3:
	return (_level.get_node("At_" + String(there)) as Node3D).global_position

func _foot(to: Vector3, title: String) -> void:
	var from := clock
	await _walk(to, title, 1.6)
	_hands(false)
	_say("%-15s %4.0f s, %s" % [title, clock - from, _state()])
	await _meet("%s %s" % [title, _turn()])

# ---- doors -------------------------------------------------------------

## A place on this floor from which the other one is not "there" yet.
func _far_from(stop: Vector3, door: Vector3) -> Vector3:
	var map := _player.get_world_3d().navigation_map
	var best := Vector3.INF
	for i in 300:
		var a := i * 2.4
		var q := NavigationServer3D.map_get_closest_point(map, stop + Vector3(cos(a), 0, sin(a)) * (7.0 + 0.03 * i))
		var gap := q.distance_to(stop)
		if gap > 7.5 and gap < 20.0 and (q - stop).dot(stop - door) > 0.0 and absf(q.y - stop.y) < 4.0 and gap < best.distance_to(stop) and _reach(stop, q):
			best = q
	return best

## First one alone at it, then the other one too, who uses it.
func _through_the_door(to: StringName) -> bool:
	var here := Game.level_id
	var door := _level.get_node(^"Back") as WayBack
	var stop := _stop(to)
	var first := _my_turn()
	await _meet("before the door %s" % _turn())
	# Not both on the one rope at the same time
	var away := _far_from(stop, door.global_position)
	if here != &"l4_fever" and _good(away != Vector3.INF, "there is room to stand apart"):
		if first:
			await _walk(stop, "the door", 1.2)
		else:
			await _walk(away, "away from the door", 1.2)
		_hands(false)
		await _meet("apart %s" % _turn())
		if first:
			await _straight_on(func() -> Vector3: return door.global_position, 2.0, 6.0)
			_good(door.prompt(_player) == "Wait for %s" % ("Moss" if host else "Marlow"), "alone at the door, with the other %.0f m off, it says: %s" % [_pal().global_position.distance_to(_player.global_position), door.prompt(_player)])
			await _press_long(door.use_point(), func() -> bool: return Game.is_busy(), 2.5)
			_good(not Game.is_busy() and Game.level_id == here and _player.controlled, "and does not open")
		await _meet("tried %s" % _turn())
	else:
		_turn()
		_turn()
	if not first or here == &"l4_fever":
		await _walk(stop + (Vector3.ZERO if not first else Vector3(1.2, 0, 0)), "the door", 1.3)
	_hands(false)
	await _secs(1.0)
	await _meet("both at the door %s" % _turn())
	var gone := func() -> bool: return Game.is_busy() or Game.level_id != here
	if here == &"garden":
		await _one_lies_there(first, func() -> void:
			await _straight_on(func() -> Vector3: return door.global_position, 2.0, 6.0)
			_good(door.prompt(_player) == "Wait for %s" % ("Moss" if host else "Marlow"), "with the other lying there it says: %s" % door.prompt(_player))
			await _press_long(door.use_point(), gone, 2.5), gone)
	_scenes.clear()
	if first:
		await _until(gone, 20.0)
	else:
		await _straight_on(func() -> Vector3: return door.global_position, 2.0, 6.0)
		await _press_long(door.use_point(), gone, 10.0)
	if not _good(gone.call(), "both go through"):
		_say("   it says %s to this one, at %s; the other at %s" % [door.prompt(_player), _here(), _pal().global_position.snappedf(0.1)])
	return await _arrived(to, here)

## By the end of the level, which leads on towards the story. One alone there does not take the other along.
func _by_the_end(to: StringName) -> bool:
	var here := Game.level_id
	var goal := _level.find_child(LateWays.EXITS[here], true, false) as Node3D
	var first := _my_turn()
	_scenes.clear()
	await _meet("before the end %s" % _turn())
	var gone := func() -> bool: return Game.is_busy() or Game.level_id != here
	var go := func() -> void:
		_hands(false)
		var time := 0.0
		while time < 12.0 and not gone.call() and ((goal.global_position - _player.global_position) * Vector3(1, 0, 1)).length() > 0.8:
			_look(Vector3(goal.global_position.x, _player.view.aim_origin().y, goal.global_position.z))
			_bot._key("forward", time > 0.4)
			await _tick()
			time += 1.0 / 60.0
			if not is_instance_valid(goal):
				break
		_bot.release_all()
	if first:
		await go.call()
		await _ticks_until(gone, 3.0)
		_good(not gone.call(), "one alone at the end does not leave")
	await _meet("one is there %s" % _turn())
	if here == &"l4_fever":
		# Whoever gets up in the way out leaves with the other at that very moment, as they should: it is shut to them until both have
		# said that they stand
		await _one_lies_there(first, go, gone, goal as Area3D)
		if is_instance_valid(goal):
			(goal as Area3D).monitoring = true
	if not first:
		await go.call()
	_good(await _until(gone, 20.0), "with both there it goes on")
	return await _arrived(to, here)

## `first` falls there and is not dead. The other one does `tries`, which must not take the two of them away, and then helps.
func _one_lies_there(first: bool, tries: Callable, gone: Callable, shut: Area3D = null) -> void:
	var me := _player as CoopPlayer
	helping = true
	if first:
		await _until(func() -> bool: return me._shield <= 0.0, 10.0)
		me.invulnerable = false
		Coop.people.hurting = true
		for i in 2:
			me.take_hit(Hit.make(80.0, &"melee", null, me.aim_point(), Vector3.BACK))
		Coop.people.hurting = false
		_good(await _until(func() -> bool: return me.down, 2.0), "one falls by the way out")
	else:
		_good(await _until(func() -> bool: return _pal().down, 8.0), "the other one is seen to lie there")
		await tries.call()
		await _ticks_until(gone, 3.0)
		_hands(false)
	_good(not gone.call(), "and nobody leaves with one lying there")
	if shut and is_instance_valid(shut):
		shut.monitoring = false
	await _meet("tried with one down %s" % _turn())
	if first:
		_good(await _ticks_until(func() -> bool: return not me.down and me.controlled, 40.0), "helped up again")
		me.invulnerable = true
	helping = false
	if not first:
		_good(await _ticks_until(func() -> bool: return not _pal().down, 40.0), "the other one stands again")
	_hands(false)
	await _meet("both up again %s" % _turn())

func _down_the_blowhole() -> bool:
	var hole := _level.find_child("Blowhole", true, false) as TopsideBlowhole
	var first := _my_turn()
	var stop := _stop(&"l4_fever")
	await _walk(stop + Vector3(0, 0, 0.0 if first else 1.3), "the blowhole", 1.0)
	_hands(false)
	await _meet("at the rope %s" % _turn())
	_scenes.clear()
	var gone := func() -> bool: return hole._leaving or Game.is_busy()
	if first:
		await _straight_on(func() -> Vector3: return hole._rope.global_position, 2.0, 6.0)
		for i in 4:
			await _ticks_until(hole.drawing_in, 20.0)
			if await _press_long(hole._rope.use_point(), gone, 4.0):
				break
	_good(await _until(gone, 60.0), "both go down the rope")
	return await _arrived(&"l4_fever", &"topside")

func _arrived(id: StringName, from: StringName) -> bool:
	if not await _in(id):
		return false
	var stop := _stop(from)
	_good(_player.global_position.distance_to(stop) < 3.0 and _player.is_on_floor(), "%s: by the door from %s: %s, it is at %s" % [id, from, _here(), stop.snappedf(0.1)])
	# Until their first word comes the other is unseen, and kept where this one stands
	_good(await _until(func() -> bool: return _pal().visible, 20.0), "%s: the other is to be seen" % id)
	var gap := _pal().global_position.distance_to(_player.global_position)
	_good(gap > 0.5 and gap < 4.0, "%s: both at one place: %.1f m apart" % [id, gap])
	await _as_it_was(id)
	at_step += 1
	await _meet("in %s %s" % [id, _turn()])
	await _compare("%s %s" % [id, _turn()])
	return true

func _hostile() -> Array:
	var foes := _level.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.alive and not e.is_queued_for_deletion() and e.hostile_to_player())
	var names := foes.map(func(e: Enemy) -> String: return String(e.name))
	names.sort()
	return names

func _the_end() -> void:
	_at_the_end[Game.level_id] = _hostile()
	_say("left alive there: %s" % [_hostile()])
	await super()

## A place that is only visited, and the story as it stood.
func _as_it_was(id: StringName) -> void:
	if not _goal:
		return
	_good(_scenes.is_empty(), "%s: no scene plays: %s" % [id, _scenes])
	_good(Coop.cleared() == (id != STORY), "%s: this one knows whether it is a visit" % id)
	_good(await _until(func() -> bool: return Game.objective == _goal, 5.0), "%s: it still says '%s'" % [id, Game.objective])
	if id != STORY:
		# Whoever they left alive is still there, and nobody else
		var names := _hostile()
		if not _left_there.has(id):
			var left: Array = _at_the_end.get(id, [])
			_good(names.all(func(n: String) -> bool: return n in left), "%s: nobody has come back to life, of %s: %s" % [id, left, names])
			_left_there[id] = names
		var before: Array = _left_there[id]
		_good(names == before, "%s: nobody is there to fight but whom they left, %s: %s" % [id, before, names])
		_good(both_came or not Game.in_combat(), "%s: no fight" % id)
		_good(await _swap("foes %s" % _turn(), names) == names, "%s: the same for both" % id)
		_say("   alive there: %s" % [Coop.foes.roll()])
	if host:
		_good(SaveFile.read().level == String(STORY), "%s: the save stands in the story: %s" % [id, SaveFile.read().level])
	else:
		_good(await _until(func() -> bool: return Coop.tale.can_carry_on(), 5.0) and Coop.tale._copy.get("level", "") == String(STORY), "%s: the guest could carry on alone, in the story: %s" % [id, Coop.tale._copy.get("level", "")])

# ---- on the way --------------------------------------------------------

func _garden_back() -> void:
	await _foot(Vector3(0, -4, -221), "the far shelf")
	await _ferry(true)
	await _foot(Vector3(0, -6, -99), "the ring")
	await _foot(_stop(&"l4_fever"), "where it began")

## Over the hollow on the strider, whichever way.
func _ferry(home: bool) -> void:
	var st := _level.get("strider") as GardenStrider
	var from := Vector3(0, -4, -221) if home else Vector3(0, -4, -134)
	var to := Vector3(0, -4, -132) if home else Vector3(0, -4, -221)
	var side := 1.0 if _my_turn() else -1.0
	var here := func() -> bool: return not st.moving and (st.along > st.length() - 0.5 if home else st.along < 1.0)
	var there := func() -> bool: return not st.moving and (st.along < 0.5 if home else st.along > st.length() - 0.5)
	for attempt in 3:
		await _walk(from + Vector3(side, 0, 0), "the shelf", 1.2)
		_hands(false)
		if not _good(await _ticks_until(here, 150.0), "the strider comes for them: %.1f of %.1f" % [st.along, st.length()]):
			break
		await _straight_on(func() -> Vector3: return st.to_global(Vector3(0.7 * side, 0, 0.4)), 0.4, 12.0)
		var over := await _ticks_until(there, 150.0)
		_say("   on the strider %s, at %.1f of %.1f, the other one %s" % [st.carries(_player), st.along, st.length(), "aboard" if st.carries(_pal()) else "not aboard"])
		if over and await _straight_on(func() -> Vector3: return to, 1.0, 12.0):
			_good(true, "over the hollow")
			await _meet("over the hollow %s" % _turn())
			return
	_carry(to, "over the hollow")
	await _meet("over the hollow %s" % _turn())

## The rope that they came down by, up again.
func _up_the_rope() -> void:
	var stop := _stop(&"topside")
	await _foot(Vector3(-9, 12.4, 112), "the passage")
	if not _my_turn():
		await _ticks_until(func() -> bool: return _noted("up the rope"), 60.0)
	await _walk(Vector3(-13, 13.45, 122.8), "the foot of the rope", 1.0)
	var up := func() -> bool: return _player.global_position.y > 24.8 and _player.is_on_floor()
	await _climb(_level.get_node(^"Play/Rope") as Ladder, up, "the rope", stop, false)
	_good(up.call(), "up the rope again: %s" % _here())
	_note("up the rope")
	await _walk(stop + Vector3(1.0 if _my_turn() else -0.6, 0, 0), "the ledge", 1.0)
	_hands(false)
	await _meet("both up %s" % _turn())

func _both_fall(door: String) -> void:
	var level := _level.get_instance_id()
	await _meet("both fall %s" % _turn())
	_player.invulnerable = false
	Coop.people.hurting = true
	_player.health = 20.0
	_player.take_hit(Hit.make(500.0, &"claw", _player, _player.global_position, Vector3.FORWARD))
	Coop.people.hurting = false
	_scenes.clear()
	_good(await _until(func() -> bool: return not is_instance_id_valid(level), 30.0), "both are down, and it begins again")
	if not await _in(Game.level_id):
		return
	# Whom they left there may have hit them since
	_good(_player.alive and (_player.health >= LEAST or _left_there.get(Game.level_id, []) != []), "with %d health" % _player.health)
	_good(_player.global_position.distance_to((_level.get_node(door) as Node3D).global_position) < 3.0, "at the door they came by: %s" % _here())
	await _as_it_was(Game.level_id)
	await _meet("after the fall %s" % _turn())

func _guest_comes_anew() -> void:
	var here := Game.level_id
	await _meet("the guest goes %s" % _turn())
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		_good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "and is back")
	else:
		Coop.leave()
		await get_tree().create_timer(2.0).timeout
		_good(await _join(_at_port), "the guest is let in again")
	_scenes.clear()
	if await _in(here):
		await _as_it_was(here)
		await _meet("back again %s" % _turn())
		await _compare("back again %s" % _turn())

## Longer alone than it takes for the ways for one to open. That must not take the host away.
func _host_alone() -> void:
	var here := Game.level_id
	var stayed := "stayed %s" % _turn()
	await _meet("the host alone %s" % _turn())
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		Coop.tale._alone = CoopTale.ALONE + 1.0
		Game.checkpoint_reached.emit()
		await get_tree().create_timer(1.5).timeout
		_good(not Game.is_busy() and Game.level_id == here and Coop.paired, "the host is still there: %s" % Game.level_id)
		_note(stayed)
		_good(await _until(func() -> bool: return Coop.link.other != 0, 90.0), "the guest is back")
	else:
		Coop.leave()
		await _until(func() -> bool: return _noted(stayed), 30.0)
		_good(await _join(_at_port), "the guest is let in again")
	_scenes.clear()
	if await _in(here):
		await _as_it_was(here)
		await _meet("two again %s" % _turn())
