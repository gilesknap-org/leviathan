class_name Kettle extends Level
# Olwen's canteen. One scene, three visits (stages k1, k2, k3), told apart by where the story is and by
# what has been brought back. No fighting here: hands are lowered and the game is saved on the way in.

## Read by People.stage(): the test and the film camera may set it, otherwise it follows the story.
@export var chatter_stage := &""
@export var serves_meals := true
## Which KettleExit leads on.
var next_way := "up"
## 1, 2 or 3.
var visit := 1

const ARRIVALS: Array[String] = ["StopDoor", "StopStaff", "StopHoist"]
## By the way on. Nothing here is urgent.
const GOALS := {
	"up": "Get warm and eat. Then go upstairs to win three cable car tokens",
	"down": "See who's home. Then take the cable car down to the Workings",
	"": "",
}
const Outside := preload("outside.gd")
const ChartsTalk := preload("charts_talk.gd")
const SCRATCH := &"kettle_scratch"
const Workings := preload("res://levels/l2_workings/l2_workings.gd")

## The player is in and everything is in its place.
var settled := false
var jukebox: Jukebox
var pale: PalePasser
## Going back up to the Heights, and down to the Workings, when both have been played: at the same doors as the first time.
var stairs: WayBack
var ride: WayBack
var _listening := false

func _enter_tree() -> void:
	super()
	visit = _which_visit()
	chatter_stage = StringName("k%d" % visit)

func _which_visit() -> int:
	if chatter_stage:
		return clampi(int(String(chatter_stage).trim_prefix("k")), 1, 3)
	# Come back to, it is as it was on the way up to the Heights, and as it is from the Workings once the story has got there.
	if Game.looking and Game.place_of("kettle", 1) in range(Game.step):
		return 3
	if Game.looking:
		return 1
	for i in Game.step:
		if Game.LEVELS[i].id == &"kettle":
			return 2
	return 1

func _ready() -> void:
	_boards()
	add_child(Outside.new())
	_lay_charts()
	When.apply(self)
	jukebox = find_child("Jukebox", true, false)
	pale = find_child("Pale", true, false)
	# A returning visitor finds everyone's door open and no form to fill in.
	if visit > 1:
		intro_cutscene = &""
	next_way = ["up" if Game.has_level(&"heights") else "down", "down", ""][visit - 1]
	first_objective = GOALS[next_way]
	super()
	# Where the pointer leads: to whichever way on is open
	var way := find_child("ToHeights" if next_way == "up" else "ToCableCar", true, false) as Node3D
	if way and not Game.looking:
		var mark := ObjectiveMarker.new()
		mark.position.y = 1.4
		way.add_child(mark)
	Game.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: When.apply(self))
	# The lift on the landing, the stairs, and the cable car
	_way_back("ToStation", &"l1_station", "Play/CheckLift", "Play/StopDoor", Vector3(4.8, 1.25, 14.67), 0.0)
	stairs = _way_back("BackToHeights", &"heights", "Play/CheckStairs", "Play/StopStaff", Vector3(10.04, 1.85, -7.98), 180.0)
	stairs.verb = "to go up to Halden Heights"
	ride = _way_back("BackToWorkings", &"l2_workings", Workings.CAR_STOP, "Play/StopCar", Vector3(-9.035, 0.8, 5.3), -90.0)
	ride.verb = "to go down to the Workings"
	# Whoever began the Workings before there was a stop by the car comes out where they were last
	if Game.looking.get("level") == "l2_workings" and not Game.level_states.get("l2_workings", {}).get("items", {}).has(ride.arrive):
		ride.arrive = str(Game.looking.checkpoint)

func _way_back(title_: String, to: StringName, arrive: String, stop: String, at: Vector3, yaw: float) -> WayBack:
	var way := WayBack.new()
	way.name = title_
	way.to = to
	way.arrive = arrive
	way.stop = stop
	way.position = at
	way.rotation_degrees.y = yaw
	add_child(way)
	return way

