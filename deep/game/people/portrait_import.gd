@tool
extends EditorScenePostImport
# Apply to the shared model once, including actors instantiated directly by a cutscene.
const IRIS := {
	"olwen": Vector3(0.090, 0.070, 0.034), "kit": Vector3(0.070, 0.045, 0.024),
	"lamb": Vector3(0.075, 0.105, 0.125), "dobbs": Vector3(0.052, 0.036, 0.022),
	"anselm": Vector3(0.060, 0.085, 0.060), "vance": Vector3(0.065, 0.048, 0.026),
}

func _post_import(scene: Node) -> Object:
	var who := get_source_file().get_file().get_basename()
	var materials := {}
	if who in ["marlow", "moss"]:
		preload("res://people/porthole.gd").finish(scene, who)
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if (who == "kit" and node.name.ends_with("_hair")) or (who == "anselm" and node.name.ends_with("_beard")):
			# Shadow maps turn the subpixel strands into dots on the forehead.
			# The head still casts its normal shadow.
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in node.mesh.get_surface_count():
			var base := node.mesh.surface_get_material(i) as StandardMaterial3D
			if not base:
				continue
			var kind := _part(who, node.name, base.resource_name)
			if kind.is_empty():
				continue
			var key := [base, kind]
			if not materials.has(key):
				materials[key] = _paint(who, kind, base)
			node.mesh.surface_set_material(i, materials[key])
	return scene

func _part(who: String, piece: String, atlas: String) -> String:
	if piece in ["olwen_ladle", "kit_tube", "dobbs_headphones"]:
		return ""
	if who == "tully":
		return "diving"
	if who in ["marlow", "moss"]:
		if piece.ends_with("_visor"):
			return "visor"
		if atlas == who:
			return "wardrobe"
		return "diving" if atlas == who + "_2" else ""
	if atlas in [who + "_2", "vance_hands"]:
		return "head" if piece.ends_with("_head") else "hands"
	if atlas in [who, "vance_home"] or (piece.ends_with("_headgear") and atlas == who + "_3"):
		return "wardrobe"
	if who == "kit" and piece.ends_with("_head") and atlas == who + "_3":
		return "brows"
	if who in ["anselm", "dobbs"] and atlas == who + "_3":
		if (who == "anselm" and piece.ends_with("_beard")) or piece.ends_with("_hair"):
			return "roots"
	if atlas == who + "_4":
		return "beard" if piece.ends_with("_beard") and who == "anselm" else "hair"
	return ""

func _paint(who: String, part: String, base: StandardMaterial3D) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.resource_name = base.resource_name
	var shader := "portrait" if part in ["hands", "head"] else part
	if part in ["brows", "roots", "beard"]:
		shader = "hair"
	if part == "visor":
		shader = "diving"
	paint.shader = load("res://people/%s.gdshader" % shader)
	if part == "wardrobe" and who == "lamb":
		paint.set_shader_parameter(&"pinstripe", true)
	if who == "anselm" and part in ["roots", "beard"]:
		paint.set_shader_parameter(&"beard", true)
	if part == "brows":
		paint.set_shader_parameter(&"brows", true)
	paint.set_shader_parameter(&"pigment", base.albedo_texture)
	if shader == "diving":
		paint.set_shader_parameter(&"glass", part == "visor")
		paint.set_shader_parameter(&"surface", base.roughness_texture)
		if base.normal_enabled:
			paint.set_shader_parameter(&"relief", base.normal_texture)
		if base.emission_enabled:
			paint.set_shader_parameter(&"glow", base.emission_texture)
			paint.set_shader_parameter(&"bulb", base.emission)
			paint.set_shader_parameter(&"energy", base.emission_energy_multiplier)
		return paint
	paint.set_shader_parameter(&"tint", base.albedo_color)
	paint.set_shader_parameter(&"relief", base.normal_texture)
	paint.set_shader_parameter(&"surface", base.roughness_texture)
	paint.set_shader_parameter(&"rough", base.roughness)
	if who == "vance":
		if part == "wardrobe":
			paint.set_shader_parameter(&"kit_cloth", true)
		elif part in ["head", "hands"]:
			paint.set_shader_parameter(&"still", true)
	if part == "roots":
		paint.set_shader_parameter(&"hairline", load("res://models/people/%s_hairline.png" % who))
		paint.set_shader_parameter(&"roots", true)
	if part == "wardrobe" and base.resource_name in [who, "vance_home"]:
		paint.set_shader_parameter(&"tailoring", load("res://models/people/%s_tailoring.png" % who))
		paint.set_shader_parameter(&"tailored", true)
	if part == "head":
		paint.set_shader_parameter(&"anatomy", load("res://models/people/%s_detail.png" % who))
		paint.set_shader_parameter(&"iris", IRIS[who])
		if who in ["olwen", "kit"]:
			paint.set_shader_parameter(&"upper_lid", 0.06)
		paint.set_shader_parameter(&"mapped", true)
	if part == "hands":
		paint.set_shader_parameter(&"hands", true)
	return paint
