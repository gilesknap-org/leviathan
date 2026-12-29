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
	var only := OS.get_cmdline_user_args()
	await _open()
	if not only or "lift" in only:
		await _left_behind()
		await _kept_on_the_floor()
		await _afresh()
		await _stuck_one()
		await _in_the_rock()
		await _tank_shut()
	if not only or "back" in only:
		await _back_up()
		await _back_from_a_save()
		await _afresh()
	if not only or "pieces" in only:
		await _quiet_rooms()
		await _board()
		await _drills()
		await _afresh()
	if not only or "friends" in only:
		await _friends()
		await _afresh()
	if not only or "rooms" in only:
		_own_names()
		_thresholds()
		await _switchyard()
		await _post_two()
		await _afresh()
	if not only or "saves" in only:
		await _load_during_scene()
		await _afresh()
	if not only or "foreman" in only:
		await _foreman_gets_about()
		await _afresh()
	if not only or "words" in only:
		await _advice(false)
		await _afresh()
		await _advice(true)
		await _afresh()
	if not only or "secrets" in only:
		await _hidden()
		await _ways_out()
	print("PIECES %d bad" % bad)
	return bad

## From the beginning, with nothing left over from the last group.
func _afresh() -> void:
	SaveFile.erase()
	Game.checkpoint_id = ""
	Game.level_states.clear()
	Game.flags = {warden_truce = false, revealed = false}
	await _open()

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
	fight.started.emit()
	await _frames(60 * 10)
	var held := door.sealed
	await _frames(60 * 8)
	_say(held and not door.sealed, "or after a quarter of a minute with nobody fighting")
	var tubs := level.get_node("Play/InclineTubs") as Barrier
	_say(tubs._body.collision_layer != 0 and _use("PushTubs").prompt(player).begins_with("Use the Switchyard"), "tubs block the incline and say why")
	var yard := level.get_node("Play/FightYard2") as EncounterZone
	yard.start()
	await _frames(60 * 6)
	var after := yard.remaining()
	Game.set_flag(&"puzzle_switchyard")
	await _frames(60 * 4)
	_say(after > 0 and yard.done and yard.find_children("*", "Enemy", true, false).is_empty() and not door.sealed, "a yard fight still on (%d left) is over once the Switchyard is solved" % after)
	_say(tubs._body.collision_layer == 0 and not (level.find_child("TubLoad", true, false) as Node3D).visible and not (level.get_node("Play/Tub1") as Node3D).visible, "the Switchyard clears them, trucks and all")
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
	_say(hoist.ready_to_use(), "the Kettle has connected the hoist: " + hoist.prompt(player))
	for keep: Array in [["KeepWoolUse", "keep_wool", "KeepWool"], ["KeepDominoesUse", "keep_dominoes", "KeepDominoes"]]:
		_use(keep[0]).use(player)
		_say(bool(Game.flag(keep[1])) and not (level.find_child(keep[2], true, false) as Node3D).visible, "%s taken" % keep[0])
	var anselm := level.get_node("Play/Anselm") as Anselm
	_say(anselm._knock.prompt(player).begins_with("Somebody"), "Anselm: " + anselm._knock.prompt(player))
	Game.set_flag(Anselm.QUIET)
	anselm._knock.use(player)
	var man := anselm._figure
	for i in 60 * 40:
		if man.talk_point.enabled:
			break
		await get_tree().physics_frame
	await _frames(30)         # the last of them is still falling when he can be spoken to
	_say(man.talk_point.enabled and anselm._planks.all(func(p: Node3D) -> bool: return p.position.y < 0.6), "he takes the boards down: " + man.talk_point.prompt(player))
	_say(man.body.playing() == &"work", "he sits and knits: " + man.body.playing())
	_say(not anselm._sign.is_visible_in_tree() or anselm._sign.get_parent_node_3d().position.y < 0.6, "the sign has come down with them")
	_sits(anselm)
	_say((anselm.to_global(anselm.boards) - man.global_position).normalized().dot(-man.global_basis.z) > 0.9, "and faces the way in")
	var front := anselm.to_global(Vector3(0, 0.1, -1.7))
	var turned := anselm.global_transform.basis.rotated(Vector3.UP, PI)
	player.place(Transform3D(turned, front))
	Input.action_press(&"move_forward")
	await _frames(90)
	Input.action_release(&"move_forward")
	var off := Vector2(player.global_position.x - man.global_position.x, player.global_position.z - man.global_position.z).length()
	Input.action_press(&"move_back")
	await _frames(40)
	Input.action_release(&"move_back")
	var back := Vector2(player.global_position.x - man.global_position.x, player.global_position.z - man.global_position.z).length()
	_say(off > 0.5 and off < 1.0 and back > off + 0.5, "one walks into him, not through him, and away again: %.2f m, %.2f m" % [off, back])
	player.place(Transform3D(turned, front))
	await _frames(20)
	var heard := []
	Story.line_started.connect(func(id: StringName) -> void: heard.append(id))
	_say(not anselm._ask.enabled and player.interact.target == man.talk_point, "the first press is to talk to him: %s" % player.interact.target)
	man.talk_point.use(player)
	await _frames(90)
	_say(Chat.busy() and man.body.playing() == &"work" and man.gaze != null and not anselm._ask.enabled, "he looks up and knits on")
	await _said()
	_say(heard == [&"ans_08", &"ans_09"], "he says who he is: %s" % [heard])
	# A save between the two presses
	Game.level_states["l2_workings"] = level.save_state()
	await _open()
	anselm = level.get_node("Play/Anselm") as Anselm
	man = anselm._figure
	player.place(Transform3D(turned, front))
	await _frames(20)
	_say(anselm._planks.is_empty() and not anselm._knock.is_inside_tree() and not anselm._sign.visible, "after loading, his boards are still down")
	_say(anselm._ask.enabled and not man.talk_point.enabled and player.interact.target == anselm._ask, "the second press is to " + anselm._ask.prompt(player))
	var given := []                # as they come: some lie at one's feet and are taken at once
	var count := func(n: Node) -> void:
		if n is Pickup:
			given.append(n.get_instance_id())
	get_tree().node_added.connect(count)
	anselm._ask.use(player)
	await _frames(60)
	_say(given.is_empty(), "his presents wait for his answer")
	await _said()
	_say(bool(Game.flag(Anselm.SAVED)) and given.size() == 4, "he leaves four presents: %d" % given.size())
	get_tree().node_added.disconnect(count)
	_say(man.talk_point.enabled and not anselm._ask.enabled and man.visible and man.body.playing() == &"work", "he finishes his row, and can be talked to")
	man.talk_point.use(player)
	await _frames(30)
	await _said()
	_say(heard == [&"ans_08", &"ans_09", &"ans_11", &"ans_12", &"ans_10"] and not man.talk_point.enabled, "once more: %s" % [heard])
	await _frames(120)
	_say(man.visible, "he stays while somebody is near")
	player.place(Transform3D(anselm.global_transform.basis, anselm.to_global(Vector3(0, 0.1, -9.0))))
	await _frames(120)
	_say(not man.visible and not anselm.in_the_way(), "and is gone when nobody looks, body and all")
	await _open()
	anselm = level.get_node("Play/Anselm") as Anselm
	await _frames(5)
	_say(not anselm._figure.visible and not anselm.in_the_way() and anselm._planks.is_empty() and not anselm._sign.visible, "still gone after loading, boards, sign and all")

