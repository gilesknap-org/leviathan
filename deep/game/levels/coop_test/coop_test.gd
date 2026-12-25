class_name CoopTest extends Level
# Ten puzzles for two, in the order they teach: see docs/COOP_PUZZLES.md. Grey on purpose. Built in code, the same on
# every machine. `only` builds one room by itself; `scripted` puts two Pilots in instead of a person.
# The Pilots stay out of the finished game, which starts its course from here: so they are loaded, never named.

const ROOMS := 10
static var only := 0
static var scripted := false
## Tests with two processes put the players in themselves: called with this level.
static var spawner := Callable()

var rooms: Array[Node3D] = []
var line: CoopLine
var pilots: Array[Node] = []

func _init() -> void:
	level_id = &"coop_test"
	title = "Two-hander"
	test_loadout = {weapons = ["spanner"], injectors = 1, flares = 2}

func _enter_tree() -> void:
	super()
	if rooms:
		return
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("0b0f12")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("8fa3ad")
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var at := Vector3.ZERO
	for i in range(1, ROOMS + 1):
		if only and i != only:
			continue
		var room: Node3D = load("res://levels/coop_test/room_%d.gd" % i).new()
		room.name = "Room%d" % i
		room.position = at
		add_child(room)
		rooms.append(room)
		at += room.exit
	# Shut behind the first room, and a small lobby after the last.
	CoopKit.slab(self, Vector3(-3, -0.4, 0.4), Vector3(3, 4, 0.8))
	CoopKit.hall(self, at + Vector3(-3.6, 0, 0), at + Vector3(3.6, 3.4, -6))
	CoopKit.slab(self, at + Vector3(-4, 0, -6), at + Vector3(4, 3.4, -6.4))
	CoopKit.words(self, "THANK YOU, BOTH", at + Vector3(0, 1.8, -5.5))
	var start := Marker3D.new()
	start.name = "PlayerStart"
	start.position = Vector3(0, 0.05, -1.4)
	add_child(start)

func _spawn_player() -> void:
	if spawner.is_valid():
		spawner.call(self)
		return
	if not scripted:
		super()
		return
	for slot in 2:
		var p: Player = load("res://coop/puzzles/tests/scripted.gd").new()
		p.name = "Marlow" if slot == 0 else "Moss"
		p.set_meta(&"coop_slot", slot)
		p.position = Vector3(-0.8 + 1.6 * slot, 0.05, -1.4)
		add_child(p)
		var pilot: Node = load("res://coop/puzzles/tests/pilot.gd").new()
		pilot.setup(p)
		add_child(pilot)
		pilots.append(pilot)
	player = pilots[0].player

func _start() -> void:
	line = CoopTools.equip(self, true)
	Game.set_objective("Get through together")
