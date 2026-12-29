extends Node
# Force the material path in the dummy renderer. The camera sheets cover its pixels.

func run() -> Array[String]:
	var bad: Array[String] = []
	for id: String in ["host", "skitter", "spitter", "warden", "stalker"]:
		var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
		add_child(e)
		e.set_physics_process(false)
		var model := e.model
		if model._silent:
			model._own_light()
		if model._emitters.is_empty() or model.wounds.surfaces.is_empty():
			bad.append("%s lost the weak target" % id)
		for mat in model.wounds.surfaces:
			if not mat.get_shader_parameter(&"wounds") is Texture2D:
				bad.append("%s lost the stamp texture" % id)
			if mat.get_shader_parameter(&"mapped") and not mat.get_shader_parameter(&"living") is Texture2D:
				bad.append("%s enabled a missing material mask" % id)
		model._shine(0.1)
		for entry: Array in model._emitters:
			var paint := entry[0] as ShaderMaterial
			var expected: float = entry[1] * 0.1
			if not is_equal_approx(paint.get_shader_parameter(&"energy"), expected):
				bad.append("%s did not dim after death" % id)
			if model.info.get("flow_uv2"):
				var pulse := paint.next_pass as ShaderMaterial
				if not pulse or not is_equal_approx(pulse.get_shader_parameter(&"power"), expected * EnemyModel.FLOW):
					bad.append("%s lost its travelling pulse" % id)
		e.free()
	return bad
