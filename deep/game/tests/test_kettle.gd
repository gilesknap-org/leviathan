extends Node
# The Kettle on the real scene, first visit here and the others in test_kettle_later.gd: arrivals, who is there, talk, meals, games, keepsakes,
# and the way on. Skips itself when the scene has not been built.

const SCENE := &"kettle"
var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func settle() -> void:
	for i in 900:
		await get_tree().process_frame
		if not Game._busy:
			break
	# The scene at the door is watched for a moment, then skipped the way a player would, by holding the button.
	if Story.in_cutscene:
		await wait(0.5)
		hold(&"interact", true)
		for i in 60:
			await wait(0.05)
			if not Story.in_cutscene:
				break
		hold(&"interact", false)
	for i in 300:
		await get_tree().process_frame
		var level := Game.level as Kettle
		if not level or level.settled:
			break
	await wait(0.4)

func kettle() -> Kettle:
	return Game.level as Kettle

## Through the event queue, as from a keyboard, so that every frame sees it.
func hold(action: StringName, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	e.strength = 1.0 if on else 0.0
	Input.parse_input_event(e)

func press(action: StringName, held := 0.08) -> void:
	hold(action, true)
	await wait(held)
	hold(action, false)
	await wait(0.05)

## Walk from place to place with the forward key. Says where it got stuck.
func walk(k: Kettle, where: String, places: Array[Vector2]) -> void:
	hold(&"move_forward", true)
	for to in places:
		var best := 1e9
		var patience := 1.5
		while patience > 0.0:
			var gap := to - Vector2(k.player.global_position.x, k.player.global_position.z)
			if gap.length() < 0.3:
				break
			if gap.length() < best - 0.05:
				best = gap.length()
				patience = 1.5
			patience -= 1.0 / Engine.physics_ticks_per_second
			k.player.view.set_facing(atan2(-gap.x, -gap.y))
			await get_tree().physics_frame
		if patience <= 0.0:
			check(false, "%s: stuck at %s on the way to %s" % [where, k.player.global_position.snapped(Vector3.ONE * 0.01), to])
			break
	hold(&"move_forward", false)
	await wait(0.2)

## Turned that way, the player is offered this.
func faces(k: Kettle, yaw: float, what: String) -> void:
	k.player.view.set_facing(deg_to_rad(yaw))
	await wait(0.4)
	var target := k.player.interact.target
	check(target != null and target.name == what, "%s is not offered from %s, but %s" % [what, k.player.global_position.snapped(Vector3.ONE * 0.1), target])

func here(who: StringName) -> bool:
	var s := People.find(get_tree(), who)
	return s != null and s.is_visible_in_tree()

## Talk until there is nothing left, hurrying every line along. Returns how many conversations there were.
func talk_out(who: StringName, section := &"") -> int:
	var s := People.find(get_tree(), who)
	var had := 0
	while s.left_to_say() > 0 and had < 20:
		# Kit has a desk in front.
		kettle().player.global_position = s.global_position + (Vector3(-1.2, 0, 0) if who == &"kit" else -s.global_basis.z * 1.3)
		s.talk(kettle().player)
		if not Chat.busy():
			break
		for i in 200:
			if not Chat.busy():
				break
			Chat.current.next()
			await wait(0.06)
		had += 1
	return had

func run() -> Array[String]:
	if not Game.has_level(SCENE):
		print("     (kettle.tscn is not built; skipped)")
		return bad
	var old := SaveFile.path
	SaveFile.path = "user://%s.json" % (get_script() as Script).resource_path.get_file().get_basename()
	SaveFile.erase()
	await visits()
	SaveFile.erase()
	SaveFile.path = old
	Game.looking = {}
	Game.step = 0
	Game.flags = {warden_truce = false, revealed = false}
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	return bad

## The other two are in test_kettle_later.gd, so that both can run at once.
func visits() -> void:
	rules()
	await first_visit()

func enter(step: int) -> void:
	Game.start_level(SCENE, step)
	await settle()

func first_visit() -> void:
	Game.new_game(Tuning.STANDARD)
	await settle()
	Game.loadout.give_weapon(&"rivet_gun")
	await enter(1)
	var k := kettle()
	check(k != null and k.visit == 1, "the first visit is not the first")
	if not k:
		return
	check(Game.checkpoint_id != "" and SaveFile.read().level == "kettle", "not saved on arrival")
	check(Game.objective != "", "nothing to do on the first visit")
	check(k.find_child("Charts", true, false) != null, "Kit's charts are not on Kit's desk")
	check(here(&"olwen") and here(&"kit") and here(&"lamb"), "Olwen, Kit and Lamb should be there")
	check(not here(&"dobbs") and not here(&"anselm"), "people who were never found are there")
	check(k.player.global_position.y > -0.5 and k.player.global_position.z < 10.0, "the player was not let in, at %s" % k.player.global_position)
	await walk(k, "hall and kitchen", [Vector2(1.5, 7.7), Vector2(1.2, 1.4), Vector2(3.6, 1.0), Vector2(6.4, 0.9), Vector2(6.3, -0.9), Vector2(5.6, -1.9), Vector2(2.4, -2.3), Vector2(5.6, -1.9), Vector2(6.3, -0.9), Vector2(6.4, 0.9)])
	await walk(k, "snug and staff corridor", [Vector2(8.35, 1.4), Vector2(8.35, 3.3), Vector2(7.7, 4.0), Vector2(7.7, 5.0), Vector2(10.6, 5.0), Vector2(11.2, 2.2), Vector2(12.4, 1.5), Vector2(11.2, 2.2), Vector2(11.4, 7.3), Vector2(10.8, 4.0), Vector2(10.8, 0.6), Vector2(10.8, -7.0)])
	await walk(k, "back down to the bunks", [Vector2(10.8, 0.6), Vector2(10.6, 5.0), Vector2(7.7, 5.0), Vector2(7.7, 7.0), Vector2(1.4, 7.3), Vector2(0.6, 6.7), Vector2(-6.0, 6.7)])
	await faces(k, 90.0, "ToCableCar")
	check(k.player.interact.target.prompt(k.player) == KettleSlot.SHUT, "the shut cable car says '%s'" % k.player.interact.target.prompt(k.player))
	await faces(k, 40.0, "TokenSlot")
	check(k.player.interact.target.prompt(k.player) == KettleSlot.SHUT and not k.player.interact.target.ready_to_use(), "the slot takes tokens before anybody can have any")
	check(not (k.find_child("CableCar", true, false) as HeightsCableCar).open, "the cable car is open on the first visit")
	# Whoever stays a minute hears it, without speaking to anybody
	for i in 70:
		if Game.flag(&"overheard_k1"):
			break
		await wait(0.5)
	check(int(Game.flag(&"overheard_k1")) >= 1, "Kit and Mr Lamb never spoke of the tokens")
	check(k.find_children("Note*", "PaperNote", true, false).any(func(n: PaperNote) -> bool: return n.size.x < 0.11), "the notes lost their sizes")
	# Up and down the steps, at the middle and by both posts.
	await walk(k, "steps", [Vector2(0.6, 6.7), Vector2(1.4, 7.3), Vector2(7.6, 7.0), Vector2(7.6, 5.0), Vector2(9.8, 5.0), Vector2(7.6, 5.0), Vector2(7.6, 5.5), Vector2(9.8, 5.5), Vector2(9.8, 4.5), Vector2(7.6, 4.5), Vector2(9.8, 4.5), Vector2(7.6, 4.5), Vector2(7.6, 7.0), Vector2(1.4, 7.3)])
	await door_frame(k, true)
	var before: int = Game.stats.shots
	await press(&"fire", 0.2)
	check(Game.stats.shots == before, "a weapon went off in the Kettle")
	for who: StringName in [&"olwen", &"kit", &"lamb"]:
		var lines := People.conversations(who, &"k1").size()
		var had := await talk_out(who)
		check(lines > 0 and had == lines, "%s said %d of %d" % [who, had, lines])
		People.find(get_tree(), who).talk(k.player)
		check(not Chat.busy(), "%s goes on after having nothing more to say" % who)
	check(not (k.find_child("Darts", true, false) as Interactable).ready_to_use(), "darts without darts")
	Game.set_flag(&"keep_darts")
	Game.set_flag(&"keep_dominoes")
	Game.set_flag(&"keep_record")
	check(k.jukebox.complete(), "the record did not reach the jukebox")
	await played(k)
	await darts(k)
	await dominoes(k)
	# One meal, and only one
	var soup := k.find_child("Soup", true, false) as Meal
	soup.use(k.player)
	await wait(1.4)
	check(Meals.eaten() == &"soup" and not soup.visible and not (k.find_child("Tea", true, false) as Node3D).visible, "the meals are not one choice")
	check(k.next_way in ["up", "down"], "no way on")
	# Saved elsewhere in the room, and back there.
	var stop := k.find_child("StopStaff", true, false) as Checkpoint
	stop.activate()
	Game.continue_game()
	await settle()
	k = kettle()
	check(k.player.global_position.distance_to((k.find_child("StopStaff", true, false) as Checkpoint).spawn_transform().origin) < 1.5, "a save by the staff door leads back to %s" % k.player.global_position)
	check(String(Game.checkpoint_id).ends_with("StopStaff"), "loading moved the save to %s" % Game.checkpoint_id)
	Game.level_paths = {&"heights": "res://tests/example_level.tscn"}
	k.finish()
	await settle()
	check(Game.level is Level and not Game.level is Kettle, "leaving leads nowhere")
	check((Game.level as Level).player.health > 105.0, "the soup did nothing, health %s" % (Game.level as Level).player.health)
	# Something else after it, at the next visit: the soup is over with its level. Twice soup is not twice as much
	for meal: Array in [[&"tea", 100.0], [&"soup", 110.0], [&"soup", 110.0]]:
		Meals.eat(meal[0], (Game.level as Level).player)
		Game.enter_level(&"heights")
		await settle()
		check(is_equal_approx((Game.level as Level).player.health, meal[1]), "after %s one has %s health" % [meal[0], (Game.level as Level).player.health])
	Game.level_paths = {}

## What two people noticed when they played it.
func played(k: Kettle) -> void:
	# The record turns about its own middle and does not tumble
	k.jukebox.select(0, false)
	await wait(0.2)
	var disc := k.jukebox._disc
	var was := disc.basis
	var off := 0.0
	for i in 40:
		await get_tree().process_frame
		off = maxf(off, was.y.angle_to(disc.basis.y))
	check(off < 0.01 and was.x.angle_to(disc.basis.x) > 0.05, "the record tumbles by %.0f degrees" % rad_to_deg(off))
	k.jukebox.select(-1, false)
	# From close up nothing that hides what is behind it lies across the round window
	for eye: Vector3 in [Vector3(10.3, 2.45, 6.35), Vector3(12.6, 2.45, 6.4), Vector3(13.35, 2.45, 6.4), Vector3(13.35, 2.45, 5.8), Vector3(13.35, 2.29, 7.0)]:
		for high: float in [3.0, 2.0, 1.2]:
			var at := Vector3(k.pale.global_position.x, high, k.pale.global_position.z)
			check(not _hidden(k, eye, at), "from %s one cannot see what passes the window at %s" % [eye, at])
	# Nobody has a lamp in the face: Marlow is 1.98 m tall
	var space := k.get_world_3d().direct_space_state
	for lamp: Pendant in k.find_children("*", "Pendant", true, false):
		var least := INF
		for i in 9:
			var spot := lamp.global_position + (Vector3.FORWARD.rotated(Vector3.UP, i * PI / 4.0) * 0.45 if i < 8 else Vector3.ZERO)
			var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 3.0, Layers.WORLD))
			if not under or minf(absf(under.position.y), absf(under.position.y - 0.6)) > 0.03:
				continue
			var body := PhysicsShapeQueryParameters3D.new()
			body.shape = CapsuleShape3D.new()
			body.shape.radius = PlayerMotor.RADIUS
			body.shape.height = PlayerMotor.STAND_HEIGHT
			body.collision_mask = Layers.WORLD
			body.transform.origin = under.position + Vector3.UP * (PlayerMotor.STAND_HEIGHT * 0.5 + 0.05)
			if space.intersect_shape(body, 1).is_empty():
				least = minf(least, lamp.global_position.y - under.position.y)
		check(least > 2.08, "a lamp hangs %.2f m over the floor at %s" % [least, lamp.global_position])

