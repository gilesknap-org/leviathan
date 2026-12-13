extends Node3D

const Patina = preload("res://patina.gd")

# The tidal observatory. Coordinates are local to the landing.
var _rng := RandomNumberGenerator.new()
var _batches: Dictionary = {}
var _surfaces: Dictionary = {}
var _cube := BoxMesh.new()
var _egg := SphereMesh.new()
var _pearl: Node3D
var _time := 0.0

var _shell := _finish("20505a", 0.45)
var _iron := _finish("102f39", 0.6)
var _bone := _finish("eed7aa", 0.18)
var _brass := _finish("d58b45", 0.65)
var _gold := _finish("ffb75b", 0.1, 2.1)
var _foam := _finish("64ffeb", 0.1, 1.7)
var _basalt := _finish("214651", 0.08)
var _leaves := [_finish("086164"), _finish("21a392"), _finish("73c891"), _finish("e06744")]

func _finish(hex: String, metal := 0.0, power := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.metallic = metal
	mat.roughness = 0.48
	if power == 0 and metal > 0:
		Patina.apply(mat, Patina.BRONZE if metal >= .6 else Patina.CERAMIC)
	if power > 0.0:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = power
	return mat

func _ready() -> void:
	_rng.seed = 48262
	_egg.radial_segments = 12
	_egg.rings = 7
	_air_and_sea()
	_landing()
	_observatory()
	_garden()
	for mesh: Mesh in _batches:
		for mat: Material in _batches[mesh]:
			var items: Array = _batches[mesh][mat]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = items.size()
			for i in items.size():
				batch.set_instance_transform(i, items[i])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = batch
			inst.material_override = mat
			add_child(inst)
	for mat: Material in _surfaces:
		var surface: SurfaceTool = _surfaces[mat]
		var inst := MeshInstance3D.new()
		inst.mesh = surface.commit()
		inst.material_override = mat
		add_child(inst)
	_batches.clear()
	_surfaces.clear()

func _process(delta: float) -> void:
	_time += delta
	_pearl.position.y = 9.0 + 0.42 * sin(_time * 0.74)

func _air_and_sea() -> void:
	var sky_shader := Shader.new()
	sky_shader.code = """
	shader_type sky;
	void sky() {
		vec3 d = EYEDIR;
		float h = max(0., d.y);
		vec3 c = mix(vec3(1.16,.67,.38), vec3(.12,.55,.61), smoothstep(.0,.43,h));
		c = mix(c, vec3(.012,.085,.17), smoothstep(.28,.92,h));
		vec2 p = d.xz / (h + .04);
		float w = sin(p.x*2. + sin(p.y*4.)) + sin(p.y*8. + sin(p.x*3.))*.48;
		c += vec3(.26,.21,.14)*smoothstep(.6,1.55,w)*exp(-h*4.);
		float r = distance(d,normalize(vec3(.43,.32,-1.)));
		c += vec3(.52,.25,.08)*exp(-7.*r);
		float bands = sin(140.*(d.y-.26*d.x)+sin(d.x*55.)*.6);
		c = mix(c,vec3(1.8,1.12,.6)+bands*.075,1.-smoothstep(.126,.128,r));
		COLOR = c;
	}"""
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b5e4f5")
	env.ambient_light_energy = 0.46
	env.fog_enabled = true
	env.fog_density = 0.004
	env.fog_light_color = Color("97d7d5")
	env.fog_sky_affect = 0.06
	env.tonemap_exposure = 0.76
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.65
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 147, 0)
	sun.light_color = Color("ffdfad")
	sun.light_energy = 1.35
	sun.light_specular = 0.28
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52.0
	add_child(sun)

	var water := Shader.new()
	water.code = """
	shader_type spatial;
	render_mode unshaded;
	varying vec3 pos;
	void vertex(){ pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz; }
	void fragment(){
		vec2 p = pos.xz;
		float t = TIME*.65;
		float a = sin(p.y*4.+sin(p.x*1.7+t)+t);
		float b = sin(p.y*9.-t*1.7+2.*sin(p.x*.9-p.y*.7+t));
		float f = sin(p.y*17.+p.x*2.+a*3.+b+t);
		float wave = a*.38+b*.37+f*.25;
		vec3 ray = normalize(pos-CAMERA_POSITION_WORLD);
		float far = pow(1.-abs(ray.y),6.);
		vec3 c = mix(vec3(.006,.12,.15),vec3(.07,.49,.46),far+wave*.27);
		float path = exp(-abs(ray.x+.43*ray.z)*8.);
		c += vec3(1.,.53,.19)*path*(.27+smoothstep(.26,.69,wave)*2.)*far;
		c += vec3(.36,.85,.78)*smoothstep(.63,.93,wave);
		ALBEDO = c;
	}"""
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(850,850)
	sea.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = water
	sea.material_override = paint
	sea.position.y = -1.65
	add_child(sea)

