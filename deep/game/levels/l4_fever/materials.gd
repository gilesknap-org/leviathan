extends SceneTree
# Writes this level's materials: run.sh headless --script res://levels/l4_fever/materials.gd

const HERE := "res://levels/l4_fever/"

func _init() -> void:
	_save("tissue", "tissue", {})
	_save("veil", "membrane", {energy = 1.7, lamp = "ff5c48"})
	_save("lamp", "membrane", {energy = 4.0, swell = 0.04, scale = 0.5, relief = 0.5, lamp = "5aa8ff", dense = "20345c", skin = "a8c4e0"})
	_save("rib", "membrane", {energy = 0.12, current = 0.15, skin = "d8c4ae", dense = "7a5a50", scale = 0.4, relief = 0.5})
	_save("vessel", "membrane", {energy = 0.12, current = 0.10, skin = "5c2434", dense = "1e0c1c", scale = 0.3, swell = 0.08})
	_save("sick", "membrane", {energy = 0.8, skin = "2a1236", dense = "0a0512", scale = 0.35, swell = 0.05, sick_mask = 1.0})
	_save("sicklamp", "membrane", {energy = 3.6, swell = 0.04, scale = 0.5, relief = 0.5, lamp = "5aa8ff", dense = "3a1020", skin = "a8c4e0", sick_mask = 1.0})
	_save("blood", "blood", {})
	_save("cilia", "cilia", {})
	_save("cilia_sick", "cilia", {sick_mask = 1.0})
	# The Garden's colours, seen only through the tear at the end
	for bloom: Array in [["coral", "ff6a50", "7a3040"], ["gold", "ffb84a", "7a5a28"], ["sea", "48e0b0", "1e5a58"], ["violet", "9a78ff", "3a2c78"]]:
		_save("bloom_" + bloom[0], "membrane", {energy = 1.15, lamp = bloom[1], dense = bloom[2], skin = "d8b8b0", scale = 0.4, relief = 0.5, swell = 0.10})
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("dcebff") * 3.0
	sky.disable_fog = true
	ResourceSaver.save(sky, HERE + "materials/sky.tres")
	for file in DirAccess.get_files_at(HERE + "textures/signs/"):
		if file.ends_with(".webp"):
			var sign_ := StandardMaterial3D.new()
			sign_.albedo_texture = load(HERE + "textures/signs/" + file)
			sign_.roughness = 0.5
			ResourceSaver.save(sign_, HERE + "materials/" + file.get_basename() + ".tres")
	quit()

func _save(id: String, shader: String, over: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + shader + ".gdshader")
	m.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	m.set_shader_parameter("veins", load(HERE + "textures/veins.webp"))
	m.set_shader_parameter("tissue", load(HERE + "textures/tissue.webp"))
	for key: String in over:
		m.set_shader_parameter(key, Color(over[key]) if over[key] is String else over[key])
	var err := ResourceSaver.save(m, HERE + "materials/" + id + ".tres")
	if err:
		push_error("%s: %d" % [id, err])
