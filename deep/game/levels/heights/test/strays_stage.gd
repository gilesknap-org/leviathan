extends Node
# The arcade's fight, and the player in different places of the arcade. One enemy is put where they got lost: it must come back in
# or be gone, and the fight be over once it is dead; not under the player's eyes, nor on top of them. Then some come in by the
# entrances while the player is about behind the counter, and must stay in. Nobody is gone for good while the player looks at them.

const LOST := {"outside, west": Vector3(2.9, 0.65, 35.2), "under the boards": Vector3.ZERO, "hung up behind the range": Vector3(31.7, 0.65, 41.0)}
## Where the player goes, to the next one every four seconds. A zone's own rule for the lost takes that for headway.
const PLACES := {
	"in the middle": [Vector3(20, 0.65, 30), Vector3(18, 0.65, 34)],
	"before the counter": [Vector3(32, 0.65, 27.2), Vector3(29, 0.65, 25)],
	"behind the counter": [Vector3(31, 0.65, 30), Vector3(35.2, 0.65, 32.4), Vector3(28.4, 1.15, 33.9), Vector3(32, 2.65, 38.6)],
	"on the roof": [Vector3(22, 6.2, 32)],
	"on a cabinet": [Vector3(10.25, 2.5, 36.35), Vector3(10.25, 2.5, 36.3)],
	"on the counter": [Vector3(32, 1.65, 28.48), Vector3(34.5, 1.65, 28.48)],
}
const LONGEST := 60.0

var bad := 0
var _clock := 0.0
var _round: Array = []
var _p: Player

func play(args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://strays.json"
	SaveFile.erase()
	seed(5)
	Game.loadout = Loadout.new()
	Game.loadout.give_weapon(&"spanner")
	Game.set_flag(&"heights_seen_sea")
	Game.set_flag(&"heights_seen")
	Game.start_level(&"heights")
	for i in 90:
		await get_tree().physics_frame
	var level := Game.level as Level
	_p = level.player
	while NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, Vector3(20, 0.6, 27)) == Vector3.ZERO:
		await get_tree().process_frame
	_p.invulnerable = true
	if "in" in args or args.is_empty():
		await _stay_in(level)
		await _nobody_gone(level, "on the roof", "skitter*2", 2)
		await _nobody_gone(level, "on a cabinet", "host, skitter*2", 3, 2.0)
		await _nobody_gone(level, "on the counter", "host, skitter*2", 3, 1.4)
	if "eyes" in args or args.is_empty():
		await _not_before_their_eyes(level, "brought back three times", true)
		await _not_before_their_eyes(level, "no entrance suits", false)
	for id: String in ["skitter", "host"]:
		if id in args or args.is_empty():
			for lost: String in LOST:
				for place: String in PLACES.keys().slice(0, 3):
					await _one(level, id, lost, place)
	print("STRAYS %s" % ("all ok" if not bad else "%d WENT WRONG" % bad))

func _physics_process(delta: float) -> void:
	if _round and is_instance_valid(_p):
		var was := int(_clock / 4.0) % _round.size()
		_clock += delta
		var now := int(_clock / 4.0) % _round.size()
		if now != was:
			_stand(_round[now])

func _stand(at: Vector3) -> void:
	_p.place(Transform3D(Basis(), at))
	_p.view.set_facing(randf() * TAU, 0.0)

func _begin(level: Level, place: String, wave: String, many: int) -> EncounterZone:
	var fight: EncounterZone = level.get_node("Play/FightArcade")
	fight.running = false
	# Until the last one's watch over the lost has ended
	for i in 130:
		await get_tree().physics_frame
	_clock = 0.0
	_round = PLACES[place]
	_stand(_round[0])
	fight.waves = PackedStringArray([wave])
	fight.wave = -1
	fight.done = false
	Game.flags.erase(&"heights_arcade_done")
	fight.start()
	await _until(func() -> bool: return fight._alive.size() == many and fight._pending == 0 and not fight._waiting, 12.0)
	return fight

## A host's young as well.
func _end(fight: EncounterZone) -> bool:
	return await _until(func() -> bool:
		for e: Variant in fight._alive.duplicate():
			if is_instance_valid(e) and e.alive:
				e.take_hit(Hit.make(999.0, &"rivet", null, e.global_position, Vector3.UP))
		return fight.done, 8.0)

func _stay_in(level: Level) -> void:
	var fight := await _begin(level, "behind the counter", "host, skitter*2", 3)
	var ground: HeightsGround = level.get_node("Play/FightArcadeGround")
	var out := 0
	var all := 0
	for i in 60 * 60:
		await get_tree().physics_frame
		for e: Variant in fight._alive:
			if is_instance_valid(e) and e.alive:
				all += 1
				out += int(not ground._penned(e.global_position))
	var share := 100.0 * out / maxi(all, 1)
	var over := await _end(fight)
	bad += int(share > 5.0 or not over)
	print("STRAYS %s a minute behind the counter: out of the arcade %.0f %% of the time%s" % ["ok  " if share <= 5.0 and over else "LOST", share, "" if over else ", FIGHT NOT OVER"])