func _piece(mesh: Mesh, mat: Material, center: Vector3, size: Vector3, angle := 0.0) -> void:
	if not _batches.has(mesh):
		_batches[mesh] = {}
	if not _batches[mesh].has(mat):
		_batches[mesh][mat] = []
	var basis := Basis(Vector3.FORWARD, angle) * Basis.from_scale(size)
	_batches[mesh][mat].append(Transform3D(basis,center))

# Sweep an elliptical section along a rib, tapering between successive samples.
func _rib(mat: Material, path: PackedVector3Array, widths: PackedFloat32Array, depth := 1.0, sides := 8) -> void:
	if not _surfaces.has(mat):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[mat] = tool
	var st: SurfaceTool = _surfaces[mat]
	var ref := Vector3.BACK
	var last := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in path.size():
		var tangent := (path[mini(i+1,path.size()-1)] - path[maxi(0,i-1)]).normalized()
		var u := tangent.cross(ref).normalized()
		ref = u.cross(tangent)
		var ring := PackedVector3Array()
		var ns := PackedVector3Array()
		for j in sides:
			var a := TAU*j/sides
			ring.append(path[i]+widths[i]*(u*cos(a)+ref*sin(a)*depth))
			ns.append((u*cos(a)+ref*sin(a)/depth).normalized())
		if i > 0:
			for j in sides:
				var k := (j+1)%sides
				for n: int in [j,k,sides+j,k,sides+k,sides+j]:
					st.set_normal(normals[n] if n < sides else ns[n-sides])
					st.add_vertex(last[n] if n < sides else ring[n-sides])
		last = ring
		normals = ns

func _arc(mat: Material, center: Vector3, radius: float, width: float, start: float, end: float, flat := false) -> void:
	var path := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 81:
		var a := lerpf(start,end,i/80.0)
		var v := Vector3(cos(a),sin(a),0)
		if flat:
			v = Vector3(cos(a),0,sin(a))
		path.append(center + radius*v)
		widths.append(width)
	_rib(mat,path,widths)

func _landing() -> void:
	_piece(_cube,_iron,Vector3(0,-.53,-1),Vector3(14.3,.86,16.3))
	var tiles := [_shell,_finish("25545e",.4),_finish("244c57",.4)]
	for x in range(-3,4):
		for z in range(-4,4):
			_piece(_cube,tiles[_rng.randi_range(0,2)],Vector3(2*x,-.06,2*z),Vector3(1.98,.12,1.98))
	for s: int in [-1,1]:
		for x: float in [1.13,1.23,6.56,6.8]:
			_piece(_cube,_brass,Vector3(x*s,.002,-1),Vector3(.038,.006,16))
		for i in 16:
			_piece(_cube,_foam if i%4 == 0 else _bone,Vector3(6.35*s,.004,i-8.5),Vector3(.21,.009,.035))
		for z: int in [-9,7]:
			_piece(_cube,_brass,Vector3(3.5*s,0,z),Vector3(7,.04,.21))
			_piece(_cube,_gold,Vector3(3.5*s,.022,z),Vector3(6.92,.009,.032))
	for r: float in [1.75,1.87,4.47,4.6]:
		_arc(_brass,Vector3(0,0,-3),r,.022,0,TAU,true)
	for i in 64:
		var a := TAU*i/64
		_piece(_egg,_gold if i%8 == 0 else _bone,Vector3(4.54*cos(a),.007,-3+4.54*sin(a)),Vector3(.065,.015,.065))

