extends Node
# No two surfaces lie in one place where a player can see them: such a pair flickers as one moves (world/build/doubled.gd).
# Looking through a level takes minutes and 6 GB, so by itself it takes Station Nine, and minds only what is larger than BIG and of two paints.
#   DOUBLED=l1_station,kettle run.sh test doubled   these levels, and every finding is printed; LIST=/some/file.json writes them down;
#   FOR_TWO=1 with it lays them out for two players; STAGE=k2 as on that visit; EVERY=1 with all that is hidden as well: some of those pairs never meet

## In square metres
const BIG := 0.01

var bad: Array[String] = []
var _only := OS.get_environment("DOUBLED").split(",", false)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://doubled_%d.json" % OS.get_process_id()
	SaveFile.erase()
	var done := {}
	for entry: Dictionary in Game.LEVELS:
		if done.has(entry.id) or not Game.has_level(entry.id) or String(entry.id) not in (_only if _only else PackedStringArray(["l1_station"])):
			continue
		done[entry.id] = true
		await _level(entry.id)
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _level(id: StringName) -> void:
	var for_two := OS.get_environment("FOR_TWO") != ""
	Coop.active = for_two
	Coop.paired = for_two
	var level := await Afloat.open(id, get_tree(), StringName(OS.get_environment("STAGE")))
	var scan := Doubled.new()
	scan.every = OS.get_environment("EVERY") != ""
	var list := []
	for f in await scan.look(level):
		var line := "%s: %s at %s, %.1f cm2, facing %s (%s), from %s" % [id, scan.title_of(f), f.where.snappedf(0.01), f.area * 1e4, f.plane.snappedf(0.01), f.paints, f.eye.snappedf(0.1)]
		if _only:
			print("  ", line)
		list.append({name = scan.title_of(f), one = f.one.form.title, two = f.two.form.title, itself = f.one == f.two, at = [f.where.x, f.where.y, f.where.z], facing = [f.plane.x, f.plane.y, f.plane.z], area = f.area, paints = f.paints, eye = [f.eye.x, f.eye.y, f.eye.z]})
		if _only or f.area > BIG and f.paints.get_slice(" / ", 0) != f.paints.get_slice(" / ", 1):
			bad.append(line)
	if OS.get_environment("LIST"):
		FileAccess.open(OS.get_environment("LIST"), FileAccess.WRITE).store_string(JSON.stringify(list))
	scan.free_space()
	level.queue_free()
	Game.level = null
	Coop.active = false
	Coop.paired = false
	for i in 4:
		await get_tree().process_frame
