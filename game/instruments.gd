extends Node3D

const Patina = preload("res://patina.gd")
const AXLE := Vector3(0,1.48,0)
const FACE := Basis(Vector3.RIGHT,PI/2)

var gimbals: Array[MeshInstance3D] = []
var orbs: Array[MeshInstance3D] = []
var sounders: Array[AudioStreamPlayer3D] = []
var palette := [Color("ffb058"), Color("43f4db")]
var time := 0.0
var _cases: Array[MeshInstance3D] = []
var _travel := 0.0
var _hands: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _spark := PackedFloat32Array([0.,0.])
var _lathe := {}
var _profiles := {}
var _box := BoxMesh.new()
var _gem := SphereMesh.new()
var _brass := _finish(Color("e1a855"), .76)
var _bright := _finish(Color("ffdc98"), .62)
var _enamel := _finish(Color("123040"), .32)
var _oxide := _finish(Color("24686b"), .53)
var _signal: StandardMaterial3D

func _finish(color: Color, metal: float, glow := 0.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = .27
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	elif metal > .5:
		Patina.apply(mat,Patina.BRONZE)
	return mat

# Batch the turned profiles, inlays and relief into one surface per metal.
func _stamp(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, frame := Basis.IDENTITY) -> void:
	if not _lathe.has(mat):
		_lathe[mat] = SurfaceTool.new()
	# append_from rotates normals correctly but scales them like positions.
	# Bake each stretched profile once, leaving only rigid motion to the lathe.
	if size != Vector3.ONE:
		var key := [mesh,size]
		if not _profiles.has(key):
			var arrays := mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for i in vertices.size():
				vertices[i] *= size
				normals[i] = (normals[i]/size).normalized()
				var offset := 4*i
				var tangent := Vector3(tangents[offset],tangents[offset+1],tangents[offset+2])
				tangent = (tangent*size).normalized()
				for axis in 3:
					tangents[offset+axis] = tangent[axis]
			arrays[Mesh.ARRAY_TANGENT] = tangents
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			var profile := ArrayMesh.new()
			profile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			_profiles[key] = profile
		mesh = _profiles[key]
	_lathe[mat].append_from(mesh,0,Transform3D(frame,p))

func _cast(center: Vector3) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for mat: Material in _lathe:
		_lathe[mat].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1, mat)
	_lathe.clear()
	_profiles.clear()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = center
	add_child(node)
	return node

func _hoop(center: Vector3, radius: float, wire: float, mat: Material, frame := FACE) -> void:
	var hoop := TorusMesh.new()
	hoop.rings = 80
	hoop.ring_segments = 8
	hoop.inner_radius = radius-wire
	hoop.outer_radius = radius+wire
	_stamp(hoop,mat,center,Vector3.ONE,frame)

