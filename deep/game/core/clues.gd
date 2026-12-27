class_name Clues
# Which of Tully's lines help with a place, and which of them have been given: Game.clues, [{id, later}], the newest last.
# What is not in it has not been said yet and is shown nowhere. A new line of his that is a clue needs an entry here.

## In the order of the story. `test hints` fails on a line that is neither here nor among the remarks.
const PLACES := {
	d1_span = "The jetty", d1_line = "The jetty", d1_airlock = "Surface yard", d1_hub = "Canteen", d1_light = "Dormitories",
	d1_stalker = "Pump hall", d1_tunnel_two = "Service tunnel", d1_valves_two = "Valve room", d1_shaft_two = "Upper shaft",
	dh_tokens = "Halden Heights",
	d2_hub = "Marshalling Yard", d2_grapple = "Marshalling Yard", d2_spitter = "Timber Store", d2_store_two = "Timber Store", d2_hoist_two = "Timber Store",
	d2_boss = "Lift Floor", d2_boss_two = "Lift Floor", d2_boss_bare = "Lift Floor",
	d3_tide = "Lower Pool", d3_lab = "Middle Pool", d3_stalker = "The Choir",
	d3_locks_two = "The Drowned Stair", d3_threads_two = "Lower Pool", d3_choir_two = "The Choir",
	dt_camp = "The beach", dt_blowhole = "The Blowhole",
	d4_breath = "The Breathing Hall", d4_brood = "The Hanging Gardens",
	dg_ride = "The Great Hollow", d5_sacs = "The Engine",
}
## Lines of his that help with nothing.
const REMARKS: Array[String] = ["d1_thump", "d5_slow", "dt_turn", "dt_wreck_2", "dt_wreck_4", "dt_afloat"]
const PUZZLES := {
	boiler = ["l1_station", "The steam pipes"], post_1 = ["l1_station", "The brass keys"], charts = ["kettle", "The charts"],
	railway = ["heights", "The model railway"], switchyard = ["l2_workings", "The Switchyard"],
	post_2 = ["l2_workings", "The slabs"], cards = ["l3_cisterns", "The Laboratory"], locks = ["l3_cisterns", "The boat"],
	lens = ["topside", "The lens"], ring = ["topside", "The standing stones"], rhythm = ["l4_fever", "The Breathing Hall"],
	duet = ["garden", "The bud"],
}
const CHAPTERS := {
	d1 = "l1_station", dh = "heights", d2 = "l2_workings", d3 = "l3_cisterns", dt = "topside", d4 = "l4_fever", dg = "garden", d5 = "l5_engine",
}

## [chapter, place] of a clue; empty for anything else.
static func about(id: String) -> Array:
	if PLACES.has(id):
		return [_title(CHAPTERS[id.get_slice("_", 0)]), PLACES[id]]
	if id.begins_with("pz_") and "_hint_" in id:
		var room: Array = PUZZLES.get(id.trim_prefix("pz_").get_slice("_hint_", 0), [])
		if room:
			return [_title(room[0]), room[1]]
	return []

static func _title(level: String) -> String:
	return Game.title_of(StringName(level))

## He has just said it. One heard before becomes the newest again.
static func hear(id: String) -> bool:
	if not about(id):
		return false
	Game.clues = Game.clues.filter(func(c: Dictionary) -> bool: return c.id != id)
	Game.clues.append({id = id})
	return true

## Those of this playthrough. On a replay, what was said further on stays away, as in the journal.
static func so_far() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in Game.clues:
		if (Game.flag(&"revealed") or not c.get("later", false)) and about(c.id) and Story.find_line(StringName(c.id)):
			out.append(c.id)
	return out

static func last() -> String:
	var all := so_far()
	return all[-1] if all else ""

## Saves from before clues were kept still tell which lines have been said.
static func recall(flags: Dictionary) -> void:
	var missing: Array = []
	for id: String in PLACES:
		if not flags.get("said_" + id, false):
			continue
		var had := Game.clues.filter(func(c: Dictionary) -> bool: return c.id == id)
		if had:
			had[0].erase("later")
		else:
			missing.append({id = id})
	Game.clues = missing + Game.clues

## A chapter is played again, begun when only `known` had been said.
static func set_back(known: Array) -> void:
	for c: Dictionary in Game.clues:
		Game.put_off(c, c.id not in known)

## For the journal, by place, the newest first: [{id, small, title, text, ids}]. `id` is the newest of the place, `ids` all in
## the order of the text.
static func by_place() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all := so_far()
	all.reverse()
	for id in all:
		var where := about(id)
		var words := "“%s”" % Story.find_line(StringName(id)).text
		var at := out.find_custom(func(e: Dictionary) -> bool: return [e.small, e.title] == where)
		if at < 0:
			out.append({id = id, small = where[0], title = where[1], text = words, ids = [id]})
		else:
			out[at].text += "\n\n" + words
			out[at].ids.append(id)
	return out
