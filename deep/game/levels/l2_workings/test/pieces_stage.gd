extends Node

const SCENE := "res://levels/l2_workings/l2_workings.tscn"
## Hidden places that need the hook: [name, hook, where to hold forward to].
const HOOKED := [
	["SecretNight", "HookNight", Vector3(31, 6, 34)],
	["SecretPerch", "HookPerch", Vector3(14.6, 14, 11)],
	["SecretWinch", "HookWinch", Vector3(-1, 28, 3)],
	["SecretSwept", "HookSwept", Vector3(-1, 0.2, -28)],
]

var bad := 0
var level: Level
var player: Player

func play() -> int:
	Settings.volatile = true
	SaveFile.path = "user://pieces_l2.json"
	SaveFile.erase()
	Game.level_id = &"l2_workings"
	await _open()
	_quiet_rooms()
	await _board()
	await _drills()
	await _friends()
	await _hidden()
	print("PIECES %d bad" % bad)
	return bad

func _open() -> void:
	get_tree().change_scene_to_file(SCENE)
	await _frames(90)
	level = Game.level
	player = level.player
	player.invulnerable = true
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		if zone.name != &"FightYard1":
			zone.process_mode = Node.PROCESS_MODE_DISABLED

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _say(ok: bool, what: String) -> void:
	bad += int(not ok)
	print("%s %s" % ["ok  " if ok else "BAD ", what])

func _use(id: String) -> Interactable:
	return level.get_node("Play/" + id) as Interactable

func _quiet_rooms() -> void:
	var door := level.get_node("Play/SwitchyardDoor") as Door
	var fight := level.get_node("Play/FightYard1") as EncounterZone
	fight.started.emit()
	_say(door.sealed, "the Switchyard is sealed during a fight in the yard")
	fight.completed.emit()
	_say(not door.sealed, "and opens after it")
	var tubs := level.get_node("Play/InclineTubs") as Barrier
	_say(tubs._body.collision_layer != 0 and _use("PushTubs").prompt(player).begins_with("Use the Switchyard"), "tubs block the incline and say why")
	Game.set_flag(&"puzzle_switchyard")
	_say(tubs._body.collision_layer == 0 and not (level.find_child("TubLoad", true, false) as Node3D).visible, "the Switchyard clears them")
	var bolt := _use("CulvertBolt")
	bolt.use(player)
	_say(not Game.flag(&"l2_culvert") and bolt.prompt(player) == "Take the Sump fuse first", "the culvert is bolted before the fuse")
	Game.set_flag(&"l2_fuse_sump")
	bolt.use(player)
	_say(bool(Game.flag(&"l2_culvert")) and (level.get_node("Play/CulvertGate") as Barrier)._body.collision_layer == 0, "and opens with it")

func _board() -> void:
	var board := _use("FuseBoardUse")
	Game.set_flag(&"l2_carrying", false)
	_say(board.prompt(player) == "Three fuses missing", "the board says: " + board.prompt(player))
	Game.set_flag(&"l2_fuse_east")
	_say(board.prompt(player).ends_with("Fit the lift fuses"), "carrying: " + board.prompt(player))
	board.use(player)
	await _frames(2)
	_say(board.prompt(player) == "One fuse missing", "two in: " + board.prompt(player))
	Game.set_flag(&"l2_fuse_timber")
	board.use(player)
	_say(bool(Game.flag(&"l2_power")) and not board.can_use(player), "powered, and the prompt goes")

func _drills() -> void:
	for i in [1, 2]:
		var rig := _use("SwitchRig%d" % i)
		var before := rig.verb
		rig.use(player)
		await _frames(2)
		var on := rig.verb
		rig.use(player)
		_say(before == "Start the drill" and on == "Stop the drill" and rig.verb == before, "drill %d: %s, %s, %s" % [i, before, on, rig.verb])

