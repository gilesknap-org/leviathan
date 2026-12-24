class_name CisternKite extends Node3D
# Kit's kite: red and yellow cloth on two canes, lodged where it fell, its tail of bows hanging down into the light.

const TAIL := 3.4

var _tail: Array[Node3D] = []

func _ready() -> void:
	var cloth := Node3D.new()
	cloth.rotation_degrees = Vector3(-24, 0, 12)
	cloth.position = Vector3(0, 0.62, 0)
	add_child(cloth)
	var top := Vector3(0, 0.62, 0)
	var foot := Vector3(0, -0.78, 0)
	var left := Vector3(-0.5, 0.16, 0.05)
	var right := Vector3(0.5, 0.16, 0.05)
	var mid := Vector3(0, 0.16, -0.05)
	var red := _dye(Color("c8321e"))
	var gold := _dye(Color("f0ac28"))
	_panel(cloth, [top, mid, left], red)
	_panel(cloth, [top, right, mid], gold)
	_panel(cloth, [mid, foot, left], gold)
	_panel(cloth, [mid, right, foot], red)
	var cane := Build.paint("8a6a3c", 0.0, 0.7)
	Build.part(cloth, Build.tube(0.008, 0.008, 1.4, 6), cane, Vector3(0, -0.08, 0.012))
	Build.part(cloth, Build.tube(0.007, 0.007, 1.0, 6), cane, Vector3(0, 0.16, 0.012), Vector3(0, 0, 90))
	# The tail goes out over the edge and down
	var joint: Node3D = cloth
	var from := foot
	for i in 9:
		var next := Node3D.new()
		next.position = from
		joint.add_child(next)
		var step := TAIL / 9.0
		Build.part(next, Build.tube(0.004, 0.004, step, 4), cane, Vector3(0, -step * 0.5, 0))
		var dye := red if i % 2 else gold
		for s: float in [-1.0, 1.0]:
			_panel(next, [Vector3(0, -step, 0), Vector3(s * 0.11, -step + 0.06, 0.02), Vector3(s * 0.11, -step - 0.06, -0.02)], dye)
		_tail.append(next)
		joint = next
		from = Vector3(0, -step, 0)
	_tail[0].rotation_degrees = Vector3(80, 0, -10)
	_tail[3].rotation_degrees = Vector3(-62, 0, 0)

func _dye(tone: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tone
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = tone * 0.5
	m.emission_enabled = true
	m.emission = tone * 0.12
	return m

func _panel(parent: Node3D, points: Array, look: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in points:
		st.add_vertex(p)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = look
	parent.add_child(m)

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in _tail.size():
		if i != 0 and i != 3:
			_tail[i].rotation = Vector3(sin(t * 1.3 - i * 0.7) * 0.07, 0, cos(t * 0.9 - i * 0.6) * 0.09)