## His boots on the ground and his seat on the crate.
func _sits(anselm: Anselm) -> void:
	var man := anselm._figure
	var bones := man.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var y := func(bone: String) -> float: return (bones.global_transform * bones.get_bone_global_pose(bones.find_bone(bone))).origin.y
	var under := func(from: Vector3) -> float:
		var ask := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, Layers.WORLD, [(man.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D).get_rid()])
		return level.get_world_3d().direct_space_state.intersect_ray(ask).position.y
	var seat: float = y.call("hips") - under.call(anselm.to_global(Vector3(0, 1.0, 0.25)))
	var boots: float = man.global_position.y - under.call(anselm.to_global(Vector3(0, 1.0, -0.6)))
	_say(seat > 0.0 and seat < 0.2 and absf(boots) < 0.1, "he sits on his crate: hips %.2f m over it, boots %.2f m over the ground" % [seat, boots])

func _said() -> void:
	for i in 60 * 30:
		await get_tree().physics_frame
		if not Chat.busy():
			break
	await _frames(20)

func _hidden() -> void:
	Game.loadout.give_weapon(&"grapple") if Game.loadout.has_method(&"give_weapon") else Game.loadout.weapons.append(&"grapple")
	var map := level.get_world_3d().navigation_map
	# The paths of a level just loaded take a moment, and until then every random point is the origin
	while NavigationServer3D.map_get_random_point(map, 1, false).is_zero_approx():
		await get_tree().physics_frame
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

