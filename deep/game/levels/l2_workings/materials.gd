extends SceneTree
# Writes this level's own materials: run.sh headless --script res://levels/l2_workings/materials.gd
# Pale dressed-looking stone for the arches, a redder, wetter wall rock (both on the shared rock shader), and one per sign.

const DIR := "res://levels/l2_workings/materials/"
const SIGNS := "res://levels/l2_workings/textures/signs/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_save("arch", {wall_scale = 0.42, ground_scale = 0.5, wall_tint = "f2e6cc", band_tint = "e3cfa6", ground_tint = "d8ccb4", brightness = 2.5, contrast = 0.8, relief = 0.9})
	_save("red_rock", {wall_tint = "ac8074", band_tint = "c28a64", ground_tint = "b89a8c", brightness = 1.05, relief = 1.35, wet_bias = 0.05,
		gravel = 1.0, tracks = load("res://levels/l2_workings/textures/tracks.webp"), tracks_area = Vector4(-32, -4, 96, 72)})
	# The scanned cliffs (scans.py), in the colours of the rock they lie on
	for face: String in ["cliff_01", "cliff_02"]:
		ResourceSaver.save(WorldMaterials.scan("scan_namaqualand_" + face, {tint = "ac8074", colour = 0.5, brightness = 1.5}), DIR + "scan_red_%s.tres" % face)
	# Loose stones: the big one is this rock itself, with its cracks, for the skin of the scan is too even at that size
	_save("red_boulder_e", {wall_tint = "ac8074", band_tint = "c28a64", ground_tint = "b89a8c", brightness = 1.05, cliff_scale = 0.21, wall_scale = 0.5, relief = 1.6, contrast = 1.15, floor_layer = 0.0, flesh_bias = -1.0})
	for stone: String in ["b", "c", "d"]:
		ResourceSaver.save(WorldMaterials.scan("scan_boulder_" + stone, {tint = "d6b0a2", brightness = 1.2, depth = 1.4}), DIR + "red_boulder_%s.tres" % stone)
	for file in DirAccess.get_files_at(SIGNS):
		if file.ends_with(".webp"):
			var s := StandardMaterial3D.new()
			s.albedo_texture = load(SIGNS + file)
			s.roughness = 0.5
			ResourceSaver.save(s, DIR + file.get_basename() + ".tres")
	quit()

func _save(id: String, over: Dictionary) -> void:
	var m := WorldMaterials.rock(over)
	ResourceSaver.save(m, DIR + id + ".tres")