func _observatory() -> void:
	var center := Vector3(0,9,-52)
	_pearl = Node3D.new()
	_pearl.position = center
	add_child(_pearl)
	var heart := MeshInstance3D.new()
	heart.mesh = SphereMesh.new()
	heart.scale = Vector3(4.1,5.4,4.1)
	heart.material_override = _gold
	_pearl.add_child(heart)
	_arc(_gold,center,5.6,.075,0,TAU)
	_arc(_bone,center,6,.24,0,TAU)
	_arc(_foam,center,6.35,.045,0,TAU)
	for i in 36:
		var a := TAU*i/36
		_piece(_egg,_brass,center+Vector3(sin(a),cos(a),0)*7,Vector3(.18,1.35 if i%3 == 0 else .57,.22),a)
	for side: int in [-1,1]:
		# Ivory buttresses grow out of the sea and curl around the suspended heart.
		for i in 5:
			var x := side*(9.5+i*2.2)
			var z := -52.0+i*1.6
			var top := 23.0-3.0*i
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for j in 25:
				var t := j/24.0
				points.append(Vector3(x*(.42+.64*sin(t*2.55)),lerpf(-4,top,t),z+2*sin(t*PI)))
				radii.append(2.4*pow(1.-t,1.35)+.03)
			_rib(_bone,points,radii,1.55)
			for j in points.size():
				points[j].z += radii[j]*1.53
				radii[j] *= .12
			_rib(_gold,points,radii)
		# Repeated arches frame the view from the landing.
		for i in 4:
			var z := 6.6-i*5.1
			var height := 10.0+i*1.55
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for j in 33:
				var t := j/32.0
				points.append(Vector3(side*(8.3+1.75*sin(t*PI)-6.8*pow(t,3)),height*sin(t*1.52)-2,z-2*t))
				radii.append(.036+1.12*pow(1.-t,.7))
			_rib(_bone,points,radii,.78,12)
			for j in points.size():
				points[j].x -= side*radii[j]*.94
				radii[j] *= .36
			_rib(_iron,points,radii,.95)
			for j in points.size():
				points[j].x -= side*radii[j]
				radii[j] *= .19
			_rib(_gold,points,radii)
			_piece(_egg,_gold,points[-1],Vector3(.24,.52,.24))
	# Layered volcanic stacks, leaving a channel to the observatory.
	for i in 76:
		var a := _rng.randf_range(.37,TAU-.37)
		var r := _rng.randf_range(32,145)
		var base := Vector3(sin(a)*r,-4,-cos(a)*r)
		var h := _rng.randf_range(6,34)*minf(1,r/85)
		var w := _rng.randf_range(2,9)
		_rib(_basalt,[base,base+Vector3(0,h*.43,0),base+Vector3(w*.25,h*.92,0),base+Vector3(w*.45,h,0)],[w,w*.69,w*.31,0.01],1.2,7)

func _garden() -> void:
	for i in 46:
		var side := -1 if i%2 == 0 else 1
		var base := Vector3(side*_rng.randf_range(8.6,10.2),-.42,_rng.randf_range(-11,8))
		if i >= 36:
			base = Vector3(_rng.randf_range(-7,7),-.6,9.4)
		_piece(_egg,_basalt,base-Vector3.UP*.85,Vector3(3.1,2.75,3.3))
		for j in 14:
			var a := _rng.randf()*TAU
			var reach := Vector3(cos(a),0,sin(a))*_rng.randf_range(.46,1.48)
			var up := Vector3.UP*_rng.randf_range(.8,3.6)
			var width := _rng.randf_range(.11,.35)
			var mat: Material = _leaves[_rng.randi_range(0,3) if j%4 == 0 else _rng.randi_range(0,2)]
			_rib(mat,[base,base+.37*up+.1*reach,base+.73*up+.36*reach,base+.94*up+.73*reach,base+.96*up+reach],[.03,width*.7,width,width*.62,.002],.22,5)
		for j in 3:
			var tip := base+Vector3(_rng.randf_range(-.8,.8),_rng.randf_range(1.4,3.8),_rng.randf_range(-.8,.8))
			_rib(_shell,[base,base.lerp(tip,.62)+Vector3.UP*.23,tip],[.047,.032,.025],1,5)
			_piece(_egg,_brass,tip,Vector3(.22,.47,.22))
			_piece(_egg,_gold if j else _foam,tip+Vector3.UP*.17,Vector3(.18,.36,.18))
