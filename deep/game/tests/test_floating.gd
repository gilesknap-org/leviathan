extends Node
# Nothing in any level hangs in the air: every visible thing leads back to the rock or a room through things that hold it (world/build/afloat.gd).
#   FLOATING=l1_station,kettle run.sh test floating   these levels only, and every finding is printed;
#   ASK=Cable22,Urn with it prints what those touch

var bad: Array[String] = []
var _only := OS.get_environment("FLOATING").split(",", false)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://floating_%d.json" % OS.get_process_id()
	SaveFile.erase()
	var done := {}
	for entry: Dictionary in Game.LEVELS + [Game.COURSE]:
		if done.has(entry.id) or not Game.has_level(entry.id) or _only and String(entry.id) not in _only:
			continue
		done[entry.id] = true
		await _level(entry.id)
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _level(id: StringName) -> void:
	var level := await Afloat.open(id, get_tree())
	var scan := Afloat.new()
	for f in await scan.scan(level):
		if f.lead != f:
			continue
		if _only:
			print("  %-5s %-52s %-24s gap %5.2f over %s  %s x%d" % [f.why, f.name, f.at.snapped(Vector3.ONE * 0.1), f.gap, f.over, f.note, f.count])
		bad.append("%s: %s at %s (%s)" % [id, f.name, f.at.snapped(Vector3.ONE * 0.1), f.why])
	for word in OS.get_environment("ASK").split(",", false):
		scan.ask(word)
	if _only:
		print("  hidden: ", scan.hidden)
		print("  unseen: ", scan.unseen)
	scan.free_space()
	level.queue_free()
	Game.level = null
	for i in 4:
		await get_tree().process_frame
