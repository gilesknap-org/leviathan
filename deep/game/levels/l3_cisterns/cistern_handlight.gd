class_name CisternHandlight extends Node3D
# Threads of light in the wall, gathered round the place where her hand still rests. Faces -Z.

@export var size := 1.5

func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := MeshInstance3D.new()
	m.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = load("res://levels/l3_cisterns/handlight.gdshader")
	mat.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var glow := OmniLight3D.new()
	glow.light_color = Color("38b4ff")
	glow.light_energy = 0.7
	glow.omni_range = 2.6
	glow.position.z = -0.5
	add_child(glow)