func _hidden(k: Kettle, from: Vector3, to: Vector3) -> bool:
	for o: OccluderInstance3D in k.find_children("*", "OccluderInstance3D", true, false):
		var points := o.occluder.get_vertices()
		var corners := o.occluder.get_indices()
		var a := o.to_local(from)
		var b := o.to_local(to)
		for i in range(0, corners.size(), 3):
			if Geometry3D.segment_intersects_triangle(a, b, points[corners[i]], points[corners[i + 1]], points[corners[i + 2]]) != null:
				return true
	return false

## Up to the marks, against the frame, and measured; the first time also walking off halfway.
func door_frame(k: Kettle, walk_off := false) -> void:
	var door := k.find_child("Measure", true, false) as MeasureDoor
	var lamb := People.find(get_tree(), &"lamb")
	var stage := String(People.stage())
	check(door != null and lamb != null, "nothing to be measured against, or by")
	if not door or not lamb:
		return
	k.player.place(Transform3D(Basis(Vector3.UP, PI * 0.5), door.to_global(Vector3(0, 0, -1.3))))
	await wait(0.4)
	check(k.player.interact.target == door, "the door frame cannot be reached: %s" % k.player.interact.target)
	if walk_off:
		await press(&"interact")
		await wait(1.6)
		check(TableGame.current == door and Chat.busy() and lamb.strolling, "nobody comes to measure")
		check(k.player.global_position.distance_to(door.global_position) < 0.6, "the player does not stand against the frame")
		await press(&"interact")
		await wait(0.8)
		check(k.player.controlled and not Chat.busy() and not Game.flag("measured_" + stage), "stepping away does not count as leaving")
		# Down to the dominoes and up again before he is back
		var table := k.find_children("*", "DominoTable", true, false)[0] as DominoTable
		table._use(k.player)
		await wait(0.3)
		check(TableGame.current == table and lamb.strolling and lamb.pastime == "listen", "no dominoes while he is on his way")
		table.leave(true)
		k.player.place(Transform3D(Basis(Vector3.UP, PI * 0.5), door.to_global(Vector3(0, 0, -1.3))))
		for i in 80:
			if not lamb.strolling:
				break
			await wait(0.1)
		check(lamb.position.distance_to(lamb.home) < 0.2, "Mr Lamb did not go back to work")
		check(lamb.pastime == "work", "Mr Lamb does not stamp any more")
	door.use(k.player)
	# On the first visit hurried from the start: Tully has the longest way then
	await wait(0.5 if stage == "k1" else 5.0)
	check(stage == "k1" or not lamb.strolling and lamb.global_position.distance_to(door.global_position) < 2.2, "Mr Lamb is still %.1f m away" % lamb.global_position.distance_to(door.global_position))
	var tully := People.find(get_tree(), &"tully")
	var foot := false
	for i in 200:
		foot = foot or tully != null and not tully.strolling and tully.body._player.current_animation == "more/foot"
		if TableGame.current != door:
			break
		await press(&"fire", 0.04)
		await wait(0.04)
	await wait(0.8)
	check(bool(Game.flag("measured_" + stage)) and bool(Game.flag(&"measured_marlow")), "measured, and nothing written down")
	check(foot or stage != "k1", "hurried along, Tully does not show his foot")
	check("marlow" in Game.measured_so_far() and "lamb" in Game.measured_so_far(), "the register is still shut")
	check(("dobbs" in Game.measured_so_far()) == People.saved(&"dobbs"), "Mr Dobbs is in the register at the wrong time")
	check(k.find_children("PencilLine*", "", true, false).size() > 6, "no pencil marks on the frame")
	check(not door.can_use(k.player) and k.player.controlled, "measured twice in one visit")

