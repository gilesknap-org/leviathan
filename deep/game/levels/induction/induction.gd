class_name Induction extends CoopTest
# The Halden Deep Induction Course, for two only: the ten rooms of coop_test, unchanged, as one place. The rooms and the
# plays that prove them belong to coop/puzzles. Here is the order they come in, the ways between them, a practice room for
# each new tool, and the ends. Built in code, the same on both machines.

const Tally := preload("res://levels/induction/tally.gd")
const Ways := preload("res://levels/induction/dress_ways.gd")
## What comes next, how far aside the way to it goes, and how long that way is.
const PLAN := [
	["arrivals", 0.0, 0.0],
	[2, 0.0, 5.0],
	["line", 8.0, 11.0],
	[1, -7.0, 14.0],
	[3, 6.0, 11.0],
	[5, -8.0, 11.0],
	[4, 7.0, 11.0],
	[6, 0.0, 7.0],
	[7, -7.0, 11.0],
	["forks", 6.0, 11.0],
	[8, 0.0, 6.0],
	[9, 9.0, 11.0],
	[10, -6.0, 11.0],
	["end", 0.0, 6.0],
]
## Lamps further off than this are not worth drawing.
const FAR_LAMP := 55.0

## Every stretch in order: {id, node}. `rooms` holds the ten by number, as coop_test does.
var stretches: Array[Dictionary] = []
var _wait := 0.0
var _mark := ObjectiveMarker.new()

func _init() -> void:
	super()
	level_id = &"induction"
	summary_screen = "res://levels/induction/certificate.gd"
	title = "The Induction"
	test_loadout = {weapons = ["spanner"], injectors = 1, flares = 3}

func _enter_tree() -> void:
	# With rooms in place, coop_test does not lay out its own.
	if stretches.is_empty():
		_lay_out()
	super()

func _lay_out() -> void:
	add_to_group(&"two_only")
	_light()
	rooms.resize(ROOMS)
	var at := Vector3.ZERO
	for step: Array in PLAN:
		if step[2] > 0.0:
			var way := InductionWay.new()
			way.name = "Way%d" % stretches.size()
			way.aside = step[1]
			way.length = step[2]
			way.position = at
			add_child(way)
			at += Vector3(step[1], 0, -step[2])
		var numbered: bool = step[0] is int
		var room: Node3D = load("res://levels/coop_test/room_%d.gd" % step[0] if numbered else "res://levels/induction/%s.gd" % step[0]).new()
		room.name = "Room%d" % step[0] if numbered else String(step[0]).capitalize()
		room.position = at
		add_child(room)
		if numbered:
			rooms[step[0] - 1] = room
		stretches.append({id = str(step[0]), node = room})
		at += room.exit
	var tally := Tally.new()
	tally.name = "Tally"
	add_child(tally)
	for pit: FallCatcher in find_children("*", "FallCatcher", true, false):
		tally.listen(pit)
	for point: Checkpoint in find_children("*", "Checkpoint", true, false):
		point.restore_health = 100.0
	var passages := get_children()
	for lamp: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = FAR_LAMP
		lamp.distance_fade_length = 12.0
		if lamp.get_parent() in passages:
			lamp.light_energy *= 1.5

func _light() -> void:
	var world := WorldEnvironment.new()
	world.name = "Env"
	world.environment = WorldLook.make("station_lit")
	world.environment.ambient_light_energy *= 1.7
	add_child(world)
	var fx := WorldFx.new()
	fx.name = "World"
	fx.environment = world
	fx.preset = "station_lit"
	fx.strength = 0.2
	add_child(fx)

func stretch(id: String) -> Node3D:
	for s in stretches:
		if s.id == id:
			return s.node
	return null

func _ready() -> void:
	Story.script_data.get("direct", {}).merge(InductionWords.said())
	if Game.loadout.weapons.is_empty():
		Game.loadout = Loadout.from_dict(test_loadout)
	super()
	InductionDress.dress(self)
	Ways.dress(self)

func _start() -> void:
	# Whatever has been handed out already, after a rejoin or a retry; the rest comes from the two counters.
	var line_counter: Latch = stretch("line").counter
	var fork_counter: Latch = stretch("forks").counter
	line_counter.thrown.connect(_equip)
	fork_counter.thrown.connect(_equip)
	Coop.partner_joined.connect(_equip)
	_equip()
	var coach := InductionCoach.new()
	hud._root.add_child(coach)
	coach.setup(self)
	if not Game.objective:
		Game.set_objective(InductionWords.OBJECTIVE)
	_announce("arrivals")
	add_child(_mark)
	_point(stretches.filter(func(s: Dictionary) -> bool: return s.node.global_position.z >= player.global_position.z - 1.0).back())
	for s in stretches:
		var point := s.node.get_node_or_null(^"Checkpoint") as Checkpoint
		if point:
			point.reached.connect(_announce.bind(s.id))
			point.reached.connect(_point.bind(s))

## The pointer leads to the way out of the room they are in.
func _point(at: Dictionary) -> void:
	if at:
		_mark.global_position = at.node.to_global(at.node.exit) + Vector3.UP * 1.2

func _equip() -> void:
	if stretch("line").counter.on:
		line = CoopTools.equip(self, stretch("forks").counter.on)

func _announce(id: String) -> void:
	if InductionWords.SAID.has(id):
		Sfx.play(&"desk_bell", stretch(id).to_global(Vector3(0, 2.6, -1)))
		Story.direct(StringName("ind_" + id))

## The steam of the crane hall needs nobody's attention from the far end of the course.
func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var hall: Node3D = rooms[3]
	hall.set_physics_process(Pair.players().any(func(p: Player) -> bool:
		var z := hall.to_local(p.global_position).z
		return z < 25.0 and z > -60.0))
