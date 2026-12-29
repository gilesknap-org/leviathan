extends Node

# All copies should use the same imported materials and still have independent
# expression weights. A new face must never change the original recording.
func run() -> Array[String]:
	var bad: Array[String] = []
	for who: String in ["olwen", "kit", "lamb", "dobbs", "anselm"]:
		var source := load(SurvivorBody.model_path(who)) as PackedScene
		var model := source.instantiate()
		var other := source.instantiate()
		add_child(model)
		add_child(other)
		var face := model.find_child(who + "_head", true, false) as MeshInstance3D
		var copy := other.find_child(who + "_head", true, false) as MeshInstance3D
		var skin := face.get_active_material(0) as ShaderMaterial
		if not skin or not skin.get_shader_parameter(&"anatomy") or skin != copy.get_active_material(0):
			bad.append(who + " face map missing or duplicated")
		var lips := Lips.give(model, who)
		var blink := face.find_blend_shape_by_name(&"blink_l")
		var eye := face.find_blend_shape_by_name(&"eyes_wide")
		face.set_blend_shape_value(blink, 0.0)
		lips._over()
		if face.get_blend_shape_value(blink) < 0.01:
			bad.append(who + " eyelids did not settle")
		face.set_blend_shape_value(blink, 1.0)
		lips._over()
		if face.get_blend_shape_value(blink) < 0.99 or copy.get_blend_shape_value(blink) > 0.9:
			bad.append(who + " blink lost or coupled to second actor")
		face.set_blend_shape_value(blink, 0.0)
		face.set_blend_shape_value(eye, 1.0)
		lips._over()
		if face.get_blend_shape_value(blink) > 0.01:
			bad.append(who + " startle was overridden")
		face.set_blend_shape_value(eye, 0.0)
		var previous := Story.in_cutscene
		Story.in_cutscene = true
		lips._over()
		Story.in_cutscene = previous
		if face.get_blend_shape_value(blink) > 0.001:
			bad.append(who + " resting lids changed a cutscene")
		var motion := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SurvivorBody.model_path(who).get_basename() + ".json"))
		for key in info:
			if info[key] is Dictionary and info[key].has("length"):
				if not motion.has_animation(key) or absf(motion.get_animation(key).length - float(info[key].length)) > 0.04:
					bad.append(who + " changed clip " + key)
		model.free()
		other.free()
	for i in 2:
		var suit := CoopSuit.body(i)
		var actor := suit.model()
		add_child(actor)
		var who := CoopSuit.WHO[i]
		var visor := actor.find_child(who + "_visor", true, false) as MeshInstance3D
		var metal := actor.find_child(who + "_helmet", true, false) as MeshInstance3D
		for window: MeshInstance3D in [metal, visor]:
			var mesh := window.mesh as ArrayMesh
			var old := 1800 if window == metal else 171
			if mesh.get_surface_count() != 1 or mesh.surface_get_array_len(0) <= old:
				bad.append("missing rounded porthole " + window.name)
		var glass := visor.get_active_material(0) as ShaderMaterial
		if not glass or not glass.get_shader_parameter(&"glass"):
			bad.append("missing sealed visor " + who)
		var lens := actor.find_child(who + "_lens", true, false) as MeshInstance3D
		for on: bool in [true, false]:
			suit.lit(on)
			if suit.lamp.visible != on or (lens.material_override as StandardMaterial3D).emission_enabled != on:
				bad.append(who + " lost the co-op lamp")
		actor.free()
	var robot := SurvivorBody.make(&"tully")
	add_child(robot)
	var body := robot.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var paint := body.get_active_material(0) as ShaderMaterial
	if not paint or not paint.get_shader_parameter(&"glow") or paint.get_shader_parameter(&"energy") <= 0.0:
		bad.append("Tully lost the camera eye")
	robot.free()
	var seated := (load("res://models/people/vance.glb") as PackedScene).instantiate()
	var head := seated.find_child("vance_head", true, false) as MeshInstance3D
	var skin := head.get_active_material(0) as ShaderMaterial
	if not skin or not skin.get_shader_parameter(&"still") or not skin.get_shader_parameter(&"anatomy"):
		bad.append("missing seated portrait or closed lids")
	if not seated.find_children("*", "AnimationPlayer", true, false).is_empty():
		bad.append("unexpected animation on the seated figure")
	seated.free()
	return bad
