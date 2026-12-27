extends "res://levels/l3_cisterns/test/pair_tide.gd"
# Two games go through what Topside asks of two (deep/docs/COOP_STORY.md, section 13): the lamp room, the mast, and all that only
# one of them touches and both must see.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/topside/test/pair_top.gd delay=40 loss=2 most=400 rooms=lens   or mast, alone, copy, kite, drill, boat, sneeze, descend, joined by +

var _port := 0

func play(args: PackedStringArray) -> void:
	_port = int(args[1])
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	calm = true
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.start_level(&"topside")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"topside", 120.0 if DisplayServer.get_name() == "headless" else 400.0), "both are on the island"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	# Not in the moment before it either: the opening ends by putting both where the level begins
	await _until(func() -> bool: return Coop.tale.begun() and not Story.in_cutscene, 60.0)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			zone.load_state(true)
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("_" + part_)
		await _meet("done " + part_)
	await _meet("end")

func _land(at: Vector3) -> Vector3:
	var hit := _level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 6.0, Layers.WORLD))
	return hit.position + Vector3.UP * 0.05 if hit else at

## Look at something for a while.
func _gaze(at: Vector3, time: float) -> void:
	await _ticks_until(func() -> bool:
		_look(at)
		return false, time)

# ---- the lamp room -----------------------------------------------------

func _room() -> LensPuzzle:
	return _level.find_children("*", "LensPuzzle", true, false)[0]

func _lens() -> void:
	var p := _room()
	var s := p.shutter
	if not _good(s != null, "the lamp room is laid out for two"):
		return
	var window := p.to_global(Vector3(-3.4, 0.05, -5.75))
	_put(window if host else p.to_global(Vector3(1.7, 0.05, -5.85)))
	await _meet("in the lamp room")
	_good(await _ticks_until(func() -> bool: return s.sun, 4.0), "there is sun at first")
	_good(await _ticks_until(func() -> bool: return p._beams.mesh.get_surface_count() > 0, 1.0), "and there are bars")
	_good(await _ticks_until(func() -> bool: return not s.sun, 12.0), "then the board falls to")
	await _secs(0.5)
	_good(p._beams.mesh.get_surface_count() == 0 and p._lit.values().all(func(on: bool) -> bool: return not on), "and it is dark: no bars, no marks")
	# What each of them can see
	var eye := p.to_local(_player.eye_position())
	var hidden := LensPuzzle.MARKS.filter(func(m: int) -> bool: return s.hides(eye, LensPuzzle.toward(m, LensPuzzle.COAST)))
	_good(hidden.size() == (0 if host else 4), "from %s %d marks are behind the sheet" % [eye.snapped(Vector3.ONE * 0.1), hidden.size()])
	if not host:
		# Wherever a prism can be reached from, the sheet hides every mark
		var open := {}
		for i in 60:
			var from := Vector3(-3.0 + 0.12 * i, 1.65, -6.15)
			if not s.reaches(from):
				continue
			for q: PuzzlePiece in p.pieces:
				if String(q.name).begins_with("Prism"):
					var at := LensPuzzle.toward(q.value - 3, LensPuzzle.RING)
					if from.distance_to(at) < PlayerInteract.REACH + q.extra_reach:
						for m: int in LensPuzzle.MARKS:
							if not s.hides(from, LensPuzzle.toward(m, LensPuzzle.COAST)):
								open[m] = [from.x, q.value]
		_good(open.is_empty(), "nobody at the prisms sees a mark: %s" % open)
		# By hand: one is taken and moved
		var prism := p.piece("Prism_2")
		var was := prism.value
		_good(await _press(_prism_at(p, prism), func() -> bool: return prism.value != was, 0.0), "a prism is moved in the dark: %d to %d" % [was, prism.value])
		await _secs(0.6)
	await _meet("moved")
	_good(p.at("Prism_2") != LensPuzzle.BEGIN_AT[2], "both rooms have it: %d" % p.at("Prism_2"))
	# All right, but in the dark
	if not host:
		for i in 60:
			var move := p.next_move()
			if move.is_empty():
				break
			p.walk_to(move[0], move[1])
			await _secs(0.15)
	await _secs(1.5)
	await _meet("set")
	_good(p.next_move().is_empty() and not p.is_solved, "all stands right and nothing comes of it in the dark")
	if host:
		_good(await _grip(s._cord, func() -> bool: return p.is_solved, 10.0), "the cord brings the sun, and it is solved")
		_bot._key("use", false)
	else:
		_good(await _ticks_until(func() -> bool: return p.is_solved, 12.0), "solved here too")
	await _secs(2.5)
	_good(s.one and s.sun and s._wall.disabled and p._beams.mesh.get_surface_count() > 0, "the board stays open and the sheet is down")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"puzzle_lens")), 5.0), "and the story knows")

