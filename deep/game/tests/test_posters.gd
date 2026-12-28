extends Node
# Every poster, sign and notice board lies wholly in front of its wall, on one even face of it, and close to it (world/build/hung.gd).
#   POSTERS=l1_station,kettle:k3 run.sh test posters   these levels only; :two lays one out for two players

## Shares of a face
const BURIED := 0.02
const UNEVEN := 0.05
## In the Heights signs are set in frames, with bulbs round them
const BURIED_IN := {"heights": 0.05}
## In metres: a poster curls by up to this much
const GAP := 0.06
## What is meant to be so: part of the paint, and why
const MEANT := {
	"heights": [["fascias", Vector3(-31.5, 5.95, -6.75), 0.5],            # bulbs along its lower edge
			["fascias_lit", Vector3(20.5, 3.73, 41.45), 0.5],         # prizes hang in front of it
			["stalls", Vector3(-17.15, 1.2, 12.43), 0.5],             # price cards among the goods on the counter
			["stalls", Vector3(-1.93, 1.2, 3.85), 0.5],
			["signs", Vector3(-3.53, 0.36, 5.04), 0.5],               # on a crate beside a planter
			["stalls", Vector3(60.8, 2.28, 8.59), 0.5]],              # the rock fell on this hut
	"l1_station": [["sign_kettle", Vector3(2, -32.98, -96.52), 0.5]],    # the bunting hangs across its corner
	"l2_workings": [["n_drill", Vector3(59, 6, -22), 0.5],            # the switch box is bolted to it
			["sign_pump4", Vector3(14.4, -8.53, 85.27), 0.5]],       # on the pump's own round side, on brackets
	"l4_fever": [["f_face", Vector3(-6.86, -2.04, -144.93), 0.5]],      # she closes over it
}

var bad: Array[String] = []
var _only := OS.get_environment("POSTERS").split(",", false)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://posters_%d.json" % OS.get_process_id()
	SaveFile.erase()
	var ids := _only
	if not ids:
		for entry: Dictionary in Game.LEVELS + [Game.COURSE]:
			if Game.has_level(entry.id) and String(entry.id) not in ids:
				ids.append(entry.id)
	for id in ids:
		await _level(id.get_slice(":", 0), id.get_slice(":", 1) if ":" in id else "")
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _level(id: String, stage: String) -> void:
	Coop.active = stage == "two"
	Coop.paired = Coop.active
	var level := await Afloat.open(id, get_tree(), StringName("" if stage == "two" else stage))
	var hung := Hung.new()
	for s in await hung.look(level):
		if _meant(id, s):
			continue
		var fault := ""
		if s.buried - _pinned(s) > BURIED_IN.get(id, BURIED):
			fault = "%d %% of its face is behind %s" % [ceili(s.buried * 100), ", ".join(s.by.keys())]
		elif s.free or s.item < 0 or _rough(s):
			continue
		elif s.gap > GAP:
			fault = "stands %d mm off its wall" % (s.gap * 1000)
		elif s.name != "noticeboard" and s.uneven > UNEVEN:
			fault = "hangs over an uneven place: %s" % ", ".join(s.wall.keys())
		if fault:
			bad.append("%s: %s at %s %s" % [id, s.name.get_file(), s.at.snappedf(0.01), fault])
	hung.free_space()
	level.queue_free()
	Game.level = null
	Coop.active = false
	Coop.paired = false
	for i in 4:
		await get_tree().process_frame

## Bare rock, where a sign hangs from its brackets, and corrugated iron, which it touches on the ridges
func _rough(s: Hung.Sheet) -> bool:
	return s.wall.keys().any(func(k: String) -> bool: return k.begins_with("Rock/") or "corrugated" in k)

## Notes are pinned on the notice boards
func _pinned(s: Hung.Sheet) -> float:
	return s.by.keys().filter(func(k: String) -> bool: return s.name == "noticeboard" and "/Note" in k).reduce(func(sum: float, k: String) -> float: return sum + s.by[k], 0.0) / s.points.size()

func _meant(id: String, s: Hung.Sheet) -> bool:
	return MEANT.get(id, []).any(func(m: Array) -> bool: return (m[0] as String) in s.name and s.at.distance_to(m[1]) < m[2])
