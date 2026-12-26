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
	"heights": ["", "heights_seen", "heights_arcade_done", "heights_token_arcade", "heights_token_golf", "heights_token_lake,heights_all_tokens", "heights_parade_done", "heights_paid"],
	"l2_workings": ["", "l2_seen_yard", "l2_fuse_east,l2_carrying", "puzzle_switchyard", "l2_fuse_timber", "l2_fuse_sump", "l2_power", "l2_riding", "l2_foreman_dead"],
	"l3_cisterns": ["", "l3_middle", "l3_upper", "puzzle_cards", "l3_found", "l3_fork", "l3_wall_open"],
	"topside": ["", "topside_rope", "puzzle_lens", "topside_drill,topside_open", "topside_saddle", "topside_biscuit"],
	"l4_fever": ["", "warden_truce", "l4_hub", "l4_garden", "l4_nursery", "l4_canal,l4_healed", "l4_lamps", "l4_gate", "l4_bore"],
	"garden": ["", "garden_light", "garden_water", "puzzle_duet,garden_whole", "garden_crossed", "garden_defended"],
}

func run() -> Array[String]:
	var old := SaveFile.path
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
				return (not m.when_flag or flags.has(String(m.when_flag))) and not flags.has(String(m.until_flag)) and not flags.has(String(m.hush_flag)))
			check(not on.is_empty(), "%s: nowhere to point after '%s'" % [id, stage])
			if flags.has("l2_carrying") and not flags.has("l2_power"):
				check(on.all(func(m: ObjectiveMarker) -> bool: return m.name == &"BearingBoard"), "a fuse in hand is for the board, and the bearing also leads to %s" % [on])
		top.free()
	SaveFile.erase()
	SaveFile.path = old
	return bad