func _prism_at(p: LensPuzzle, prism: PuzzlePiece) -> Vector3:
	return p.to_global(LensPuzzle.toward(prism.value - 3, LensPuzzle.RING))

# ---- the mast ----------------------------------------------------------

func _mast() -> void:
	var piece := _find("PairMast") as PairMast
	if not _good(piece != null, "there are two ends"):
		return
	if host:
		Game.set_flag(&"topside_saddle")
	var mine := piece._ends[0 if host else 1]
	var side := (mine.global_position - (mine.get_parent() as Node3D).global_position).slide(Vector3.UP).normalized()
	_put(_land(mine.global_position + side * 0.9))
	await _meet("at the mast")
	_good(piece._ends[0].global_position.distance_to(piece._ends[1].global_position) > 4.5, "too far apart for one")
	# The level offers it to one as the flag comes; the piece takes that back a tick later
	await _secs(0.2)
	_good(not (_find("Lift") as Interactable).enabled, "and nobody lifts it alone")
	var before: Vector3 = (get_tree().get_nodes_in_group(&"fallen_mast")[0] as Node3D).position
	if host:
		var most := [0.0]
		var said := [false]
		var from := Time.get_ticks_msec()
		await _grip(mine, func() -> bool:
			most[0] = maxf(most[0], piece.strain)
			said[0] = said[0] or mine.waiting != ""
			return Time.get_ticks_msec() - from > 4000, 8.0)
		_bot._key("use", false)
		_good(not piece.up and most[0] > 0.05 and most[0] < 0.2 and said[0], "one end comes up a little and no more: %.2f, and it says so" % most[0])
	await _meet("one alone")
	await _secs(1.0)
	_good(before.distance_to((get_tree().get_nodes_in_group(&"fallen_mast")[0] as Node3D).position) < 0.02, "it lies as it lay")
	_good(await _grip(mine, func() -> bool: return piece.up, 12.0), "both together lift it")
	_bot._key("use", false)
	_good(_level.get("_mast_down") and (_level.get("_mast") as StaticBody3D).collision_layer == 0, "and nothing is in the way any more")
	_good(await _until(func() -> bool: return bool(Game.flag(&"topside_biscuit")) and not Story.in_cutscene, 60.0), "the scene is played to both")
	await _secs(1.5)
	var gap := _player.global_position.distance_to(_pal().global_position)
	_good(gap > 0.75 and gap < 4.0, "they stand beside each other after it: %.2f m" % gap)
	await _biscuit()

## One person holds on to both ends.
func _alone() -> void:
	var piece := _find("PairMast") as PairMast
	if host:
		Game.set_flag(&"topside_saddle")
	_put(_land(_level.find_child("Lift").global_position + Vector3(0, 0, 1.5) if host else _level.find_child("Lift").global_position + Vector3(9, 0, 9)))
	await _meet("one at the mast")
	if host:
		piece._hear(&"grip", 0, ["End0", true, Vector2.ZERO])
		piece._hear(&"grip", 0, ["End1", true, Vector2.ZERO])
	await _secs(3.0)
	_good(not piece.up and piece.strain < 0.2, "both ends in the hands of one: it only strains, %.2f" % piece.strain)
	if host:
		_good(piece.strain > 0.05, "but it does strain")
		piece._hear(&"grip", 0, ["End0", false, Vector2.ZERO])
		piece._hear(&"grip", 0, ["End1", false, Vector2.ZERO])
	await _secs(0.5)