func darts(k: Kettle) -> void:
	var game := k.find_child("Darts", true, false) as Darts
	k.player.global_position = game.global_position + Vector3(0, -1.7, -2.3)
	game.use(k.player)
	await wait(0.8)
	check(TableGame.playing(), "darts did not start")
	for i in 3:
		game.aim = Vector2(0, 0.103)
		hold(&"fire", true)
		await wait(0.9)
		hold(&"fire", false)
		await wait(0.5)
	check(game.thrown.size() == 3 or Scores.best(&"darts") >= 0, "three darts were not thrown: %s" % [game.thrown])
	check(Scores.best(&"darts") > 0, "steady darts at the treble scored nothing")
	await press(&"interact")
	await wait(0.8)
	check(not TableGame.playing() and k.player.controlled, "leaving the darts did not give the controls back")

func dominoes(k: Kettle) -> void:
	var game := k.find_child("Dominoes", true, false) as DominoTable
	k.player.global_position = game.global_position + Vector3(0, -0.7, -0.9)
	game.use(k.player)
	await wait(0.8)
	check(TableGame.playing() and game.rules.hands[0].size() >= 6, "dominoes did not start")
	var laid := 0
	for i in 60:
		if game.rules.winner >= 0 or laid >= 3:
			break
		if game.rules.turn == 0 and game._ends_to_choose.is_empty() and game.rules.can_play(0):
			game._picked = game.rules.choose(0)[0]
			laid += 1
		await press(&"fire", 0.04)
		await wait(0.25)
	check(game.rules.chain.size() >= 3, "nothing was laid on the table: %s" % [game.rules.chain])
	game.leave()
	await wait(0.8)
	check(not TableGame.playing(), "could not leave the dominoes")