func _turn(bottom: float, top: float, y: float, h: float, mat: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = h
	cylinder.radial_segments = 48
	_stamp(cylinder,mat,Vector3.UP*y,Vector3.ONE)

func _foot() -> void:
	_turn(.47,.43,.055,.09,_enamel)
	_turn(.42,.36,.13,.07,_brass)
	_turn(.33,.176,.41,.51,_enamel)
	_turn(.176,.27,.738,.15,_oxide)
	_turn(.27,.20,.845,.065,_brass)
	for pair in [[.45,.056],[.353,.17],[.306,.21],[.192,.62],[.187,.664],[.263,.814]]:
		_hoop(Vector3.UP*pair[1],pair[0],.015,_bright,Basis.IDENTITY)
	_hoop(Vector3.UP*.107,.422,.012,_signal,Basis.IDENTITY)
	_hoop(Vector3.UP*.70,.207,.012,_signal,Basis.IDENTITY)
	for n in 16:
		var frame := Basis(Vector3.UP,n*TAU/16)
		var rib := frame * Basis(Vector3.RIGHT,-.294)
		_stamp(_box,_brass,frame*Vector3(0,.411,.254),Vector3(.031,.496,.034),rib)
		_stamp(_box,_signal if n%4 == 0 else _bright,frame*Vector3(0,.406,.273),Vector3(.012,.31,.006),rib)
		_stamp(_gem,_bright,frame*Vector3(0,.133,.394),Vector3.ONE*.035)

func _socket() -> void:
	# The dial is embedded in the landing, beyond the bell's shadow.
	for r in [.54,.745,.783,.98]:
		_hoop(Vector3.UP*.004,r,.009,_brass,Basis.IDENTITY)
	for n in 96:
		var frame := Basis(Vector3.UP,n*TAU/96)
		var size := .161 if n%8 == 0 else (.084 if n%2 == 0 else .042)
		_stamp(_box,_signal if n%8 == 0 else _bright,frame*Vector3(0,.009,.95-.5*size),Vector3(.016,.009,size),frame)

func _dial() -> void:
	_hoop(AXLE,.591,.066,_enamel)
	_hoop(AXLE,.528,.012,_signal)
	_hoop(AXLE,.66,.012,_brass)
	for side: int in [-1,1]:
		_hoop(AXLE+Vector3.BACK*.049*side,.552,.01,_bright)
		_hoop(AXLE+Vector3.BACK*.049*side,.63,.01,_brass)
		_hoop(AXLE+Vector3.BACK*.067*side,.578,.003,_signal)
	for n in 120:
		var frame := Basis(Vector3.FORWARD,n*TAU/120)
		var axis := frame.y
		if n%10 == 0:
			_stamp(_box,_brass,AXLE+axis*.59,Vector3(.066,.165,.145),frame)
			_stamp(_gem,_signal,AXLE+axis*.6,Vector3(.042,.08,.174),frame)
			_stamp(_gem,_bright,AXLE+axis*.695,Vector3(.021,.085,.025),frame)
		else:
			var height := .043 if n%5 == 0 else .022
			_stamp(_box,_bright,AXLE+axis*.603,Vector3(.009,height,.138),frame)
	# Tuning forks grow out of the foot and grasp the axle on both sides.
	for side: int in [-1,1]:
		var join := AXLE+Vector3.RIGHT*side*.683
		_stamp(_gem,_brass,join,Vector3(.15,.18,.18))
		_stamp(_gem,_enamel,join,Vector3(.107,.124,.218))
		_stamp(_gem,_signal,join,Vector3(.051,.051,.231))
		for j in 2:
			var start := Vector3(.15*side,.18+j*.09,0)
			var end := Vector3(.68*side,1.45,0)
			var last := start
			for k in range(1,19):
				var t := k/18.
				var p := start.lerp(end,t)+Vector3(side*(.30-.107*j),-.16,0)*sin(t*PI)
				var aim := Basis(Quaternion(Vector3.UP,(p-last).normalized()))
				_stamp(_box,_brass if j == 0 else _bright,(last+p)*.5,Vector3(.041-j*.022,p.distance_to(last)+.006,.068-j*.044),aim)
				last = p

func _movement(i: int, center: Vector3) -> void:
	_hoop(Vector3.ZERO,.441,.017,_brass)
	_hoop(Vector3.ZERO,.418,.006,_signal)
	for n in 36:
		var frame := Basis(Vector3.FORWARD,n*TAU/36)
		_stamp(_gem,_bright,frame.y*.463,Vector3.ONE*(.034 if n%3 == 0 else .015))
	gimbals.append(_cast(center))
	_hoop(Vector3.ZERO,.325,.006,_bright)
	for n in 3+i:
		var frame := Basis(Vector3.FORWARD,n*TAU/(3+i))
		_stamp(_gem,_brass,frame.y*.325,Vector3(.055,.118,.062),frame)
		_stamp(_gem,_signal,frame.y*.325,Vector3(.032,.075,.082),frame)
	_hands.append(_cast(center))

func build(pads: Array) -> void:
	_gem.radial_segments = 12
	_gem.rings = 6
	var core := Shader.new()
	core.code = """
	shader_type spatial;
	render_mode unshaded;
	uniform vec3 tint : source_color;
	uniform float pulse;
	varying vec3 seed;
	void vertex() {
		seed = VERTEX*2.;
	}
	void fragment(){
		float eye = max(dot(NORMAL,VIEW),0.);
		float angle = atan(seed.z,seed.x);
		float band = seed.y*13.+sin(3.*angle+TIME+seed.y*4.)*.5;
		float flutes = .5+.5*sin(20.*angle+seed.y*8.-TIME);
		float beat = pow(.5+.5*cos(band-TIME*1.8),12.);
		float rim = pow(1.-eye,2.);
		vec3 light = tint * (.07+2.8*rim+.34*flutes+beat*1.65);
		light += mix(tint,vec3(1.),.74)*pow(eye,10.)*(1.95+pulse*2.8);
		ALBEDO = light*(1.+pulse*.45);
	}"""
	for i in 2:
		var pos := Vector3(pads[i].x,0,pads[i].y)
		_signal = _finish(palette[i],.18,1.75)
		_socket()
		_cast(pos)
		_foot()
		_dial()
		_cases.append(_cast(pos))
		_movement(i,pos+AXLE)
		var orb := MeshInstance3D.new()
		orb.mesh = SphereMesh.new()
		var energy := ShaderMaterial.new()
		energy.shader = core
		energy.set_shader_parameter("tint",palette[i])
		orb.material_override = energy
		orb.position = pos+AXLE
		add_child(orb)
		orbs.append(orb)
		var light := OmniLight3D.new()
		light.position = pos+Vector3.UP*1.19
		light.light_color = palette[i]
		light.omni_range = 2.35
		add_child(light)
		_lights.append(light)
		var audio := AudioStreamPlayer3D.new()
		add_child(audio)
		audio.position = pos+Vector3.UP*1.45
		audio.stream = tone(330.0 if i == 0 else 495.0)
		audio.unit_size = 5.0
		sounders.append(audio)
	update(0,0)

func piece(mesh: Mesh, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _finish(color,.6,glow)
	part.position = pos
	add_child(part)
	return part

func tone(hz: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 24000
	var samples := PackedByteArray()
	samples.resize(96000)
	for i in 48000:
		var t := i / 24000.0
		var a := TAU * hz * t
		var envelope := minf(t * 100, 1) * exp(-3 * t)
		samples.encode_s16(i*2, int((sin(a) + 0.3*sin(2.01*a) + 0.1*sin(4*a))*envelope*16000))
	clip.data = samples
	return clip

func ring(i: int) -> void:
	sounders[i].play()
	if visible:
		_spark[i] = 1.

func update(delta: float, tuned: int) -> void:
	if not visible:
		return
	time += delta
	# When both signals arrive, sink the instruments into their deck sockets.
	_travel = move_toward(_travel,1. if tuned == 3 else 0.,delta*.64)
	var drop := smoothstep(0.,1.,_travel)*1.14
	for i in 2:
		_cases[i].position.y = -drop
		gimbals[i].position.y = AXLE.y-drop
		_hands[i].position.y = AXLE.y-drop
		_lights[i].position.y = 1.19-drop
		var active := tuned & (1<<i)
		_spark[i] = move_toward(_spark[i],0.,delta*.83)
		var pulse: float = _spark[i]
		var phase := time*.64+i*2.
		gimbals[i].rotation = Vector3(.23*sin(phase),.68*cos(phase),phase*.3)
		_hands[i].rotation = Vector3(.63*cos(phase*1.3),.3*sin(phase),-phase-pulse*1.8)
		orbs[i].position.y = AXLE.y-drop+.025*sin(phase*3.)
		orbs[i].scale = Vector3.ONE*((.437 if active else .342)+pulse*.06)
		orbs[i].material_override.set_shader_parameter("pulse",pulse+(.36 if active else 0.))
		_lights[i].light_energy = 1.34+pulse*2.