## Somebody who joins after a checkpoint has something to carry on from, and what is saved between two checkpoints reaches them.
func _copy() -> void:
	var tale := Coop.tale
	if host:
		(_level as Level).keep_progress(_level.find_children("*", "Checkpoint", true, false)[0])
	_good(await _ticks_until(func() -> bool: return Game.checkpoint_id != "" if host else tale.can_carry_on(), 10.0), "a checkpoint")
	await _meet("going")
	if not host:
		await _secs(0.5)
		Coop.leave()
		_good(not tale.can_carry_on(), "gone, with nothing in the hand")
		await _secs(1.5)
		_good(await _join(_port), "the guest is let in again")
	else:
		await _until(func() -> bool: return Coop.link.other == 0, 20.0)
	_good(await _until(func() -> bool: return _both() and Game.level_id == &"topside", 90.0), "both are there again")
	_take_over()
	_hands(false)
	if not host:
		_good(await _ticks_until(func() -> bool: return tale.can_carry_on(), 10.0), "whoever has just come could carry on")
	var place: String = await _swap("place", Game.checkpoint_id if host else String(tale._copy.get("checkpoint", "")))
	if not host:
		_good(place == tale._copy.get("checkpoint", ""), "from where the save is: %s" % place)
		_good(tale._copy.get("loadout", {}).get("weapons") == Game.loadout.to_dict().get("weapons"), "with their own things")
	else:
		Game.set_flag(&"test_between")
		Game.save()
	if not host:
		_good(await _ticks_until(func() -> bool: return tale._copy.get("flags", {}).get("test_between", false), 10.0), "and what is saved between two checkpoints comes too")
	await _meet("copied")

func _biscuit() -> void:
	var b: Biscuit = _level.get("biscuit")
	_good(b.following or not host, "it follows")
	await _secs(3.0)
	var at: Vector3 = b.global_position
	var theirs: Vector3 = await _swap("biscuit", at)
	_good(at.distance_to(theirs) < 1.5, "it is in the same place for both: %.2f m" % at.distance_to(theirs))
	# It keeps to whoever is near. The guest strokes it
	if not host:
		_good(await _ticks_until(func() -> bool:
			_look(b._touch.global_position)
			var to := b.global_position - _player.global_position
			if to.length() > 1.6:
				_put(_land(b.global_position - to.slide(Vector3.UP).normalized() * 1.2))
			_bot._key("use", _player.interact.target == b._touch and Engine.get_physics_frames() % 40 < 8)
			return b.model.clip == &"stroke", 15.0), "the guest strokes it")
		_bot._key("use", false)
		_note("stroked")
	else:
		_good(await _ticks_until(func() -> bool: return b.friend is CoopPartner, 20.0), "and is its friend now")
		await _ticks_until(func() -> bool: return _noted("stroked"), 20.0)

# ---- things for one that both see --------------------------------------

func _kite() -> void:
	var kite := _find("Kite") as TopsideKite
	_put(_land(kite.global_position + (Vector3(1.0, 0, 1.2) if not host else Vector3(-2.6, 0, 2.0))))
	await _meet("at the kite")
	if not host:
		_good(await _press(kite._hold.use_point(), func() -> bool: return kite.held, 0.0), "the guest takes the string")
	else:
		_good(await _ticks_until(func() -> bool: return kite.held, 15.0), "it flies for the host")
		_good(kite._player is CoopPartner and kite._hold.prompt(_player) == Coop.wait_for_them(), "and it is the other's turn")
	await _meet("flying")
	await _gaze(_player.eye_position() + Vector3(3, 10, 3), 5.0)
	_good(kite._kite.global_position.y > _player.global_position.y + 25.0, "it is high up: %.0f m" % (kite._kite.global_position.y - _player.global_position.y))
	_good(await _ticks_until(func() -> bool:
		_look(_player.eye_position() + Vector3(3, 10, 3))
		return bool(Game.flag(&"topside_photo")), 10.0), "it has taken its picture")
	_good(await _ticks_until(func() -> bool: return kite.shown, 6.0), "and the picture is held up to both")
	await _meet("picture")
	if not host:
		_good(await _press(kite._hold.use_point(), func() -> bool: return not kite.held, 0.0), "the string is pegged down")
	else:
		_good(await _ticks_until(func() -> bool: return not kite.held, 15.0), "and down it comes for the host")