## Where nobody gets to the player, not from the entrances either, it is not they who are lost. Nor where they can, but no way
## leads up to the player's feet: there they are not fetched back over and over either, as long as the player stays above `up`.
func _nobody_gone(level: Level, place: String, wave: String, many: int, up := 0.0) -> void:
	var fight := await _begin(level, place, wave, many)
	var ground: HeightsGround = level.get_node("Play/FightArcadeGround")
	var fetched := func() -> int: return ground._back.values().reduce(func(sum: int, times: int) -> int: return sum + times, 0)
	var before: int = fetched.call()
	var low := 0
	for i in 60 * 60:
		await get_tree().physics_frame
		low += int(_p.global_position.y < up)
	var left := fight._alive.size()
	var times: int = fetched.call() - before
	var over := await _end(fight)
	var ok := left >= many and over and (up == 0.0 or times <= many and low < 60)
	bad += int(not ok)
	print("STRAYS %s a minute %s: %d of %d are still there, fetched back %d times, player down for %.0f s%s" % ["ok  " if ok else "LOST", place, left, many, times, low / 60.0, "" if over else ", FIGHT NOT OVER"])

func _one(level: Level, id: String, lost: String, place: String) -> void:
	var fight := await _begin(level, place, id, 1)
	if lost == "hung up behind the range":
		# From the shelves the player sees it there, and whoever is seen is not lost
		_round = _round.slice(0, 3)
	var ground: HeightsGround = level.get_node("Play/FightArcadeGround")
	var e := fight._alive[0]
	e.global_position = LOST[lost] if LOST[lost] else Vector3(_p.global_position.x, -1.55, _p.global_position.z)
	e.velocity = Vector3.ZERO
	# It takes no step by itself, like the one that stood outside for a hundred seconds
	e.run_speed = 0.0
	e.walk_speed = 0.0
	var note := ""
	var t := 0.0
	while t < LONGEST and is_instance_valid(e) and e.alive and not (note and ground._penned(e.global_position)):
		var before := e.global_position
		var eyes := get_viewport().get_camera_3d()
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if is_instance_valid(e) and e.global_position.distance_to(before) > 2.0:
			var gap := e.global_position.distance_to(_p.global_position)
			note += ", %.0f m from the player" % gap
			if EncounterZone._seen(eyes, before) or EncounterZone._seen(eyes, e.global_position):
				note += " IN PLAIN SIGHT"
			if gap < 4.0:
				note += " ON TOP OF THEM"
	if not is_instance_valid(e):
		note += ", counted as gone"
	var ok := t < LONGEST and not "PLAIN" in note and not "ON TOP" in note
	var over := await _end(fight)
	bad += int(not (ok and over))
	print("STRAYS %s %s %s, player %s: %s%s%s" % ["ok  " if ok and over else "LOST", id, lost, place, "back after %.0f s" % t if t < LONGEST else "STILL THERE after %.0f s" % t, note, "" if over else ", FIGHT NOT OVER"])

## It stands in the range, in plain sight over the counter but where no way leads, and would be gone at once: not while the player looks at it, but as soon as they look away.
func _not_before_their_eyes(level: Level, why: String, entrances: bool) -> void:
	var fight := await _begin(level, "before the counter", "host", 1)
	_round = []
	var ground: HeightsGround = level.get_node("Play/FightArcadeGround")
	var spots := fight.get_children().filter(func(spot: Node) -> bool: return spot is SpawnPoint and spot.enabled)
	for spot: SpawnPoint in spots:
		spot.enabled = entrances
	var e := fight._alive[0]
	e.run_speed = 0.0
	e.walk_speed = 0.0
	e.velocity = Vector3.ZERO
	e.global_position = Vector3(32, 0.65, 33)
	var at := Vector3(32, 0.65, 24)
	# Once only: whoever is placed looks straight ahead for a moment
	_p.place(Transform3D(Basis(), at))
	var seen := 0
	const LOOKS := 600
	for i in LOOKS:
		if not is_instance_valid(e):
			break
		var to := e.global_position + Vector3.UP - _p.eye_position()
		_p.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		if i == 10:
			ground._back[e.get_instance_id()] = HeightsGround.TIMES if entrances else 0
			ground._stray[e] = HeightsGround.STRAY + HeightsGround.SHY + 1.0
		await get_tree().physics_frame
		seen += int(is_instance_valid(e) and EncounterZone._seen(get_viewport().get_camera_3d(), e.global_position))
	var stayed := is_instance_valid(e)
	_p.view.set_facing(_p.view.yaw + PI, 0.0)
	var gone := await _until(func() -> bool: return not is_instance_valid(e), 3.0)
	for spot: SpawnPoint in spots:
		spot.enabled = true
	var over := await _end(fight)
	var ok := stayed and seen > LOOKS * 0.9 and gone and over
	bad += int(not ok)
	print("STRAYS %s %s: %s before the player's eyes (seen in %d of %d frames), %s once they looked away%s" % ["ok  " if ok else "LOST", why, "still there" if stayed else "GONE", seen, LOOKS, "gone" if gone else "STILL THERE", "" if over else ", FIGHT NOT OVER"])

func _until(what: Callable, longest: float) -> bool:
	for i in int(longest * 60.0):
		if what.call():
			return true
		await get_tree().physics_frame
	return what.call()
