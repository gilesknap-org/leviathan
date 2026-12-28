extends "res://coop/tests/pair_back.gd"
# The hatch in Haldie's back, his weak spot, for both players: it opens and shuts for the guest when it does for the host, also for a
# guest who comes back while it stands open and after the level is loaded again. A shot at it does the same whoever fires it.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/heights/test/pair_hatch.gd delay=40 loss=2 most=400 rooms=all
#   run.sh render ... show=<folder>    and a picture of it from either side

const HERE := &"heights"
const SHOT := 10.0
## As haldie_model.gd shows the phases.
const WEAR := [0.0, 0.45, 1.0]

var _him: HeightsHaldie
var _shown: Array[Hit] = []

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	calm = true
	var port := int(args[1])
	if host:
		if not _good(Coop.open_game(port) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.start_level(HERE)
	elif not _good(await _join(port), "the guest is let in"):
		return
	_skip_scenes()
	if not await _in(HERE) or not await _fight("first"):
		return
	await _opens_and_shuts("first")
	await _shots("first", true)
	await _shots("first", false)
	await _next_phase(2)
	await _comes_back(port)
	await _shots("come back", true)
	await _next_phase(3)
	await _loads()
	if not await _in(HERE) or not await _fight("again"):
		return
	_good(_him.phase == 1 and _him.puppet().broken == 0.0, "he is as good as new: phase %d, %.2f" % [_him.phase, _him.puppet().broken])
	await _opens_and_shuts("again")
	await _shots("again", true)
	await _dies()
	await _meet("end")

func _in(id: StringName) -> bool:
	if not _good(await _until(func() -> bool: return _both() and Coop.tale.begun() and Game.level_id == id and not Story.in_cutscene, 120.0), "both are in %s" % id):
		return false
	_take_over()
	_hands(false)
	_him = _level.get_node_or_null("Play/FightParade/Haldie")
	_player.hit_landed.connect(func(hit: Hit, _killed: bool) -> void: _shown.append(hit))
	await _meet("in %d" % Coop.tale.epoch)
	return true

## He gets down off his float, and from then on only walks about.
func _fight(when: String) -> bool:
	_put(Vector3(-4.0 if host else -5.5, 0.2, 6.0))
	if host:
		var parade := _level.get_node("Play/Parade") as HeightsParade
		if not parade.begun():
			parade._put(parade._curve.get_baked_length() - 0.5)
			parade.start()
		await _until(func() -> bool: return _him._fighting and not _him.riding, 40.0)
	if not _good(await _until(func() -> bool: return is_instance_valid(_him) and Coop.foes.id_of(_him) > 0 and _him._fighting and Game.boss == _him, 40.0), "%s: the fight has begun" % when):
		return false
	_tame()
	_good(await _ticks_until(_is.bind(false), 6.0), "%s: the hatch is shut" % when)
	await _meet("fight " + when)
	return true

func _tame() -> void:
	if host:
		_him._rest = INF
		_him._hatch = INF

## All of it: the lid, and the engine behind it.
func _is(open: bool) -> bool:
	var puppet := _him.puppet()
	return puppet.core.visible == open and (puppet.hatch.rotation.y < -1.9 if open else puppet.hatch.rotation.y > -0.2)

func _state_of_it() -> String:
	return "engine %s, lid at %.2f" % ["bare" if _him.puppet().core.visible else "covered", _him.puppet().hatch.rotation.y]

func _opens_and_shuts(when: String) -> void:
	if host:
		_him.machine_wait = 0.0
		_him.machine(SHOT, _him.global_position + Vector3(3, 0, 0))
	_good(await _ticks_until(_is.bind(true), 2.0), "%s: something runs into him and it opens: %s" % [when, _state_of_it()])
	await _picture(when)
	await _meet("opened " + when)
	_good(await _ticks_until(_is.bind(false), 7.0), "%s: and shuts: %s" % [when, _state_of_it()])
	await _meet("shut " + when)

func _picture(when: String) -> void:
	var to := OS.get_environment("PICTURES")
	if not to:
		return
	_level.hud.visible = false
	_player.view.camera.make_current()
	for i in 6:
		_put(_him.to_global(Vector3(0.5 if host else -0.5, 0.1, 4.2)))
		var way := _him.to_global(Vector3(0, 1.7, 0)) - _player.view.global_position
		_player.view.set_facing(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await _tick()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(to.path_join("%s_%s.png" % [when, "host" if host else "guest"]))
	_put(Vector3(-4.0 if host else -5.5, 0.2, 6.0))

## Held as it is until both have fired.
func _hold(open: bool) -> void:
	_him.open = 1.0 if open else 0.0

## One shot each from behind him, at what this machine shows of the hatch.
func _shots(when: String, open: bool) -> void:
	var called := "%s, %s" % [when, "open" if open else "shut"]
	var hold := _hold.bind(open)
	if host:
		get_tree().physics_frame.connect(hold)
	await _ticks_until(_is.bind(open), 2.0)
	await _secs(0.5)
	var lost := {}
	for who: String in ["host", "guest"]:
		await _meet("%s, %s fires" % [called, who])
		var before := _him.health
		if host == (who == "host"):
			_shown.clear()
			var at := _him.to_global(Vector3(0, 1.92, 0.9))
			var from := _him.to_global(Vector3(0, 2.0, 4.5))
			var ray := PhysicsRayQueryParameters3D.create(from, from + (at - from) * 1.3, Layers.HITBOX)
			ray.collide_with_areas = true
			var met := _player.get_world_3d().direct_space_state.intersect_ray(ray)
			if _good(met and met.collider is Hitbox and met.collider.owner_body == _him and met.collider.part == &"weak", "%s: a shot by the %s finds the hatch" % [called, who]):
				met.collider.take_hit(Hit.make(SHOT, &"rivet", _player, met.position, (at - from).normalized()))
			_good(await _ticks_until(func() -> bool: return not _shown.is_empty(), 2.0) and _shown[0].weak == open and _shown[0].blocked != open, "%s: the %s is shown %s" % [called, who, "a hit where it hurts" if open else "that it glanced off"])
		await _secs(0.7)
		await _meet("%s, %s has fired" % [called, who])
		lost[who] = snappedf(before - _him.health, 0.1)
	_good(lost.host > 0.0 and absf(lost.host - lost.guest) < 0.3, "%s: a shot does the same whoever fires it: %s" % [called, lost])
	if host:
		get_tree().physics_frame.disconnect(hold)
	await _meet(called + " over")

func _next_phase(to: int) -> void:
	if host:
		_him.take_hit(Hit.make(9999.0, &"machine", null, _him.aim_point(), Vector3.UP))
		_tame()
	_good(await _ticks_until(func() -> bool: return _him.phase == to and is_equal_approx(_him.puppet().broken, WEAR[to - 1]), 2.0), "phase %d shows on him: %d, %.2f" % [to, _him.phase, _him.puppet().broken])
	await _secs(2.5)
	_tame()
	await _meet("phase %d" % to)

## The guest goes, and is back while it stands open.
func _comes_back(port: int) -> void:
	if host:
		var hold := _hold.bind(true)
		get_tree().physics_frame.connect(hold)
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		_good(await _until(func() -> bool: return Coop.link.other != 0 and _both(), 60.0), "and is back")
		await _until(func() -> bool: return _noted("saw it open"), 40.0)
		get_tree().physics_frame.disconnect(hold)
	else:
		Coop.leave()
		await get_tree().create_timer(2.0).timeout
		if not _good(await _join(port), "the guest is let in again") or not _good(await _until(func() -> bool: return _both() and Game.level_id == HERE, 60.0), "and in the level"):
			return
		_take_over()
		_hands(false)
		_player.hit_landed.connect(func(hit: Hit, _killed: bool) -> void: _shown.append(hit))
		_him = _level.get_node_or_null("Play/FightParade/Haldie")
		_good(is_instance_valid(_him) and await _ticks_until(_is.bind(true), 3.0), "come back while it is open: %s" % _state_of_it())
		_good(is_equal_approx(_him.puppet().broken, WEAR[1]), "and he is as worn as he was: %.2f" % _him.puppet().broken)
		_note("saw it open")
	_good(await _ticks_until(_is.bind(false), 3.0), "come back: and it shuts: %s" % _state_of_it())
	await _meet("come back")

func _loads() -> void:
	var was: int = Coop.tale.epoch
	if host:
		_him.open = 5.0
		await _secs(0.5)
		Game.save()
		Game.continue_game()
	_good(await _until(func() -> bool: return Coop.tale.epoch > was and _both(), 90.0), "the level is loaded again while it is open")

func _dies() -> void:
	if host:
		for turn in 30:
			if not _him.alive:
				break
			_him.take_hit(Hit.make(9999.0, &"machine", null, _him.aim_point(), Vector3.UP))
			await _secs(0.5)
	_good(await _until(func() -> bool: return not _him.alive, 20.0), "he is dead")
	_good(await _ticks_until(_is.bind(true), 3.0), "and it hangs open: %s" % _state_of_it())