func _drill() -> void:
	if host:
		Game.set_flag(&"topside_rig")
	var stop := _find("DrillStop") as Interactable
	_put(Vector3(-53, 29.2, 67.6) if not host else Vector3(-51, 29.4, 70.0))
	await _meet("at the drill")
	if not host:
		_good(await _press_long(stop.use_point(), func() -> bool: return bool(Game.flag(&"topside_drill")), 20.0), "the guest draws it out")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"topside_drill")), 20.0), "it is out")
	await _secs(4.0)
	var hum: AudioStreamPlayer3D = _level.get("_drill")
	_good(hum != null and hum.volume_db < -30.0, "and quiet: %.0f dB" % (hum.volume_db if hum else 0.0))
	_good(not stop.enabled, "nobody can draw it twice")

func _boat() -> void:
	var boat := _find("Nellie") as TopsideNellie
	var post := _find("WinchPost") as Node3D
	_put(_land(post.global_position + (Vector3(0.9, 0.3, 0.5) if not host else Vector3(-1.5, 0.3, 0.9))))
	await _meet("at the winch")
	if not host:
		for turn in 3:
			var was := boat.done
			# Hauling while the water falls is refused on purpose, and a slow line can make it that late: then at the next rise again
			for attempt in 4:
				_good(await _ticks_until(func() -> bool: return boat.done > was or (TopsideNellie.water_rising() and boat._winch.enabled and not boat._busy), 30.0), "the water rises")
				await _secs(0.4)
				if boat.done > was or await _press_long(boat._winch.use_point(), func() -> bool: return boat.done > was, 8.0):
					break
			_good(boat.done > was, "the guest hauls: %d" % boat.done)
	_good(await _ticks_until(func() -> bool: return boat.done == 3 and not boat._busy, 90.0), "she is off")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"topside_nellie")), 5.0), "and known to be afloat")
	var at := boat._hull.position
	_good(at.distance_to(boat.afloat) < 1.0, "she floats where she should: %s" % at)

func _open_hole() -> TopsideBlowhole:
	var hole := _find("Blowhole") as TopsideBlowhole
	if host:
		for f: StringName in [&"topside_saddle", &"topside_rig", &"topside_drill", &"puzzle_lens", &"topside_rope", &"topside_biscuit"]:
			Game.set_flag(f)
	_good(await _ticks_until(func() -> bool: return hole.open > 0.95, 20.0), "the way down is open")
	return hole

func _sneeze() -> void:
	var hole := await _open_hole()
	_put(_land(hole.global_position + Vector3(6.0, 0, 3.0)))
	await _meet("at the hole")
	if not host:
		var hp := _player.health
		hole._sneeze.player_entered.connect(func(p: Player) -> void: _say("in its nose: %s at %s, %s" % [p.name, p.global_position, _player.velocity]))
		_put(hole.global_position + Vector3(0, 0.5, 0))
		_good(await _ticks_until(func() -> bool: return _player.global_position.y < hole.global_position.y - 4.0, 6.0), "the guest falls in")
		_good(await _ticks_until(func() -> bool: return _player.global_position.y > hole.global_position.y + 0.8 and _player.velocity.y > 1.0, 6.0), "and is sneezed out, not at %s with %s" % [_here(), _player.velocity])
		await _secs(4.0)
		_good(_player.alive and _player.global_position.y > hole.global_position.y - 1.0 and _player.health > hp - 1.0, "and lands beside it: %s" % _here())
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"topside_sneezed")), 20.0), "both know")

func _descend() -> void:
	var hole := await _open_hole()
	var near := hole._rope.global_position + Vector3(0.7, -0.4, 0.6 if host else -0.6)
	_put(_land(near))
	await _meet("at the rope")
	if not host:
		_good(await _ticks_until(func() -> bool:
			_look(hole._rope.use_point())
			_bot._key("use", _player.interact.target == hole._rope and hole._why_not() == "" and Engine.get_physics_frames() % 40 < 8)
			return hole._leaving, 60.0), "the guest takes the rope")
		_bot._key("use", false)
	else:
		_good(await _ticks_until(func() -> bool: return hole._leaving, 60.0), "and the host goes too")
	await _secs(6.5)
	var gap := _player.global_position.distance_to(_pal().global_position)
	_good(_player.global_position.y < hole.global_position.y - 1.0 and gap > 0.8 and gap < 5.0, "both go down, one above the other: %.1f m, at %s" % [gap, _here()])
	_good(await _until(func() -> bool: return _level.finished or Game.level_id != &"topside", 30.0), "and the chapter is over")