## From each hidden place, every hook in sight: does a pull end on a floor somewhere else?
func _ways_out() -> void:
	var map := level.get_world_3d().navigation_map
	var space := level.get_world_3d().direct_space_state
	for job: Array in HOOKED:
		var secret := level.get_node("Play/" + job[0]) as Secret
		var out: Array[String] = []
		for hook: GrapplePoint in get_tree().get_nodes_in_group(&"grapple_point"):
			var from := Vector3.INF
			for x in range(-10, 11):
				for z in range(-10, 11):
					var p := NavigationServer3D.map_get_closest_point(map, (job[2] as Vector3) + Vector3(x, 0, z))
					var eye := p + Vector3.UP * 1.6
					# Still in there, not across the yard
					if absf(p.y - job[2].y) > 1.5 or p.distance_to(NavigationServer3D.map_get_closest_point(map, job[2])) > 11.0 or eye.distance_to(hook.global_position) > player.arsenal.info(&"grapple").reach:
						continue
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, hook.global_position, Layers.WORLD)):
						from = p
			if from != Vector3.INF and await _lands(from, hook, job[2]):
				out.append(String(hook.name))
		_say(not out.is_empty(), "out of %s by %s" % [job[0], out])

func _lands(from: Vector3, hook: GrapplePoint, secret: Vector3) -> bool:
	for to: Vector3 in [Vector3.ZERO, Vector3(-24, 9, -12), Vector3(0, 0, 26)]:
		player.global_position = from + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		await _frames(10)
		player.motor.start_hook(hook.global_position)
		Input.action_press(&"move_forward")
		for i in 60 * 5:
			var way := to - player.global_position
			player.view.set_facing(atan2(-way.x, -way.z))
			await get_tree().physics_frame
			if i > 30 and player.is_on_floor():
				break
		Input.action_release(&"move_forward")
		player.motor.stop_hook()
		await _frames(5)
		if player.is_on_floor() and player.global_position.distance_to(secret) > 9.0:
			return true
	return false

## Presses the lever as a player does: stands on the deck, looks at it, holds the key. Counts the places it can be done from.
func _reach_lever(lift: WorkingsLift, lever: Interactable) -> int:
	var places := 0
	for spot: Vector2 in [Vector2(0, 0), Vector2(1.2, 0.5), Vector2(1.2, 1.6), Vector2(1.4, -0.8), Vector2(0, 1.6)]:
		player.global_position = lift.global_position + Vector3(spot.x * signf(lever.position.x), 0.05, spot.y)
		player.velocity = Vector3.ZERO
		await _frames(15)
		var to := lever.use_point() - player.view.aim_origin()
		player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		await _frames(8)
		places += int(player.interact.target == lever)
	return places

func _still(lift: WorkingsLift) -> void:
	for i in 60 * 30:
		await get_tree().physics_frame
		if not lift.moving:
			break
	await _frames(20)