func second_visit() -> void:
	Game.flags = {warden_truce = false, revealed = false, saved_dobbs = true}
	await enter(3)
	var k := kettle()
	check(k != null and k.visit == 2 and People.stage() == &"k2", "the second visit is not the second")
	if not k:
		return
	check(Game.objective != "", "nothing to do on the second visit")
	check(here(&"dobbs") and not here(&"anselm"), "Dobbs was rescued and should be there, alone of the two")
	check(k.player.global_position.z < -4.0, "should arrive by the staff corridor, at %s" % k.player.global_position)
	await walk(k, "down from the Heights and in to Dobbs", [Vector2(10.8, 0.6), Vector2(10.6, 5.0), Vector2(7.7, 5.0), Vector2(7.7, 7.0), Vector2(1.4, 7.3), Vector2(0.9, 4.2), Vector2(0.9, 2.45), Vector2(-0.5, 2.4), Vector2(0.9, 2.45)])
	check(await talk_out(&"dobbs") > 0, "Dobbs has nothing to say")
	check(k.next_way == "down", "the second visit should lead to the cable car")
	await door_frame(k)
	k.player.place(Transform3D(Basis.IDENTITY, Vector3(1.4, 0.05, 7.0)))
	await walk(k, "out to the cable car", [Vector2(0.6, 6.7), Vector2(-6.0, 6.7)])
	await faces(k, 90.0, "ToCableCar")
	var car := k.find_child("CableCar", true, false) as HeightsCableCar
	check(k.player.interact.target.prompt(k.player) == KettleSlot.SHUT and not car.open, "the cable car is open before it is paid")
	await faces(k, 40.0, "TokenSlot")
	var slot := k.find_child("TokenSlot", true, false) as KettleSlot
	check(slot.can_use(k.player) and slot.prompt(k.player).contains("to put in three tokens"), "the slot says '%s'" % slot.prompt(k.player))
	await press(&"interact", 0.7)
	check(bool(Game.flag(KettleSlot.PAID)) and SaveFile.read().flags.has("heights_paid"), "the tokens are not taken, or not kept")
	await wait(3.5)
	check(car.open and not slot.can_use(k.player), "paid, and the cable car stays shut")
	# Whoever comes back to it later finds it open: this is also a save from before the slot hung here
	Game.level_states = {}
	await enter(3)
	k = kettle()
	car = k.find_child("CableCar", true, false) as HeightsCableCar
	check(car.open and not (k.find_child("TokenSlot", true, false) as KettleSlot).can_use(k.player), "a save that has paid is asked again")
	Game.level_paths = {&"l2_workings": "res://tests/example_level.tscn"}
	k.player.place(Transform3D(Basis.IDENTITY, Vector3(-5.0, 0.05, 6.7)))
	await walk(k, "through the door and into the car", [Vector2(-8.4, 6.7), Vector2(-11.0, 6.7)])
	check(car.away, "it does not leave")
	await wait(3.5)
	check(is_instance_valid(k) and k.player.global_position.y < -2.0, "it does not go down with the player in it")
	for i in 100:
		if not Game.level is Kettle:
			break
		await wait(0.1)
	await settle()
	check(Game.level is Level and not Game.level is Kettle, "the car leads to %s, %s" % [Game.level_id, Game.level])
	Game.level_paths = {}

