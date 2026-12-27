extends Node
# Nothing in any level hangs in the air: every visible thing leads back to the rock or a room through things that hold it (world/build/afloat.gd).
# Levels whose afloat.json says "mended" are held to it; the others are named and left.
#   FLOATING=l1_station,kettle run.sh test floating   these levels, mended or not, and every finding is printed;
#   ASK=Cable22,Urn with it prints what those touch; LIST=/some/file.json writes the findings for look_at.gd;
#   FOR_TWO=1 with it lays them out for two players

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
		if not _only and not Afloat.own_rules(entry.id).get("mended", false):
			print("  not mended yet: ", entry.id)
			continue
		await _level(entry.id)
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _level(id: StringName) -> void:
	var for_two := OS.get_environment("FOR_TWO") != ""
	Coop.active = for_two
	Coop.paired = for_two
	var level := await Afloat.open(id, get_tree())
	var scan := Afloat.new()
	var list := []
	var rock: Array[Dictionary] = []
	for f in await scan.scan(level):
		if f.volume > 0.0:
			rock.append(f)
			continue
		if f.lead != f:
			continue
		if _only:
			print("  %-5s %-52s %-24s gap %5.2f over %s  %s x%d" % [f.why, f.name, f.at.snapped(Vector3.ONE * 0.1), f.gap, f.over, f.note, f.count])
		list.append({name = "%s %s" % [f.why, f.name], at = [f.at.x, f.at.y, f.at.z], size = f.size.length()})
		bad.append("%s: %s at %s (%s)" % [id, f.name, f.at.snapped(Vector3.ONE * 0.1), f.why])
	rock.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.volume > b.volume)
	for f in rock:
		if _only:
			var stand := scan.nearest(f.at)
			print("  loose rock %7.3f m3 at %-22s size %-20s nearest to stand %-22s %4.1f m" % [f.volume, f.at.snapped(Vector3.ONE * 0.1), f.size.snapped(Vector3.ONE * 0.1), stand.snapped(Vector3.ONE * 0.1), stand.distance_to(f.at)])
		if Afloat.own_rules(id).get("rock_mended", false):
			bad.append("%s: loose rock at %s" % [id, f.at.snapped(Vector3.ONE * 0.1)])
	if rock and not Afloat.own_rules(id).get("rock_mended", false):
		print("  %s: %d loose pieces of rock, not mended yet" % [id, rock.size()])
	if OS.get_environment("LIST"):
		FileAccess.open(OS.get_environment("LIST"), FileAccess.WRITE).store_string(JSON.stringify(list))
	for word in OS.get_environment("ASK").split(",", false):
		scan.ask(word)
	if _only:
		print("  hidden: ", scan.hidden)
		print("  unseen: ", scan.unseen)
	scan.free_space()
	level.queue_free()
	Game.level = null
	Coop.active = false
	Coop.paired = false
	for i in 4:
		await get_tree().process_frame
