extends SceneTree
# Writes this level's own paint: run.sh headless --script res://levels/kettle/materials.gd
# The station's colours after forty years of being wiped down: hardly any runs, less dirt, warmer.

const DIR := "res://levels/kettle/materials/"
const CLEAN := {
	"cream": ["paint_cream", {tint = "cdbb8e", streaks = 0.1, grime = 0.25, chips = 0.03, wear = 0.3}],
	# The measuring board: the same, but it throws back less than half, or two headlamps burn the pencil marks out
	"board": ["paint_cream", {tint = "897d5f", streaks = 0.1, grime = 0.25, chips = 0.03, wear = 0.3}],
	"green": ["paint_green", {tint = "3f6450", streaks = 0.1, grime = 0.4, chips = 0.05, wear = 0.6}],
	"teal": ["paint_teal", {streaks = 0.1, grime = 0.4, chips = 0.06, wear = 0.6}],
	"red": ["paint_red", {tint = "96352a", streaks = 0.1, grime = 0.4, chips = 0.06, wear = 0.6}],
	"blue": ["paint_blue", {tint = "3a5d74", streaks = 0.15, grime = 0.6, chips = 0.2}],
	# Floors, beams and rails: waxed for forty years, so they give some of the lamplight back
	"timber": ["wood_dark", {tint = "7a5a40", roughness = 0.42, grime = 0.55, streaks = 0.1, wear = 0.06, under = "6e4f36"}],
	"tile": ["tile_white", {tint = "cfccb8", streaks = 0.06, grime = 0.35}],
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for id: String in CLEAN:
		var m := WorldMaterials.make(CLEAN[id][0]) as ShaderMaterial
		for key: String in CLEAN[id][1]:
			var value: Variant = CLEAN[id][1][key]
			m.set_shader_parameter(key, Color(value) if value is String else value)
		ResourceSaver.save(m, DIR + id + ".tres")
	quit()
