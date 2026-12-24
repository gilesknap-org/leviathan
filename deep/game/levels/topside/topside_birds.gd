class_name TopsideBirds extends Node3D
# Gulls over the cliffs, and the puffins on the north shoulder, who do not hold with being walked up to.

const FLOCKS := [[Vector3(96, 24, 20), 46.0, 34], [Vector3(60, 52, -100), 30.0, 16], [Vector3(-70, 40, -30), 60.0, 30], [Vector3(-4, 74, 14), 34.0, 14], [Vector3(30, 34, -140), 34.0, 24], [Vector3(20, 40, 128), 44.0, 20], [Vector3(160, 14, 40), 70.0, 26]]

var _looks: Array[ShaderMaterial] = []
var _alarm := 0.0
var _puffins: Array[Node3D] = []
var _wait := 3.0

func _ready() -> void:
	var bird := _bird()
	for f: Array in FLOCKS:
		var look := ShaderMaterial.new()
		look.shader = load("res://levels/topside/shaders/bird.gdshader")
		look.set_shader_parameter(&"middle", f[0])
		look.set_shader_parameter(&"spread", f[1])
		_looks.append(look)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = bird
		mm.instance_count = f[2]
		var rng := RandomNumberGenerator.new()
		rng.seed = _looks.size() * 77
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, rng.randf_range(-7, 9), 0)))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.position = f[0]
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-100, -30, -100), Vector3(200, 90, 200))
		add_child(node)

## Everything on the island goes up at once.
func startle(how_long := 6.0) -> void:
	TopsideSound.flat("gulls_up", self, -4.0, &"Sfx", false)
	var t := create_tween()
	t.tween_method(_set_alarm, _alarm, 1.0, 1.2)
	t.tween_interval(how_long)
	t.tween_method(_set_alarm, 1.0, 0.0, 9.0).set_trans(Tween.TRANS_SINE)

func _set_alarm(v: float) -> void:
	_alarm = v
	for l in _looks:
		l.set_shader_parameter(&"alarm", v)

func settle_puffins(ground: Callable) -> void:
	for i in 11:
		var x := 33.0 + sin(i * 2.7) * 8.0
		var z := -120.0 + cos(i * 4.1) * 3.6
		var p := _puffin()
		p.position = Vector3(x, ground.call(x, z), z)
		p.rotation.y = i * 1.9
		add_child(p)
		_puffins.append(p)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	_wait -= delta
	if _wait < 0.0:
		_wait = randf_range(5.0, 13.0)
		var f: Array = FLOCKS.pick_random()
		var gull := TopsideSound.once("gull_%d" % randi_range(1, 3), self, -3.0, 16.0, randf_range(0.92, 1.1))
		if gull:
			gull.global_position = cam.global_position.lerp(f[0], 0.7)
	var t := Time.get_ticks_msec() / 1000.0
	for p in _puffins:
		if not p.visible:
			continue
		var d := p.global_position.distance_to(cam.global_position)
		if d > 60.0:
			continue
		var head: Node3D = p.get_child(0)
		head.rotation.y = lerp_angle(head.rotation.y, sin(t * 0.9 + p.rotation.y * 5.0) * 0.9 if fmod(t + p.rotation.y, 3.0) > 1.2 else 0.0, 6.0 * delta)
		if d < 4.2 and not p.has_meta(&"off"):
			_fly(p, cam.global_position)

## Straight off the edge, wings going like a clockwork toy. It comes back when you have gone.
func _fly(p: Node3D, from: Vector3) -> void:
	p.set_meta(&"off", true)
	var home := p.position
	var away := (p.global_position - from).slide(Vector3.UP).normalized() * 24.0 + Vector3(0, 0, -34)
	p.look_at(p.global_position + away, Vector3.UP)
	TopsideSound.once("puffin", p, 0.0, 5.0, randf_range(0.9, 1.15))
	var t := create_tween()
	t.tween_property(p, "position", home + away * 0.35 + Vector3.UP * 1.4, 1.1).set_ease(Tween.EASE_IN)
	t.tween_property(p, "position", home + away * 2.0 - Vector3.UP * 14.0, 3.4)
	t.tween_callback(p.hide)
	t.tween_interval(40.0)
	t.tween_callback(func() -> void:
		p.position = home
		p.show()
		p.remove_meta(&"off"))

func _bird() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color("f2efe6")
	var grey := Color("9aa3aa")
	var black := Color("20232a")
	for s: float in [-1.0, 1.0]:
		var root := [Vector3(0.05 * s, 0, -0.16), Vector3(0.05 * s, 0, 0.12)]
		var wrist := [Vector3(0.36 * s, 0.03, -0.20), Vector3(0.34 * s, 0.03, 0.03)]
		var tip := Vector3(0.74 * s, 0, 0.02)
		for tri: Array in [[root[0], wrist[0], root[1], grey], [root[1], wrist[0], wrist[1], grey], [wrist[0], tip, wrist[1], black.lerp(grey, 0.35)]]:
			for v: Vector3 in tri.slice(0, 3):
				st.set_color(tri[3])
				st.set_uv(Vector2(clampf(absf(v.x) / 0.74, 0, 1), 0))
				st.add_vertex(v)
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var r := 0.07
		for v: Vector3 in [Vector3(0, 0, -0.34), Vector3(cos(a) * r, sin(a) * r, -0.08), Vector3(cos(b) * r, sin(b) * r, -0.08), Vector3(cos(a) * r, sin(a) * r, -0.08), Vector3(0, 0.01, 0.34), Vector3(cos(b) * r, sin(b) * r, -0.08)]:
			st.set_color(white)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
	return st.commit()

func _puffin() -> Node3D:
	var p := Node3D.new()
	var head := Node3D.new()
	head.position.y = 0.27
	p.add_child(head)
	for part: Array in [[p, Vector3(0, 0.15, 0), Vector3(0.075, 0.13, 0.085), "16181d"], [p, Vector3(0, 0.14, -0.03), Vector3(0.06, 0.11, 0.07), "f4f1e8"], [head, Vector3.ZERO, Vector3(0.05, 0.05, 0.055), "16181d"],
			[head, Vector3(0.022, 0, -0.012), Vector3(0.035, 0.036, 0.04), "e9e6de"], [head, Vector3(-0.022, 0, -0.012), Vector3(0.035, 0.036, 0.04), "e9e6de"], [head, Vector3(0, -0.008, -0.07), Vector3(0.012, 0.028, 0.045), "f2632a"],
			[p, Vector3(0.03, 0.02, -0.01), Vector3(0.018, 0.03, 0.03), "f2632a"], [p, Vector3(-0.03, 0.02, -0.01), Vector3(0.018, 0.03, 0.03), "f2632a"]]:
		var m := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 10
		ball.rings = 5
		m.mesh = ball
		m.scale = part[2]
		m.position = part[1]
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(part[3])
		paint.roughness = 0.8
		m.material_override = paint
		m.visibility_range_end = 70.0
		(part[0] as Node3D).add_child(m)
	return p