## Down, up again, called from either end, and nobody taken for fallen who is where the lift is not.
func _back_up() -> void:
	Game.set_flag(&"l2_power")
	var lift := level.get_node("Play/Lift") as WorkingsLift
	var lever := level.get("lever") as Interactable
	var ways := level.get("_ways") as LiftWays
	await _frames(5)
	_say(not ways.up.enabled and not ways.calls[0].enabled and ways.calls[1].enabled, "in the yard only the lift floor may call it")
	await _reach_lever(lift, lever)
	await _press()
	await _still(lift)
	_say(lift.stop == 1 and bool(Game.flag(&"l2_riding")) and not lever.enabled and ways.up.enabled and ways.calls[0].enabled and not ways.calls[1].enabled, "down there Up answers, Down does not")
	_say(await _reach_lever(lift, ways.up) >= 3, "Up can be reached")
	await _press()
	_say(lift.moving and lift.stop == 0, "and starts the lift")
	player.global_position = Vector3(0, -35.9, 5.5)
	await _still(lift)
	_say(lift.stop == 1 and absf(lift.position.y + 36.0) < 0.02, "which comes back for somebody who stepped off")
	await _reach_lever(lift, ways.up)
	await _press()
	await _still(lift)
	await _frames(60)
	_say(lift.stop == 0 and absf(player.global_position.y) < 0.3, "and takes up somebody who stays on, to %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	_say(not Game.flag(&"l2_riding") and Game.objective == "Take the lift down" and lever.enabled and Game.checkpoint_id.ends_with("CheckBridge"), "'%s', saved in the yard: %s" % [Game.objective, Game.checkpoint_id])
	player.global_position = Vector3(0.6, -35.9, 5.5)
	player.invulnerable = false
	var health := player.health
	await _frames(120)
	_say(player.global_position.y < -35.0 and player.health == health, "left on its floor, nobody is taken for fallen: %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	player.global_position = Vector3(2.6, -35.9, 5.0)
	_say(await _look_at(ways.calls[1]), "the call down there can be reached")
	await _press()
	await _still(lift)
	_say(lift.stop == 1 and absf(lift.position.y + 36.0) < 0.02, "and brings it")
	player.global_position = Vector3(0.2, 0.1, 5.6)
	_say(await _look_at(ways.calls[0]) and player.global_position.y > -0.5, "the call in the yard can be reached")
	await _frames(60)
	var stood: Vector3 = level.get("_footing")
	player.global_position = Vector3(8, -9, 4)
	player.velocity = Vector3.DOWN * 8.0
	await _frames(60)
	_say(player.global_position.y > -0.5 and player.health < health, "with the lift below, a fall from the bridge ends at %s, stood at %s" % [player.global_position.snapped(Vector3.ONE * 0.1), stood.snapped(Vector3.ONE * 0.1)])
	player.invulnerable = true
	player.global_position = Vector3(0.2, 0.1, 5.6)
	await _look_at(ways.calls[0])
	await _press()
	await _still(lift)
	_say(lift.stop == 0 and absf(lift.position.y) < 0.02, "and it comes when it is called")

func _look_at(thing: Interactable) -> bool:
	player.velocity = Vector3.ZERO
	await _frames(15)
	var to := thing.use_point() - player.view.aim_origin()
	player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await _frames(8)
	return player.interact.target == thing

## A save made down there before there was a way up; then the fight, and both ways once it is won.
func _back_from_a_save() -> void:
	var lift := level.get_node("Play/Lift") as WorkingsLift
	lift.load_state(1)
	Game.set_flag(&"l2_riding")
	(level.get_node("Play/CheckFloor") as Checkpoint).activate()
	await Game.continue_game()
	await _frames(60)
	level = Game.level
	player = level.player
	player.invulnerable = true
	lift = level.get_node("Play/Lift") as WorkingsLift
	var lever := level.get("lever") as Interactable
	var ways := level.get("_ways") as LiftWays
	var fight := level.get("foreman_fight") as EncounterZone
	_say(lift.stop == 1 and player.global_position.y < -35.0 and ways.up.enabled and not lever.enabled, "a save from the lift floor: Up answers, player at %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	fight.process_mode = Node.PROCESS_MODE_DISABLED
	fight.running = true
	await _frames(3)
	_say(not ways.up.enabled and not ways.calls[0].enabled and not lever.enabled, "during the fight nothing answers")
	fight.running = false
	fight.done = true
	Game.set_flag(&"l2_foreman_dead")
	fight.completed.emit()
	await _frames(3)
	_say(ways.up.enabled and lever.enabled, "after it both do")
	await _reach_lever(lift, ways.up)
	await _press()
	await _still(lift)
	_say(lift.stop == 0 and player.global_position.y > -0.5, "up once more")
	await _reach_lever(lift, lever)
	await _press()
	await _still(lift)
	await _frames(60)
	_say(lift.stop == 1 and lever.enabled and Game.checkpoint_id.ends_with("CheckFloor") and Game.objective != "Find a way further down", "and down, with '%s'" % Game.objective)
	await _reach_lever(lift, lever)
	await _press()
	_say(lift.stop == 2, "and on down")

func _press() -> void:
	Input.action_press(&"interact")
	await _frames(6)
	Input.action_release(&"interact")

func _left_behind() -> void:
	Game.set_flag(&"l2_power")
	var lift := level.get_node("Play/Lift") as WorkingsLift
	var lever := level.get("lever") as Interactable
	_say(await _reach_lever(lift, lever) >= 3, "the lever can be reached in the yard")
	await _press()
	_say(lift.moving and lift.stop == 1, "and starts the lift")
	player.global_position = Vector3(0, 0.2, 9)
	await _frames(300)
	_say(lift.stop == 0 and not lift.moving and absf(lift.position.y) < 0.02 and lever.enabled, "which comes back for somebody who stepped off")
	await _reach_lever(lift, lever)
	await _press()
	for i in 60 * 30:
		if not lift.moving:
			break
		await get_tree().physics_frame
	_say(lift.stop == 1 and not lift.moving and player.global_position.y < -35.0, "and takes down somebody who stays on")
	_say(Game.checkpoint_id.ends_with("CheckFloor"), "saved on arrival: " + Game.checkpoint_id)

## Continue from the save made at the bottom, as after a death to the Foreman.
func _kept_on_the_floor() -> void:
	await Game.retry()
	await _frames(60)
	level = Game.level
	player = level.player
	player.invulnerable = true
	var lift := level.get_node("Play/Lift") as WorkingsLift
	var lever := level.get("lever") as Interactable
	var deck := level.find_child("LiftDeck", true, false) as Node3D
	_say(lift.stop == 1 and absf(lift.global_position.y + 36.0) < 0.01, "loaded with the lift down, player at %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	var under := INF
	for part: MeshInstance3D in deck.find_children("*", "MeshInstance3D", true, false) + ([deck] if deck is MeshInstance3D else []):
		under = minf(under, (part.global_transform * part.get_aabb()).position.y)
	_say(absf(under + 36.32) < 0.03, "its deck is there too: underside at y %.2f, and the body's floor is 0.32 above that" % under)
	var fight := level.get("foreman_fight") as EncounterZone
	fight.process_mode = Node.PROCESS_MODE_DISABLED
	fight.done = true
	fight.completed.emit()
	var places := await _reach_lever(lift, lever)
	_say(places >= 3, "after the Foreman the lever, at %s, answers from %d of 5 places on the deck" % [lever.global_position.snapped(Vector3.ONE * 0.1), places])
	await _press()
	_say(lift.stop == 2, "and sends the lift on down")
	# Straight to where it stops, in the two seconds before the last scene begins
	lift.position.y = WorkingsLift.STOPS[2] + 0.3
	player.global_position = lift.global_position + Vector3(1.0, 0.1, 1.0)
	player.invulnerable = false
	var health := player.health
	await _frames(100)
	_say(not lift.moving and player.global_position.y < -61.5 and is_equal_approx(player.health, health), "and at the bottom, y %.1f, nobody is taken for fallen (health %d of %d)" % [player.global_position.y, player.health, health])
	player.invulnerable = true

func _stuck_one() -> void:
	var skitter := (load("res://enemies/skitter.tscn") as PackedScene).instantiate() as Enemy
	level.add_child(skitter)
	var lift := level.get_node("Play/Lift") as WorkingsLift
	player.global_position = Vector3(0, 0.2, 24)
	await _frames(5)
	for i in 60 * 14:
		skitter.global_position = lift.global_position + Vector3(-1.8, 0.1, -1.2) if i < 60 * 13 else skitter.global_position
		skitter.velocity = Vector3.ZERO
		skitter.told(player.global_position, 0.1)
		await get_tree().physics_frame
		if skitter.global_position.distance_to(lift.global_position) > 2.9:
			break
	_say(skitter.global_position.distance_to(lift.global_position) > 2.5, "a skitter stuck on the lift is put back on firm ground, %s" % skitter.global_position.snapped(Vector3.ONE * 0.1))
	skitter.queue_free()

## A hollow in the wall of the Bore, above the depth that counts as fallen, which lets nobody out who walks or jumps.
func _in_the_rock() -> void:
	player.invulnerable = false
	player.health = 100.0
	player.global_position = Vector3(-4, -9.5, 19.5)
	await _frames(60 * 6)
	_say(player.global_position.y < -9.0 and is_equal_approx(player.health, 100.0), "whoever stands on the ledge in the Bore stays there: %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	player.global_position = Vector3(-9.2, -6.0, 16.7)
	await _frames(60 * 7)
	_say(player.global_position.y > -7.0 and is_equal_approx(player.health, 100.0), "and whoever looks round from the arch over it: %s, health %d" % [player.global_position.snapped(Vector3.ONE * 0.1), player.health])
	player.global_position = Vector3(0, 0.1, 24)
	await _frames(60)
	player.place(Transform3D(Basis.IDENTITY, Vector3(-12.6, -6.4, 14.4)))
	await _frames(50)
	Input.action_press(&"move_forward")
	var held := 0
	for i in 60 * 16:
		if i % 60 == 0:
			player.view.set_facing(TAU * i / 960.0)
			Input.action_press(&"jump")
		elif i % 60 == 10:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		if player.global_position.y > -3.0:
			break
		held += 1
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	await _frames(20)
	_say(held > 60 * 3 and player.global_position.y > -0.5 and player.health < 100.0, "whoever is caught in the rock of its wall is put back up after %.1f s: %s, health %d" % [held / 60.0, player.global_position.snapped(Vector3.ONE * 0.1), player.health])
	player.invulnerable = true
	player.health = 100.0

## Nobody gets past the end of the tank's grating, and whoever is behind it all the same is put out.
func _tank_shut() -> void:
	player.invulnerable = true
	var ins := 0
	for z: float in [84.6, 85.2, 85.8, 86.4, 87.0, 87.6, 88.2, 88.8]:
		for turn: int in [-2, -1, 0, 1, 2]:
			for key: StringName in [&"jump", &"crouch"]:
				player.place(Transform3D(Basis.IDENTITY, Vector3(-2.2, -10.35, z)))
				await _frames(3)
				player.view.set_facing(PI * 0.5 + turn * PI / 12.0)
				Input.action_press(&"move_forward")
				var far := player.global_position.x
				for i in 90:
					if i == 8 or key == &"crouch":
						Input.action_press(key)
					await get_tree().physics_frame
					far = minf(far, player.global_position.x)
				Input.action_release(&"move_forward")
				Input.action_release(key)
				ins += int(far < -4.4)
	_say(ins == 0, "nobody jumps or creeps past the grating into the tank: %d of 80" % ins)
	for at: Vector3 in [Vector3(-7, -10.2, 85), Vector3(-4.2, -10.4, 82), Vector3(-15, -10.0, 84)]:
		player.place(Transform3D(Basis.IDENTITY, at))
		await _frames(60)
		_say(player.global_position.x > -3.0 and player.global_position.y > -11.5, "from %s behind it one is put out: %s" % [at, player.global_position.snapped(Vector3.ONE * 0.1)])

## He is three times as wide as the paths are made for. From where cs_foreman leaves him, and from the middle, to people standing about.
func _foreman_gets_about() -> void:
	var fight := level.get("foreman_fight") as EncounterZone
	level.call("_rouse", fight, true)
	(level.get_node("Play/Lift") as WorkingsLift).load_state(1)
	fight.done = true
	var boss: Boss
	for child in fight.get_children():
		if child is Boss:
			boss = child
	boss.dormant = false
	boss.model.freeze(false)
	var map := level.get_world_3d().navigation_map
	# Before it is made it answers (0, 0, 0) to everything
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, Vector3(-4, -36, -21)).distance_to(Vector3(-4, -36, -21)) < 5.0:
			break
		await get_tree().physics_frame
	var spots: Array[Vector3] = [Vector3(-4, -36, -21), Vector3(4, -36, -21)]
	for phi in range(0, 360, 30):
		spots.append(Vector3(sin(deg_to_rad(phi)), 0, cos(deg_to_rad(phi))) * 14.5 + Vector3.DOWN * 36.0)
	# The first once more at the end: by then he has long been awake
	spots.append(spots[0])
	var trips := [[Vector3(1.55, -36, -13.4), spots], [Vector3(0, -36, 7.5), spots]]
	# From behind a pillar to somebody just past its edge: he used to run into it for ever
	for phi: float in [30.0, 150.0]:
		var behind := Vector3(sin(deg_to_rad(phi)), 0, cos(deg_to_rad(phi))) * 14.2 + Vector3.DOWN * 36.0
		trips.append([NavigationServer3D.map_get_closest_point(map, behind), [spots[2 + int(phi / 30.0) - 1]]])
	for trip: Array in trips:
		var from: Vector3 = trip[0]
		var places: Array = trip[1]
		var late: Array[String] = []
		for spot: Vector3 in places:
			var there := NavigationServer3D.map_get_closest_point(map, spot)
			boss.health = boss.max_health
			boss.global_position = from + Vector3.UP * 0.05
			boss.velocity = Vector3.ZERO
			boss._over = Vector3.INF
			boss.agent.target_position = there
			player.global_position = there + Vector3.UP * 0.1
			player.velocity = Vector3.ZERO
			boss.told(there, 0.0)
			var near := false
			for i in 60 * 30:
				await get_tree().physics_frame
				player.global_position = there + Vector3.UP * 0.1
				if Vector2(boss.global_position.x - there.x, boss.global_position.z - there.z).length() < 4.8:
					near = true
					break
			if not near:
				late.append("%s stopped at %s, %s, looking for %s" % [there.snapped(Vector3.ONE * 0.1), boss.global_position.snapped(Vector3.ONE * 0.1), Enemy.State.keys()[boss.state], boss.senses.last_known.snapped(Vector3.ONE * 0.1)])
		_say(late.is_empty(), "from %s he gets to %d of %d places%s" % [from.snapped(Vector3.ONE * 0.1), places.size() - late.size(), places.size(), "" if late.is_empty() else ": " + "; ".join(late)])

## The level looks its own pieces up by name: each name must belong to one node, and that not in a puzzle.
func _own_names() -> void:
	var names: Array[String] = ["LiftDeck", "Bit1", "Bit2", "Fitted0", "Fitted1", "Fitted2", "TubLoad", "CulvertBars", "KeepWool", "KeepDominoes", "AnselmStandIn", "SkipNorth", "SkipSouth"]
	var wrong: Array[String] = []
	for id in names:
		var found := level.find_children(id, "", true, false)
		if found.size() != 1 or _in_a_puzzle(found[0]):
			wrong.append("%s: %s" % [id, found.map(func(n: Node) -> String: return String(level.get_path_to(n)))])
	for n: Node in level.find_children("Solid_*", "MeshInstance3D", true, false):
		if _in_a_puzzle(n):
			wrong.append(String(level.get_path_to(n)))
	_say(wrong.is_empty(), "every name the level looks up is its own %s" % [wrong if wrong else ""])

func _in_a_puzzle(n: Node) -> bool:
	while n:
		if n is QuietPuzzle:
			return true
		n = n.get_parent()
	return false

## On foot, with the forward key, from point to point. Returns where it came to a stop, or INF.
func _walk(points: Array) -> Vector3:
	Input.action_press(&"move_forward")
	var stopped := Vector3.INF
	for to: Vector3 in points:
		var near := false
		for i in 60 * 12:
			var way := to - player.global_position
			if Vector2(way.x, way.z).length() < 0.35:
				near = absf(way.y) < 1.2
				break
			player.view.set_facing(atan2(-way.x, -way.z))
			await get_tree().physics_frame
		if not near:
			stopped = player.global_position.snapped(Vector3.ONE * 0.1)
			break
	Input.action_release(&"move_forward")
	await _frames(10)
	return stopped

func _stand(at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await _frames(20)

func _solve(id: String) -> void:
	var room := level.get_node("Play/Puzzle_" + id) as PuzzleRoom
	_say(room.built(), "%s: the real room is there" % id)
	var puzzle := room.get_child(0) as QuietPuzzle
	_say(puzzle.occupied(), "%s: it knows somebody is in" % id)
	puzzle.solve()
	for i in 60 * 240:
		if puzzle.is_solved and not puzzle.helping:
			break
		await get_tree().physics_frame
	_say(puzzle.is_solved and bool(Game.flag("puzzle_" + id)), "%s: solved by its own moves" % id)
	await _frames(60 * 6)

func _switchyard() -> void:
	var outside: Array = [Vector3(31, 0, 42), Vector3(35.5, 0, 46), Vector3(38.2, 0, 47)]
	await _stand(Vector3(24.5, 0, 38.5))
	var stopped := await _walk(outside)
	_say(stopped == Vector3.INF, "on foot from the yard to the Switchyard door %s" % (stopped if stopped != Vector3.INF else ""))
	var door := level.get_node("Play/SwitchyardDoor") as Door
	player.view.set_facing(-PI * 0.5)
	await _frames(10)
	_say(is_instance_valid(player.interact.target) and player.interact.target.get_parent() == door, "the door answers")
	await _press()
	await _frames(60)
	_say(door.is_open, "and opens")
	var inside: Array = [Vector3(40.6, 0, 47), Vector3(42.9, 0.6, 47), Vector3(40.6, 0, 47), Vector3(40.7, 0, 42.6), Vector3(45.4, 0, 42.6), Vector3(40.7, 0, 42.6), Vector3(40.6, 0, 47), Vector3(42.9, 0.6, 47)]
	stopped = await _walk(inside)
	_say(stopped == Vector3.INF, "in, up to the levers, down and round the side %s" % (stopped if stopped != Vector3.INF else ""))
	await _solve("switchyard")
	outside.reverse()
	stopped = await _walk([Vector3(40.6, 0, 47)] + outside + [Vector3(24.5, 0, 38.5)])
	_say(stopped == Vector3.INF, "and out again %s" % (stopped if stopped != Vector3.INF else ""))
	await _stand(Vector3(15.9, 0, 36.8))
	stopped = await _walk([Vector3(17.0, -1.2, 45), Vector3(18.8, -5, 54), Vector3(20, -8.6, 63), Vector3(20, -8.8, 68)])
	_say(stopped == Vector3.INF, "and down the incline, through where the trucks stood %s" % (stopped if stopped != Vector3.INF else ""))

func _post_two() -> void:
	var way: Array = [Vector3(-1.6, 0.2, -33), Vector3(-1, 0.2, -36.6), Vector3(-1, 0.2, -38.9), Vector3(-1, 0.2, -40.0)]
	await _stand(Vector3(0.9, 0.2, -29.5))
	var stopped := await _walk(way)
	_say(stopped == Vector3.INF, "on foot into the second post %s" % (stopped if stopped != Vector3.INF else ""))
	await _solve("post_2")
	way.reverse()
	stopped = await _walk(way + [Vector3(0.9, 0.2, -29.5)])
	_say(stopped == Vector3.INF, "and out again %s" % (stopped if stopped != Vector3.INF else ""))

## Loading a save while the Pump Four scene plays: the scene is cut short, and must not save on its way out.
func _load_during_scene() -> void:
	var lift := level.get_node("Play/Lift") as WorkingsLift
	Game.set_flag(&"l2_pump_seen", false)
	level.call("_pump_scene")
	await _frames(60)
	_say(Story.in_cutscene, "the Pump Four scene is playing")
	lift.load_state(1)
	(level.get_node("Play/CheckFloor") as Checkpoint).activate()
	await Game.continue_game()
	await _frames(60)
	level = Game.level
	player = level.player
	player.invulnerable = true
	_say(Game.checkpoint_id == "Play/CheckFloor" and SaveFile.read().checkpoint == "Play/CheckFloor", "loading CheckFloor during it stays at %s, saved as %s" % [Game.checkpoint_id, SaveFile.read().checkpoint])
	_say(bool(Game.flag(&"l2_pump_seen")) and not (level.get_node("Play/CheckPump") as Checkpoint).used and player.global_position.y < -35.0, "the pump hall is as it was then, the player at %s" % player.global_position.snapped(Vector3.ONE * 0.1))

## What Tully says about who waits below, with a voice: to the end on the way down, and not again after loading down there.
func _advice(grapple: bool) -> void:
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"] + (["grapple"] if grapple else [])})
	var heard := []
	var note := func(id: StringName) -> void: heard.append([id, Story._voice.playing, (level.get_node("Play/Lift") as WorkingsLift).moving])
	Story.line_started.connect(note)
	var lift := level.get_node("Play/Lift") as WorkingsLift
	player.global_position = lift.global_position + Vector3(0, 0.4, 1.0)
	await _frames(30)
	lift.go(1)
	var late := false
	while lift.moving:
		await _frames(1)
		late = Story._speaking
	await _frames(60 * 5)
	_say(Game.checkpoint_id == "Play/CheckFloor", "down, and kept there: %s" % Game.checkpoint_id)
	await Game.continue_game()
	level = Game.level
	player = level.player
	player.invulnerable = true
	await _frames(60 * 40)
	Story.line_started.disconnect(note)
	var want := &"d2_boss" if grapple else &"d2_boss_bare"
	var mine := heard.filter(func(h: Array) -> bool: return String(h[0]).begins_with("d2_boss"))
	_say(mine.size() == 1 and mine[0][0] == want and mine[0][1] and mine[0][2] and not late, "%s the grapple Tully says %s once, on the ride, and has ended when the lift stops: %s" % ["with" if grapple else "without", mine, not late])

## A gap or a lip in front of a room's door is stepped over by bots and tripped on by people.
func _thresholds() -> void:
	var space := level.get_world_3d().direct_space_state
	for room: PuzzleRoom in level.find_children("*", "PuzzleRoom", true, false):
		for x: float in [-0.6, 0.0, 0.6]:
			var off := ""
			var last := NAN
			for i in 24:
				var at := room.to_global(Vector3(x, 0.5, 1.2 - i * 0.1))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.5, Layers.WORLD))
				var y: float = hit.position.y - room.global_position.y if hit else -1.0
				if y < -0.05 or absf(y - last) > 0.08 or (i > 2 and y > 0.05):		# the rock may slope down to the sill, no more
					off += " %.1f m out: %.2f" % [1.2 - i * 0.1, y]
				last = y
			_say(off == "", "%s: no dip or step through the door at %+.1f%s" % [room.id, x, off])
