extends Node
# Whenever a level says what to do, the button that points the way must have somewhere to point.
# Plays each level's flags in the order below without playing the level, and looks for an active marker.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

## The stages of a level: the flags that are set by then, one after another. "" is the start.
const STAGES := {
	"l1_station": ["", "l1_inside", "l1_armed", "l1_hub", "l1_dorms", "l1_shop", "l1_sump", "l1_tunnel,l1_breakers", "l1_power", "l1_awake", "l1_pumps_clear", "puzzle_boiler", "l1_shaft", "l1_gallery"],
}

func run() -> Array[String]:
	SaveFile.path = "user://test_bearings.json"
	SaveFile.erase()
	for id: String in STAGES:
		var top: Node = (load("res://levels/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
		var marks: Array[ObjectiveMarker] = []
		marks.assign(top.find_children("*", "ObjectiveMarker", true, false))
		var flags := {}
		for stage: String in STAGES[id]:
			for flag in stage.split(",", false):
				flags[flag] = true
			var on := marks.filter(func(m: ObjectiveMarker) -> bool:
				if not m.when_flag and not m.until_flag:
					return m.active
				return (not m.when_flag or flags.has(String(m.when_flag))) and not flags.has(String(m.until_flag)))
			check(not on.is_empty(), "%s: nowhere to point after '%s'" % [id, stage])
		top.free()
	SaveFile.erase()
	return bad
