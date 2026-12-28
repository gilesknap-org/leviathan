class_name HeightsCabinet extends Node3D
# The live part of an arcade cabinet: the screen wakes as you pass, and says something when you press it.

@export var game := 0
@export var tint := Color("5ad1ff")
@export var says := ""
var lit := 0.0
var _mat: ShaderMaterial
var _glow := OmniLight3D.new()
var _use: Interactable

func _ready() -> void:
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.52, 0.42)
	q.mesh = mesh
	q.rotation_degrees = Vector3(-14, 180, 0)
	_mat = ShaderMaterial.new()
	_mat.shader = load(HeightsParts.PATH + "shaders/screen.gdshader")
	_mat.set_shader_parameter(&"game", game)
	_mat.set_shader_parameter(&"tint", tint)
	q.material_override = _mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	_glow.light_color = tint
	_glow.omni_range = 2.8
	_glow.position = Vector3(0, 0, -0.5)
	_glow.light_energy = 0.0
	add_child(_glow)
	if says:
		_use = Interactable.new()
		_use.name = "Use"
		_use.verb = "Insert nothing"
		_use.used.connect(func(_p: Player) -> void:
			HeightsParts.share(self, "cabinet", randf_range(0.9, 1.2))
			Game.toast.emit(says, &""))
		add_child(_use)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var near := cam.global_position.distance_to(global_position) < 4.2
	var was := lit
	lit = move_toward(lit, 1.0 if near else 0.12, delta * (3.0 if near else 0.8))
	if near and was < 0.2 and lit >= 0.2:
		HeightsParts.play(self, "cabinet", Vector3.ZERO, -12.0, 0.8 + 0.13 * game, 12.0)
	_mat.set_shader_parameter(&"lit", lit)
	_glow.light_energy = lit * 0.9
	_glow.visible = lit > 0.15
