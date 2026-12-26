extends Node
# With two in a level its enemies are sent after whoever is nearest, not always after the host, and the Engine's raft comes back for
# either. With one everything is as it was. The other one is a stand-in who does nothing but be there.

var bad: Array[String] = []
var place: Level
var other: CoopPartner

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open(path: String, flags := {}, checkpoint := "none") -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.flags.merge(flags, true)
	Game.checkpoint_id = checkpoint
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner"], loaded = {}, reserve = {}})
	Game.reached = ["x"]
	place = load(path).instantiate()
	add_child(place)
	await ticks(4)
	Story.stop()
	place.player.invulnerable = true
	place.set_physics_process(false)
	place.player.set_physics_process(false)

func close() -> void:
	Story.stop()
	Coop.people.partner = null
	other = null
	place.queue_free()
	await ticks(2)
	Game.boss = null
	Game.reached = []
	Game.level_states = {}
	Game.checkpoint_id = ""
	Game.objective = ""
	Game.flags = {warden_truce = false, revealed = false}

## The host here and the other one there; INF for nobody.
func stand(here: Vector3, there: Vector3) -> void:
	place.player.global_position = here
	if not other and there != Vector3.INF:
		other = CoopPartner.new()
		place.add_child(other)
		other.process_mode = Node.PROCESS_MODE_DISABLED
	if other:
		other.global_position = there
	Coop.people.partner = other

func run() -> Array[String]:
	await _strays()
	await _siege()
	await _parade()
	await _raft()
	return bad

func _fight(at: Vector3) -> Enemy:
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	var e: Enemy = load("res://enemies/host.tscn").instantiate()
	e.process_mode = Node.PROCESS_MODE_DISABLED
	fight.add_child(e)
	place.add_child(fight)
	fight.start()
	e.global_position = at
	return e

func _strays() -> void:
	await open("res://levels/topside/topside.tscn")
	var here := Vector3(0, 300, 0)
	var there := Vector3(200, 300, 0)
	for two: bool in [false, true]:
		stand(here, there if two else Vector3.INF)
		check(Coop.nearest(there) == (other if two else place.player), "nearest, with %d" % (2 if two else 1))
		check(Coop.nearest(here) == place.player, "nearest to the host, with %d" % (2 if two else 1))
		var e := _fight(Vector3(160, 300, 0))
		for i in 6:
			place._lost_wait = 0.0
			place._mind_the_lost(0.1)
		check(e.senses.last_known.distance_to(there if two else here) < 1.0, "with %d in Topside a stray is sent to %s" % [2 if two else 1, e.senses.last_known])
		e.get_parent().queue_free()
		await ticks(1)
	other.alive = false
	check(Coop.nearest(there) == place.player, "sent after one who is down")
	await close()

func _siege() -> void:
	await open("res://levels/l4_fever/l4_fever.tscn")
	var zone: EncounterZone = place.find_child("Hold", true, false)
	zone.set_physics_process(false)
	zone.running = true
	var here := zone.global_position + Vector3(-15, 0, 0)
	var there := zone.global_position + Vector3(15, 0, 0)
	for two: bool in [false, true]:
		stand(here, there if two else Vector3.INF)
		var e: Enemy = load("res://enemies/host.tscn").instantiate()
		e.process_mode = Node.PROCESS_MODE_DISABLED
		zone.add_child(e)
		if not e in zone._alive:
			zone._adopt(e)
		e.global_position = there + Vector3(2, 0, 0)
		place._siege_wait = 0.0
		place._siege()
		await get_tree().create_timer(1.2).timeout
		check(e.senses.last_known.distance_to(there if two else here) < 1.0, "with %d in the Fever's siege one is sent to %s, not %s" % [2 if two else 1, e.senses.last_known, there if two else here])
		zone._alive.erase(e)
		e.free()
	zone.running = false
	await close()

func _parade() -> void:
	for two: bool in [false, true]:
		await open("res://levels/heights/heights.tscn")
		var parade: Node3D = place.find_children("*", "HeightsParade", true, false)[0]
		var here: Vector3 = parade.down + Vector3(-14, 0, 0)
		var there: Vector3 = parade.down + Vector3(8, 0, 0)
		stand(here, there if two else Vector3.INF)
		var told := {at = Vector3.INF}
		parade.haldie.alerted.connect(func(e: Enemy) -> void: told.at = e.senses.last_known)
		parade._at = parade._curve.get_baked_length()
		parade.start()
		for i in 60 * 8:
			if told.at != Vector3.INF:
				break
			await ticks(1)
		check(told.at.distance_to(there if two else here) < 1.5, "with %d at the parade Haldie goes for %s, not %s" % [2 if two else 1, told.at, there if two else here])
		await close()

func _raft() -> void:
	await open("res://levels/l5_engine/l5_engine.tscn", {l5_seen = true, l5_brood_dead = true, l5_answered = true}, "Play/HallOut")
	place.get(&"escape").set_physics_process(false)
	var slab: EngineRaft = place.find_child("Slab", true, false)
	slab.set_physics_process(false)
	var up := slab._from + slab.travel
	var on := up + Vector3.UP * 0.2
	var beside := up + Vector3(9, 0.2, 0)
	var below := slab._from + Vector3(6, 0.2, 0)
	# Who is where, and whether it ought to come down
	for one: Array in [[below, Vector3.INF, true, "the only one below"], [on, Vector3.INF, false, "the only one on it"], [beside, Vector3.INF, false, "the only one up beside it"],
			[beside, below, true, "the guest below, the host gone on"], [below, beside, true, "the host below, the guest gone on"],
			[on, below, false, "the host still on it, the guest below"], [below, on, false, "the guest still on it, the host below"], [beside, beside, false, "both up"]]:
		if one[1] == Vector3.INF:
			Coop.people.partner = null
		slab.moving = false
		slab.at_end = true
		slab._t = 1.0
		slab.position = up
		slab.force_update_transform()
		stand(one[0], one[1])
		slab._physics_process(0.016)
		check(slab.moving == one[2], "the raft %s: %s" % ["comes down" if slab.moving else "stays up", one[3]])
	if is_instance_valid(slab._sound):
		slab._sound.queue_free()
	await close()