func _friends() -> void:
	var hoist := _use("KettleHoist")
	_say(hoist.prompt(player) == "Out of order", "the hoist: " + hoist.prompt(player))
	Game.set_flag(&"kettle_hoist")
	_say(hoist.ready_to_use(), "and with kettle_hoist: " + hoist.prompt(player))
	for keep: Array in [["KeepWoolUse", "keep_wool", "KeepWool"], ["KeepDominoesUse", "keep_dominoes", "KeepDominoes"]]:
		_use(keep[0]).use(player)
		_say(bool(Game.flag(keep[1])) and not (level.find_child(keep[2], true, false) as Node3D).visible, "%s taken" % keep[0])
	var anselm := level.get_node("Play/Anselm") as Anselm
	_say(anselm._knock.prompt(player).begins_with("Somebody"), "Anselm: " + anselm._knock.prompt(player))
	Game.set_flag(Anselm.QUIET)
	anselm._knock.use(player)
	for i in 60 * 40:
		if anselm._ask.enabled:
			break
		await get_tree().physics_frame
	_say(anselm._ask.enabled and anselm._planks[0].position.y < 0.6, "he takes the boards down: " + anselm._ask.prompt(player))
	var before := level.find_children("*", "Pickup", true, false).size()
	anselm._ask.use(player)
	await _frames(5)
	_say(bool(Game.flag(Anselm.SAVED)) and level.find_children("*", "Pickup", true, false).size() >= before + 4, "he leaves four presents")
	await _frames(120)
	_say(not anselm._figure.visible, "and is gone when nobody looks")
	await _open()
	anselm = level.get_node("Play/Anselm") as Anselm
	await _frames(5)
	_say(not anselm._figure.visible and anselm._planks.is_empty(), "still gone after loading, boards and all")

func _hidden() -> void:
	Game.loadout.give_weapon(&"grapple") if Game.loadout.has_method(&"give_weapon") else Game.loadout.weapons.append(&"grapple")
	var map := level.get_world_3d().navigation_map
	for job: Array in HOOKED:
		var secret := level.get_node("Play/" + job[0]) as Secret
		var hook := level.get_node("Play/" + job[1]) as GrapplePoint
		var stands: Array[Vector3] = []
		for i in 4000:
			var p := NavigationServer3D.map_get_random_point(map, 1, false)
			if p.distance_to(secret.global_position) < 7.0:
				continue
			var eye := p + Vector3.UP * 1.6
			var ray := PhysicsRayQueryParameters3D.create(eye, hook.global_position, Layers.WORLD)
			if eye.distance_to(hook.global_position) > player.arsenal.info(&"grapple").reach or level.get_world_3d().direct_space_state.intersect_ray(ray):
				continue
			stands.append(p)
		stands.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(hook.global_position) < b.distance_to(hook.global_position))
		var made := 0
		var tried := 0
		var from := Vector3.INF
		for i in mini(stands.size(), 12):
			var p := stands[i * stands.size() / mini(stands.size(), 12)]
			tried += 1
			if await _swing(p, hook, job[2], secret):
				made += 1
				from = p
		_say(made > 0, "%s by %s: %d of %d tries from %d places, e.g. %s" % [job[0], job[1], made, tried, stands.size(), from.snapped(Vector3.ONE * 0.1)])

func _swing(from: Vector3, hook: GrapplePoint, to: Vector3, secret: Secret) -> bool:
	secret.found = false
	player.global_position = from + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await _frames(10)
	player.motor.start_hook(hook.global_position)
	Input.action_press(&"move_forward")
	var got := false
	for i in 60 * 6:
		var way := to - player.global_position
		player.view.set_facing(atan2(-way.x, -way.z))
		if player.motor.mode == PlayerMotor.Mode.WALK and i % 12 == 0:
			Input.action_press(&"jump")
		elif i % 12 == 6:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		if secret.found:
			got = true
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	player.motor.stop_hook()
	return got