func third_visit() -> void:
	Game.flags = {warden_truce = false, revealed = false, saved_dobbs = true, saved_anselm = true}
	Game.level_paths = {&"l2_workings": "res://tests/example_level.tscn"}
	Game.start_level(&"l2_workings", 4)
	await settle()
	(Game.level.get_node("Checkpoint") as Checkpoint).activate()
	Game.level_id = &"l2_workings"
	# As the second visit left it
	Game.level_states[String(SCENE)] = {objective = Kettle.GOALS["down"]}
	Game.set_objective("Mend the lift")
	Game.go_through(SCENE, FoodHoist.UP, "Checkpoint")
	await settle()
	var k := kettle()
	check(k != null and k.visit == 3, "by the hoist is not the third visit")
	if k:
		check(Game.objective == "Mend the lift", "on the third visit one is told to: %s" % Game.objective)
		check(here(&"dobbs") and here(&"anselm") and here(&"tully"), "everyone should be there at last")
		for who: StringName in [&"olwen", &"kit", &"lamb", &"dobbs", &"anselm"]:
			check(People.conversations(who, &"k3").size() > 0, "%s has no words for the third visit" % who)
		await walk(k, "from the hoist to the snug and back", [Vector2(5.6, -1.9), Vector2(6.3, -0.9), Vector2(6.4, 0.9), Vector2(6.9, 2.0), Vector2(7.88, 2.4), Vector2(7.88, 3.4), Vector2(7.7, 5.0), Vector2(10.6, 5.0), Vector2(11.2, 2.2), Vector2(10.6, 5.0), Vector2(7.7, 5.0), Vector2(7.88, 3.4), Vector2(7.88, 2.4), Vector2(6.9, 2.0), Vector2(6.4, 0.9), Vector2(6.3, -0.9), Vector2(5.6, -1.9), Vector2(2.5, -2.5)])
		await faces(k, 90.0, "Hoist")
		for exit: KettleExit in k.find_children("*", "KettleExit", true, false):
			check(exit.prompt(k.player) == KettleExit.HOIST, "a shut door does not say where the way out is")
		await door_frame(k)
		(k.find_child("Hoist", true, false) as FoodHoist).use(k.player)
		await settle()
		check(not Game.level is Kettle and Game.looking.is_empty(), "the hoist does not go back")
	Game.level_paths = {}

