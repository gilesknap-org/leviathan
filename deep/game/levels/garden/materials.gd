extends SceneTree
# Writes this level's materials: run.sh headless --script res://levels/garden/materials.gd

const HERE := "res://levels/garden/"
const FEVER := "res://levels/l4_fever/textures/"

func _init() -> void:
	DirAccess.make_dir_absolute(HERE + "materials")
	_save("skin", "skin", {})
	_save("petal", "bloom", {energy = 0.42, own = 0.75, stray = 0.6})
	_save("lamp", "bloom", {energy = 1.9, own = 0.95, stray = 0.7, swell = 0.03, flutter = 0.02, skin = "fff2e4", dense = "c8a8a0"})
	_save("stalk", "bloom", {energy = 0.16, own = 0.30, stray = 0.3, skin = "b98a92", dense = "5a3448", swell = 0.04})
	_save("rib", "bloom", {energy = 0.14, own = 0.12, stray = 0.2, skin = "eedcc8", dense = "a0808a", swell = 0.03})
	_save("veil", "bloom", {energy = 0.42, own = 0.85, stray = 0.4, scale = 0.2, swell = 0.12, flutter = 0.07})
	_save("polyp", "bloom", {energy = 0.36, own = 0.70, stray = 0.8, scale = 0.7, swell = 0.05, flutter = 0.02})
	_save("grass", "grass", {})
	_save("ribbon", "grass", {sway = 2.2, shine = 1.3})
	_save("paper", "paper", {})
	_save("fish", "fish", {})
	quit()

func _save(id: String, shader: String, over: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + shader + ".gdshader")
	for pair: Array in [["noise", "res://world/textures/noise/noise.webp"], ["veins", FEVER + "veins.webp"], ["tissue", FEVER + "tissue.webp"]]:
		if m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == pair[0]):
			m.set_shader_parameter(pair[0], load(pair[1]))
	for key: String in over:
		m.set_shader_parameter(key, Color(over[key]) if over[key] is String else over[key])
	var err := ResourceSaver.save(m, HERE + "materials/" + id + ".tres")
	if err:
		push_error("%s: %d" % [id, err])