## Kit's survey sheets: a quiet puzzle by another hand (docs/PUZZLES.md), which brings its own desk.
func _lay_charts() -> void:
	var path := "res://puzzles/charts/charts.tscn"
	var spot := find_child("ChartsSpot", true, false)
	if spot and ResourceLoader.exists(path):
		var charts := (load(path) as PackedScene).instantiate()
		spot.add_child(charts)
		var talk := ChartsTalk.new()
		talk.name = "ChartsTalk"
		talk.puzzle = charts
		add_child(talk)
		spot.add_child(PuzzleRoom.keep("charts", Vector3(4, 3, 4), Vector3(0, 1.4, 0), Vector3(0, 0.05, 0)))

## Underfoot it is all boards, whatever the pieces are made of.
func _boards() -> void:
	for body: Node in find_children("Body_metal", "StaticBody3D", true, false):
		body.set_meta(&"surface", &"wood")

func _start_transform() -> Transform3D:
	if not Game.checkpoint_id and visit > 1:
		var stop := find_child(ARRIVALS[visit - 1], true, false) as Checkpoint
		if stop:
			return stop.spawn_transform()
	return super()

func _start() -> void:
	Holster.attach(player)
	# The room is kept as it was left, and the last visit's goal with it
	Game.set_objective(first_objective)
	var stop := find_child(ARRIVALS[visit - 1], true, false) as Checkpoint
	var door := find_child("FrontDoor", true, false) as KettleDoor
	# Not when a save has put the player back somewhere else in the room.
	if not Game.checkpoint_id:
		if visit == 1:
			# Let in, while the scene was looking the other way.
			var at := stop.spawn_transform()
			player.place(CoopPeople.beside(get_world_3d().direct_space_state, at) if Coop.number(player) else at)
		stop.activate()
	_power()
	for meal: Meal in get_tree().get_nodes_in_group(&"meal"):
		meal.open(StringName("ate_k%d" % visit))
	_open_ways()
	jukebox.changed.connect(_on_record)
	_on_record(jukebox.index)
	if visit == 1:
		door.open()
	_watch_window()
	_house_sounds()
	if visit == 1 and not Game.flag(SCRATCH):
		if Coop.guest:
			Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void:
				if id == SCRATCH:
					scratch())
		else:
			_threat()
	settled = true

## Half the lights, then most, then all of them.
func _power() -> void:
	if visit == 1:
		WorldFx.current.swap_look("kettle", "kettle_low", 0.0)
	for row: Array in [["kettle_cold", visit == 1], ["kettle_b", visit >= 2], ["kettle_c", visit >= 3], ["dobbs", People.saved(&"dobbs")]]:
		WorldFx.current.set_power(row[0], row[1], 0.0)

func _on_record(index: int) -> void:
	var lights := find_child("PartyLights", true, false) as PartyLights
	if lights:
		lights.wanted = 1.0 if index >= 0 else 0.0

	_music()

## The room's own music, unless the jukebox is on or everyone is listening for something.
func _music() -> void:
	var state := "silence" if _listening or jukebox.index >= 0 else "calm"
	for z: Zone in find_children("*", "Zone", true, false):
		z.music = state
	Music.set_state(StringName(state))

## Gladys, and now and then a mug put down, the kettle coming to the boil, or Tully's door.
func _house_sounds() -> void:
	HouseSound.loop(&"stove", find_child("Boiler", true, false))
	var round := 0
	while true:
		await get_tree().create_timer(randf_range(14.0, 30.0), false).timeout
		if not is_inside_tree():
			return
		if not quiet() or _listening:
			continue
		round += 1
		if round % 6 == 3:
			HouseSound.play(&"kettle_whistle", find_child("TheKettle", true, false), -6.0)
		elif round % 6 == 5:
			HouseSound.play(&"cat_flap", find_child("CatFlap", true, false))
		else:
			var people := get_tree().get_nodes_in_group(&"survivor").filter(func(p: Node) -> bool: return (p as Node3D).visible)
			HouseSound.play(&"cup", people.pick_random())

func quiet() -> bool:
	return not Chat.busy() and not TableGame.playing() and not Story.in_cutscene

# ---- the pipes, once ---------------------------------------------------

func _threat() -> void:
	var wait := 55.0
	while wait > 0.0:
		await get_tree().create_timer(0.5, false).timeout
		if not is_inside_tree():
			return
		wait -= 0.5 if quiet() else 0.0
	Game.set_flag(SCRATCH)
	await scratch()