## Pure rules, no scene.
func rules() -> void:
	check(DartsRules.score(Vector2.ZERO)[0] == 50, "bull")
	check(DartsRules.score(Vector2(0, 0.103))[0] == 60 and DartsRules.score(Vector2(0, 0.166))[0] == 40, "twenty at the top")
	check(DartsRules.score(Vector2(0.13, 0))[0] == 6 and DartsRules.score(Vector2(-0.13, 0))[0] == 11 and DartsRules.score(Vector2(0, -0.13))[0] == 3, "six right, eleven left, three below")
	check(DartsRules.score(Vector2(0.2, 0))[0] == 0, "off the board")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var won := [0, 0, 0]
	for game in 400:
		var d := DominoRules.new()
		d.deal(random)
		var guard := 0
		while d.winner < 0 and guard < 400:
			guard += 1
			var who := d.turn
			var move := d.choose(who)
			if move:
				check(d.play(who, move[0], move[1]), "chose a tile that does not fit")
			elif not d.draw(who):
				check(d.pass_turn(who), "stuck with nothing to do")
		var tiles: int = d.chain.size() + d.yard.size() + d.hands[0].size() + d.hands[1].size()
		check(tiles == 28 and d.winner >= 0, "a game lost tiles or never ended")
		for i in range(1, d.chain.size()):
			if d.chain[i][0] != d.chain[i - 1][1]:
				check(false, "the chain does not match")
				break
		if bad.size() > 5:
			return
		won[d.winner] += 1
	check(won[0] > 120 and won[1] > 120, "the same player on both sides should win about equally: %s" % [won])
