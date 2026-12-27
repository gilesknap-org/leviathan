extends SceneTree
# One of the two games in coop/tests/pair.gd. Plays its half of each act with real key presses,
# waits for the other at the agreed points, and compares notes.

const LEVEL := "res://coop/tests/pair_level.tscn"

var who := ""
var port := 0
var folder := ""
var plan: PackedStringArray = []
var game: Node
var coop: Node
var act := ""
## A level of the game to try, instead of the test's own.
var real := &""
var acts: Node

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	who = args[0]
	port = int(args[1])
	folder = args[2]
	plan = args[3].split(",")
	game = root.get_node("Game")
	coop = root.get_node("Coop")
	real = StringName(args[4]) if args.size() > 4 else &""
	if not real:
		# The two between them are passed over, as if they were not built yet
		game.level_paths = {&"l1_station": LEVEL, &"kettle": "", &"heights": "", &"l2_workings": LEVEL, &"l3_cisterns": LEVEL, &"topside": LEVEL, &"l4_fever": LEVEL, &"garden": LEVEL, &"l5_engine": LEVEL}
		coop.trying = [&"l2_workings"] as Array[StringName]
	acts = load("res://coop/tests/acts.gd").new()
	acts.side = self
	root.add_child(acts)
	for name_ in plan:
		act = name_
		if who == "again" and name_ not in ["rejoin", "alone"]:
			continue
		if who == "guest" and name_ == "alone" and "rejoin" in plan:
			continue
		await acts.call(name_)
	print("DONE")
	acts.queue_free()
	coop.leave()
	await create_timer(0.3).timeout
	await load("res://tests/tidy.gd").up(self)
	quit(0)