## Something goes along the pipes from the staff corridor to the bunks. Everyone stops. Olwen goes on stirring first.
func scratch() -> void:
	var path: Array[Vector3] = [Vector3(10.8, 2.9, -3.0), Vector3(8.6, 3.0, 0.2), Vector3(4.6, 3.1, 1.2), Vector3(0.6, 3.1, 4.5), Vector3(-4.0, 2.6, 6.7)]
	var claw := Node3D.new()
	add_child(claw)
	claw.global_position = path[0]
	var people := get_tree().get_nodes_in_group(&"survivor").filter(func(p: Node) -> bool: return (p as Node3D).visible)
	jukebox.hush(true)
	_listening = true
	_music()
	HouseSound.play(&"scratch", claw, 2.0)
	for p: Survivor in people:
		p.startle(claw.global_position)
	_dip(0.35)
	for i in range(1, path.size()):
		var tween := create_tween()
		tween.tween_property(claw, "global_position", path[i], 1.5)
		await tween.finished
		for p: Survivor in people:
			p.startle(claw.global_position)
	await get_tree().create_timer(1.8, false).timeout
	_dip(1.0)
	for p: Survivor in people:
		if p.who == &"olwen":
			p.calm()
	await get_tree().create_timer(1.6, false).timeout
	for p: Survivor in people:
		if p.who != &"olwen":
			p.calm()
	jukebox.hush(false)
	_listening = false
	_music()
	claw.queue_free()

func _dip(to: float) -> void:
	for lamp: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		if lamp.global_position.x < 14.5 and lamp.global_position.z < 10.0:
			if not lamp.has_meta(&"full"):
				lamp.set_meta(&"full", lamp.base_energy)
			create_tween().tween_property(lamp, "base_energy", float(lamp.get_meta(&"full")) * to, 0.7)

# ---- the round window --------------------------------------------------

## Once a visit, for whoever stands looking out long enough.
func _watch_window() -> void:
	var patience := 5.0
	while patience > 0.0:
		await get_tree().create_timer(0.4, false).timeout
		if not is_inside_tree() or not player.alive:
			return
		# The other one has waited for it, and this one is in the room with the window
		if pale.passing and player.global_position.x > 9.0:
			return
		var to := pale.global_position - player.eye_position()
		var looking := player.global_position.x > 9.0 and to.length() < 13.0 and (-player.view.camera.global_basis.z).dot(to.normalized()) > 0.9
		patience = patience - 0.4 if looking and quiet() else 5.0
	Coop.ask(pale, &"go")

# ---- leaving -----------------------------------------------------------

func _open_ways() -> void:
	for part: String in ["part__cablecar", "part__cargate"]:
		var model := get_node_or_null("Geo/" + part) as Node3D
		if model:
			model.hide()
	# Without the Heights there is nowhere to win a token
	if visit == 1 and next_way == "down":
		Game.set_flag(KettleSlot.PAID)
	(find_child("ToCableCar", true, false) as KettleExit).settle()
	var car := find_child("CableCar", true, false) as HeightsCableCar
	car.leaving.connect(_on_leaving)
	if next_way == "down":
		if Game.flag(KettleSlot.PAID):
			car.admit()
		else:
			Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
				if id == KettleSlot.PAID and value:
					await get_tree().create_timer(2.0, false).timeout
					car.admit())
	if visit == 1:
		var talk := Overheard.new()
		# "It held again" is said of the door, after whatever that was in the pipes
		talk.fits = func(group: int) -> bool: return group != 2 or bool(Game.flag(SCRATCH))
		add_child(talk)
	elif visit == 3:
		if Game.flag(&"l2_supper"):
			Game.set_flag(&"l2_supped")
		if Game.objective == Workings.SUPPER:
			Game.looking.objective = Workings.LIFT
			Game.set_objective("")

func _on_leaving() -> void:
	await get_tree().create_timer(4.2, false).timeout
	finish()

## No summary: it is a place, not a level to be marked.
func finish() -> void:
	if finished or Coop.guest:
		return
	finished = true
	player.set_control(false)
	if Game.looking:
		Game.back_to_story()
		return
	Game.note_cleared(level_id, Vector2i.ZERO)
	Game.level_states[String(level_id)] = save_state()
	Game.next_level()
