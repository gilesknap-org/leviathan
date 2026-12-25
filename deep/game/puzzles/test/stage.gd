class_name PuzzleStage extends Level
# A corridor's end, a yellow lamp and one quiet puzzle, for tests and pictures.

static var wanted := "boiler"

const SIZES := {boiler = [12, 10, 5], post_1 = [6, 6, 4], railway = [14, 10, 5], switchyard = [24, 16, 7], post_2 = [8, 8, 5], cards = [8, 6, 4],
	locks = [16, 12, 9], lens = [9, 9, 8], ring = [16, 16, 12], rhythm = [12, 10, 7], duet = [20, 20, 10], charts = [6, 6, 3]}

func _init() -> void:
	theme = &"station"
	level_id = &"puzzle_stage"
	test_loadout = {weapons = ["spanner", "rivet_gun"], reserve = {rivets = 36}, loaded = {rivet_gun = 12}}

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = WorldLook.make("station")
	add_child(world)
	var fx := WorldFx.new()
	fx.environment = world
	fx.preset = "station"
	fx.strength = 0.0
	fx.dust = 0.3
	add_child(fx)
	var land := NavigationRegion3D.new()
	add_child(land)
	var m := Mold.new()
	m.block("concrete", Vector3(4, 0.3, 5), Vector3(0, -0.15, 2.8), 0.0, true, &"stone")
	m.block("concrete", Vector3(4, 0.3, 5), Vector3(0, 3.15, 2.8), 0.0, true, &"stone")
	for s: float in [-1.0, 1.0]:
		m.block("paint_cream", Vector3(0.3, 3.0, 5), Vector3(s * 2.0, 1.5, 2.8), 0.0, true)
		m.block("paint_cream", Vector3(1.0, 3.0, 0.1), Vector3(s * 1.5, 1.5, 0.38), 0.0, true)
	m.block("paint_cream", Vector3(4, 3.0, 0.3), Vector3(0, 1.5, 5.4), 0.0, true)
	m.build(self, "Corridor")
	var room := PuzzleRoom.new()
	room.name = "Puzzle_" + wanted
	room.id = wanted
	var s: Array = SIZES[wanted]
	room.size = Vector3(s[0], s[2], s[1])
	add_child(room)
	if wanted == "charts":
		var walls := Mold.new()
		Shell.station(walls, room.size, {lower = "mat_lower-mustard", upper = "mat_upper-mint", floor = "wood", boards = true, surface = &"wood", trim = "wood_dark"})
		walls.build(self, "Kettle")
		Shell.light(self, Vector3(-1.6, 2.4, -1.2), Color("ffc88a"), 1.6, 7.0)
		room.position.z = -2.2
	if wanted == "ring":
		# Under the sky, with the morning sun behind whoever comes in, as Topside has it.
		var day := TopsideLight.new()
		add_child(day)
		day._light(self)
		day.set_process(false)
		var to := Vector3(0.45, 0.84, 1.0).normalized()
		day.sun.basis = Basis.looking_at(-to)
		day.sun.light_energy = 2.8
		day.sun.light_color = Color("ffdfb4")
		day.sky.set_shader_parameter(&"sun", to)
	var start := Marker3D.new()
	start.name = "PlayerStart"
	start.position = Vector3(0, 0.05, 2.2)
	add_child(start)
	super()

func puzzle() -> QuietPuzzle:
	return get_node("Puzzle_" + wanted).get_child(0) as QuietPuzzle
