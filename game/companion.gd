extends Node3D

var down := false
var kneel := 0.0
var speed: float = 0.0
var pitch: float = 0.0

const IVORY := Color("f4dfb9")
const TRIM := Color("b8a786")
const PETROL := Color("18505b")
const DARK := Color("0c2834")
const GLASS := Color("071d2b")
const BRASS := Color("b96832")
const AMBER := Color("ff9c32")
const LIGHT := Color("ffcc66", 0.0)
const AQUA := Color("42ffea", 0.0)
const SIDE := Vector3(0, 0, PI / 2)
const FRONT := Vector3(PI / 2, 0, 0)

var _robot := false
var _eyes: Array[Node3D] = []
var _antenna: Node3D
var _hello := 0.0
var _was_visible := false
var _nod := 0.0
var _body: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _paint := ShaderMaterial.new()
var _ball := SphereMesh.new()
var _drum := CylinderMesh.new()
var _block := ArrayMesh.new()
var _parts: Dictionary[Node3D, SurfaceTool] = {}

func setup(role: int) -> void:
	_robot = role == 1
	scale = Vector3.ONE * preload("res://body.gd").SCALE[role]
	_ball.radial_segments = 20
	_ball.rings = 12
	_drum.radial_segments = 16
	_drum.rings = 1
	_block = _beveled_cube()
	# Vertex alpha selects luminous enamel without extra material passes.
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	void fragment() {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = mix(0.22, 0.53, smoothstep(0.0, 0.24, COLOR.r));
		METALLIC = 0.23;
		RIM = .55;
		RIM_TINT = .36;
		EMISSION = COLOR.rgb * (1.0 - COLOR.a) * 2.4;
	}
	"""
	_paint.shader = shader
	_body = _joint(self, Vector3(0, .9, 0))
	_head = _joint(_body, Vector3(0, .72, 0))
	if _robot:
		_surveyor()
	else:
		_diver()
	for side: float in [-1.0, 1.0]:
		_limbs(side)
	for joint: Node3D in _parts:
		var instance := MeshInstance3D.new()
		instance.mesh = _parts[joint].commit()
		instance.material_override = _paint
		joint.add_child(instance)
	_parts.clear()

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = pos
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_parts[pivot] = surface
	return pivot

# Project a subdivided cube onto a smaller box with rounded edges.
func _beveled_cube() -> ArrayMesh:
	var cube := BoxMesh.new()
	cube.subdivide_width = 2
	cube.subdivide_depth = 2
	cube.subdivide_height = 2
	var arrays := cube.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var p := vertices[i]
		for axis in 3:
			if absf(p[axis]) < .4:
				p[axis] = signf(p[axis]) * .37
		var inner := p.clampf(-.37, .37)
		normals[i] = (p - inner).normalized()
		vertices[i] = inner + .13 * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _piece(joint: Node3D, shape: Mesh, color: Color, pos: Vector3, size: Vector3, angles := Vector3.ZERO) -> void:
	var arrays := shape.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var surface := _parts[joint]
	var basis := Basis.from_euler(angles)
	var tint := color.srgb_to_linear()
	# Godot's default cylinder has a height of two units.
	if shape == _drum:
		size.y *= .5
	for i in indices:
		surface.set_color(tint)
		surface.set_normal((basis * (normals[i] / size)).normalized())
		surface.add_vertex(pos + basis * (vertices[i] * size))

func _diver() -> void:
	_piece(_body, _ball, PETROL, Vector3(0,.21,0), Vector3(.47,.66,.34))
	_piece(_body, _block, IVORY, Vector3(0,.35,0), Vector3(.44,.245,.34))
	_piece(_body, _drum, DARK, Vector3(0,.055,0), Vector3(.46,.085,.36))
	_piece(_body, _block, BRASS, Vector3(0,.055,-.18), Vector3(.115,.07,.03))
	_piece(_body, _block, PETROL, Vector3(0,.343,-.18), Vector3(.17,.114,.045))
	_piece(_body, _block, LIGHT, Vector3(0,.355,-.205), Vector3(.105,.022,.01))
	_piece(_body, _block, DARK, Vector3(0,.26,.215), Vector3(.36,.49,.19))
	for s: float in [-1.0, 1.0]:
		var x := .118 * s
		_piece(_body, _block, BRASS, Vector3(x,.32,-.166), Vector3(.046,.335,.032), Vector3(0,0,-s*.14))
		_piece(_body, _ball, IVORY, Vector3(x,.274,.274), Vector3(.154,.49,.155))
		_piece(_body, _drum, IVORY, Vector3(x,.27,.274), Vector3(.155,.32,.155))
		for y: float in [.16,.38]:
			_piece(_body, _drum, PETROL, Vector3(x,y,.274), Vector3(.163,.048,.163))
		_piece(_body, _drum, AMBER, Vector3(x,.46,.274), Vector3(.115,.07,.115))
		_piece(_body, _block, TRIM, Vector3(.207*s,.055,.012), Vector3(.106,.135,.17))
		_piece(_head, _drum, BRASS, Vector3(.19*s,0,0), Vector3(.165,.054,.165), SIDE)
		_piece(_head, _drum, LIGHT, Vector3(.22*s,0,0), Vector3(.08,.009,.08), SIDE)
	_piece(_body, _drum, BRASS, Vector3(0,.49,0), Vector3(.405,.082,.39))
	_piece(_body, _drum, AMBER, Vector3(0,.53,0), Vector3(.43,.052,.415))
	_piece(_head, _ball, IVORY, Vector3.ZERO, Vector3(.412,.425,.422))
	_visor()
	_piece(_head, _block, PETROL, Vector3(0,.012,.203), Vector3(.145,.069,.025))
	_piece(_head, _block, LIGHT, Vector3(0,.01,.218), Vector3(.089,.019,.01))

# Fit a continuous lens and gasket to the helmet rather than intersecting shells.
func _visor() -> void:
	var lens := MeshInstance3D.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("0c3144")
	glass.metallic = 0.68
	glass.roughness = 0.15
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.85
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 20:
		for col in 36:
			var frame := row in [0,19] or col in [0,35]
			var builder := _parts[_head] if frame else surface
			for corner: int in [0,1,2,2,1,3]:
				var a := ((col + (corner & 1))/18.0 - 1.0) * 1.05
				var b := ((row + (corner >> 1))/10.0 - 1.0) * 0.60
				var normal := Vector3(sin(a)*cos(b),sin(b),-cos(a)*cos(b))
				if frame:
					builder.set_color(BRASS.srgb_to_linear())
				builder.set_normal(normal)
				builder.add_vertex(normal*Vector3(.219,.228,.248))
	lens.mesh = surface.commit()
	lens.material_override = glass
	_head.add_child(lens)

func _surveyor() -> void:
	_piece(_body, _block, PETROL, Vector3.ZERO, Vector3(.34,.145,.235))
	_piece(_body, _drum, DARK, Vector3(0,.15,0), Vector3(.165,.29,.165))
	for y: float in [.095,.165,.235]:
		_piece(_body, _drum, AQUA, Vector3(0,y,0), Vector3(.174,.014,.174))
	_piece(_body, _block, PETROL, Vector3(0,.354,0), Vector3(.42,.29,.29))
	_piece(_body, _block, IVORY, Vector3(0,.405,0), Vector3(.495,.176,.324))
	for s: float in [-1.0, 1.0]:
		for layer in 3:
			var diameter: float = [.195,.151,.098][layer]
			var color: Color = [BRASS,DARK,AQUA][layer]
			_piece(_body, _drum, color, Vector3(0,.352,s*(.168+.019*layer)), Vector3(diameter,.025,diameter), FRONT)
	_piece(_body, _drum, DARK, Vector3(0,.55,0), Vector3(.122,.21,.122))
	_piece(_body, _drum, AQUA, Vector3(0,.54,0), Vector3(.13,.026,.13))
	_piece(_head, _block, IVORY, Vector3.ZERO, Vector3(.465,.27,.294))
	_piece(_head, _block, GLASS, Vector3(0,0,-.129), Vector3(.436,.225,.103))
	_piece(_head, _block, PETROL, Vector3(0,0,.146), Vector3(.306,.142,.035))
	for s: float in [-1.0, 1.0]:
		_piece(_head, _drum, PETROL, Vector3(.232*s,0,0), Vector3(.162,.058,.162), SIDE)
		_piece(_head, _drum, AQUA, Vector3(.263*s,0,0), Vector3(.093,.012,.093), SIDE)
		var eye := _joint(_head,Vector3(.095*s,0,-.182))
		_eyes.append(eye)
		_piece(eye, _block, AQUA, Vector3.ZERO, Vector3(.045,.103,.018))
		_piece(_head, _block, AQUA, Vector3(.055*s,0,.166), Vector3(.072,.021,.01))
	_antenna = _joint(_head, Vector3(.15,.112,.06))
	_piece(_antenna, _drum, DARK, Vector3(0,.095,0), Vector3(.018,.19,.018))
	_piece(_antenna, _ball, AQUA, Vector3(0,.19,0), Vector3.ONE*.051)

func acknowledge() -> void:
	_nod = .55

func _limbs(s: float) -> void:
	var arm := _joint(_body, Vector3(.294*s,.404,0))
	var hip := _joint(self, Vector3(.115*s,.9,0))
	var knee := _joint(hip, Vector3(0,-.4,0))
	var foot := _joint(knee, Vector3(0,-.4,0))
	_arms.append(arm)
	_hips.append(hip)
	_knees.append(knee)
	_feet.append(foot)
	if _robot:
		for link: Node3D in [hip,knee,arm]:
			_piece(link, _drum, DARK, Vector3.ZERO, Vector3(.145,.14,.145), SIDE)
			_piece(link, _drum, AQUA, Vector3(.073*s,0,0), Vector3(.069,.012,.069), SIDE)
			_piece(link, _drum, TRIM, Vector3(0,-.196,0), Vector3(.073,.355,.073))
			_piece(link, _block, PETROL, Vector3(0,-.181,0), Vector3(.115,.177,.121))
			_piece(link, _block, IVORY, Vector3(0,-.18,-.057), Vector3(.103,.15,.043))
		_piece(arm, _ball, DARK, Vector3(0,-.36,0), Vector3.ONE*.117)
		_piece(arm, _block, IVORY, Vector3(0,-.464,-.043), Vector3(.13,.204,.141), Vector3(.37,0,0))
		for finger: float in [-1.0,1.0]:
			_piece(arm, _block, DARK, Vector3(0,-.605,-.094+finger*.05), Vector3(.083,.121,.037), Vector3(.35+finger*.18,0,0))
	else:
		_piece(arm, _ball, PETROL, Vector3(0,-.151,0), Vector3(.164,.463,.177))
		_piece(arm, _ball, IVORY, Vector3(0,-.032,0), Vector3(.19,.221,.209))
		_piece(arm, _drum, AMBER, Vector3(0,-.113,0), Vector3(.173,.051,.185))
		_piece(arm, _block, IVORY, Vector3(0,-.42,-.048), Vector3(.151,.246,.167), Vector3(.38,0,0))
		_piece(arm, _drum, BRASS, Vector3(0,-.53,-.094), Vector3(.157,.061,.161), Vector3(.38,0,0))
		_piece(arm, _ball, DARK, Vector3(0,-.612,-.12), Vector3(.14,.184,.152))
		_piece(arm, _ball, PETROL, Vector3(-.052*s,-.599,-.166), Vector3(.076,.117,.08))
		_piece(hip, _ball, PETROL, Vector3(0,-.187,0), Vector3(.208,.565,.246))
		_piece(hip, _block, TRIM, Vector3(.084*s,-.208,.014), Vector3(.068,.158,.164))
		_piece(knee, _ball, DARK, Vector3(0,-.119,0), Vector3(.18,.443,.204))
		_piece(knee, _block, IVORY, Vector3(0,-.027,-.081), Vector3(.158,.157,.094))
		_piece(knee, _drum, AMBER, Vector3(0,-.176,0), Vector3(.184,.046,.207))
		_piece(knee, _block, PETROL, Vector3(0,-.292,0), Vector3(.17,.19,.192))
	_piece(foot, _block, DARK, Vector3(0,-.066,-.046), Vector3(.19,.068,.32))
	_piece(foot, _block, PETROL, Vector3(0,-.008,-.043), Vector3(.18,.121,.291))
	_piece(foot, _block, IVORY, Vector3(0,-.013,-.144), Vector3(.182,.095,.122))

func _process(delta: float) -> void:
	if _head == null:
		return
	if visible and not _was_visible and not down:
		_hello = 2.2
	_was_visible = visible
	_time += delta
	_hello = maxf(0,_hello-delta)
	_nod = maxf(0,_nod-delta)
	_stride = move_toward(_stride, clampf(absf(speed)/1.65,0,1), delta*5)
	_phase += delta * clampf(absf(speed)*5.4/scale.y, 4, 19 if _robot else 14)
	var breath := sin(_time*2.3) * (1.0-_stride)
	var reach := .275 * _stride
	var step := sin(_phase)
	kneel = move_toward(kneel,1.0 if down else 0.0,delta*2.0)
	var drop := .44*kneel + .8 - sqrt(.64 - reach*reach*step*step)
	_body.position.y = .9 - drop + .006*breath
	_body.rotation.x = -0.68*kneel
	_body.rotation.y = .095*step*_stride
	_body.rotation.z = .028*cos(_phase)*_stride
	_head.rotation.x = lerpf(clampf(pitch,-.84,.84),-.6,kneel) + .018*breath
	_head.rotation.y = -.075*step*_stride + .055*sin(_time*1.35)*(1.0-_stride)
	var idle := (1.0-_stride)*(1.0-kneel)
	var greeting := smoothstep(0,.4,_hello)*smoothstep(0,.42,2.2-_hello)*idle
	_head.rotation.x -= .2*sin(PI*_nod/.55)*(1-kneel)
	_head.rotation.z = .14*greeting
	if _robot:
		# Two short eyelid movements in a longer irregular cycle.
		var cycle := fmod(_time,8.7)
		var blink := minf(absf(cycle-2.4),minf(absf(cycle-6.2),absf(cycle-6.5)))
		for eye in _eyes:
			eye.scale.y = lerpf(.1,1.0,smoothstep(0,.096,blink))*(1.0-.88*kneel)
			eye.position.y = .014*sin(_time*1.4)*idle
		_antenna.rotation.z = -.23+.075*sin(_phase)*_stride+.13*greeting*sin(_time*10)
		_antenna.rotation.x = .1*sin(_time*2.3)-.35*kneel
	for i in 2:
		var s := float(i*2-1)
		var forward := s*step*reach
		var lift := maxf(0,s*cos(_phase)) * .115 * _stride
		var down := .8 - drop - lift
		# Equal-length links form an isosceles triangle to the ankle.
		var bend := acos(clampf(Vector2(forward,down).length()/.8,0,1))
		_hips[i].position.y = .9 - drop
		_hips[i].rotation.x = atan2(forward,down) + bend
		_knees[i].rotation.x = -2*bend
		_feet[i].rotation.x = -_hips[i].rotation.x + 2*bend
		_arms[i].rotation.x = -s*step*_stride*.51 + .032*breath
		_arms[i].rotation.z = s*(.075+.026*breath)
		if i == 1:
			_arms[i].rotation.z += greeting*(2.28+.27*sin(10*_hello))
			_arms[i].rotation.x += greeting*.29
