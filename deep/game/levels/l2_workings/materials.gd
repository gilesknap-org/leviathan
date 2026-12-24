extends SceneTree
# Writes this level's own materials: run.sh headless --script res://levels/l2_workings/materials.gd
# Pale dressed-looking stone for the arches, a redder, wetter wall rock (both on the shared rock shader), and one per sign.

const DIR := "res://levels/l2_workings/materials/"
const SIGNS := "res://levels/l2_workings/textures/signs/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_save("arch", {wall_scale = 0.42, ground_scale = 0.5, wall_tint = "f2e6cc", band_tint = "e3cfa6", ground_tint = "d8ccb4", brightness = 2.5, contrast = 0.8, relief = 0.9})
	_save("red_rock", {wall_tint = "b98a80", band_tint = "d49a78", ground_tint = "b89a8c", brightness = 1.9, relief = 1.35, wet_bias = 0.05})
	for file in DirAccess.get_files_at(SIGNS):
		if file.ends_with(".webp"):
			var s := StandardMaterial3D.new()
			s.albedo_texture = load(SIGNS + file)
			s.roughness = 0.5
			ResourceSaver.save(s, DIR + file.get_basename() + ".tres")
	quit()

func _save(id: String, over: Dictionary) -> void:
	var m := WorldMaterials._shader("rock.gdshader", {noise = WorldMaterials._tex("noise/noise.webp"), wall_albedo = WorldMaterials._tex("rock_strata/albedo.webp"),
		wall_nrh = WorldMaterials._tex("rock_strata/nrh.webp"), ground_albedo = WorldMaterials._tex("rock_ground/albedo.webp"), ground_nrh = WorldMaterials._tex("rock_ground/nrh.webp"),
		flesh_albedo = WorldMaterials._tex("flesh/albedo.webp"), flesh_nrh = WorldMaterials._tex("flesh/nrh.webp")}.merged(over))
	ResourceSaver.save(m, DIR + id + ".tres")
