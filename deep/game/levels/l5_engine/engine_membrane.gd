class_name EngineMembrane extends StaticBody3D
# The skin between one place and the next. It parts for a touch, on the next beat, and stays open.

signal opened

@export var half_width := 2.6
@export var half_height := 2.9
## Opens by itself when this is set. Empty: opens when the player comes close.
@export var opens_on := &""
@export var flag := &""
## Which way the green place lies, 1 or -1 along Z.
@export var garden_side := 1.0

var _mat := ShaderMaterial.new()
var _shape := CollisionShape3D.new()
var _going := false

func _ready() -> void:
	var half := Vector2(half_width, half_height)
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"flesh")
	add_to_group(&"nav_ignore")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 96
	var h := 20
	for j in h + 1:
		for i in w + 1:
			st.set_uv(Vector2(float(i) / w, float(j) / h))
			st.add_vertex(Vector3(half.x, half.y, 0))
	for j in h:
		for i in w:
			var a := j * (w + 1) + i
			for k: int in [a, a + 1, a + w + 1, a + 1, a + w + 2, a + w + 1]:
				st.add_index(k)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.custom_aabb = AABB(Vector3(-half.x, -half.y, -1), Vector3(half.x * 2, half.y * 2, 2))
	_mat.shader = load("res://levels/l5_engine/membrane.gdshader")
	_mat.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	_mat.set_shader_parameter("garden", garden_side)
	m.material_override = _mat
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2, half.y * 2, 0.7)
	_shape.shape = box
	add_child(_shape)
	if (flag and Game.flag(flag)) or (opens_on and Game.flag(opens_on)):
		_going = true
		_mat.set_shader_parameter("open", 1.0)
		_shape.disabled = true

func _process(_delta: float) -> void:
	if _going:
		return
	if opens_on:
		if Game.flag(opens_on):
			part(false)
		return
	var level := Game.level as Level
	if level and level.player and level.player.global_position.distance_to(global_position) < 3.6:
		part(true)

## on_beat: wait for the next thump, so that she seems to open it.
func part(on_beat: bool) -> void:
	_going = true
	Sfx.play(&"brood_idle", global_position, -14.0, 1.5)
	if on_beat and WorldFx.current.beating:
		if WorldFx.current.interval - WorldFx.current.since > 5.0:
			WorldFx.current.since = WorldFx.current.interval - 5.0
		var beat := WorldFx.current.beat
		await beat
	var t := create_tween()
	t.tween_method(func(v: float) -> void: _mat.set_shader_parameter("open", v), 0.0, 1.0, 3.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(1.9, false).timeout
	_shape.disabled = true
	if flag:
		Game.set_flag(flag)
	opened.emit()
