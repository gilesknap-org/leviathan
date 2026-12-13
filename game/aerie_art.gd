extends Node3D

const Patina = preload("res://patina.gd")
const Aerie = preload("res://aerie.gd")
var wood := dye("392f52",.16)
var plum := dye("743e62",.14)
var bone := dye("ffcc96",.16)
var gold := dye("e99853",.32)
var leads := [dye("ffaf40",1.35),dye("44ffda",1.1)]
var seed := dye("fff1b6",2.1)
var box := BoxMesh.new()
var ball := SphereMesh.new()
var reed := CylinderMesh.new()
var rng := RandomNumberGenerator.new()
var groups := {}
var lifts: Array[Node3D] = []
var flock: Array[Node3D] = []
var orbits: Array[Vector3] = []
var lungs: Array[MeshInstance3D] = []
var time := 0.0

func dye(hex: String, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .55
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = glow
	if glow < 1:
		if hex == "e99853":
			m.metallic = .56
			Patina.apply(m,Patina.BRONZE)
		else:
			Patina.apply(m,Patina.CERAMIC if hex == "ffcc96" else Patina.WOOD)
	return m

func shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m

func part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.position = p
	obj.scale = size
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

# One group per shelf so whole spans can be culled as the players climb.
func stamp(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	if not groups.has(mesh):
		groups[mesh] = {}
	if not groups[mesh].has(mat):
		groups[mesh][mat] = []
	groups[mesh][mat].append(Transform3D(basis.scaled_local(size),p))

func rod(a: Vector3,b: Vector3,w: float,mat: Material) -> void:
	stamp(reed,mat,(a+b)*.5,Vector3(w,a.distance_to(b),w),Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func flush() -> void:
	for mesh: Mesh in groups:
		for mat: Material in groups[mesh]:
			var transforms: Array = groups[mesh][mat]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i,transforms[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = mat
			if mat == seed or mat in leads:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 105
			add_child(node)
	groups.clear()

func sunrise() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.sky_material = shader("""
	shader_type sky;
	void sky(){
		vec3 d = EYEDIR;
		float y = d.y + .035*sin(13.*d.x+6.*d.z);
		vec3 c = mix(vec3(.09,.032,.18),vec3(1.4,.48,.24),smoothstep(-.52,.04,y));
		c = mix(c,vec3(.21,.11,.46),smoothstep(.0,.42,y));
		c = mix(c,vec3(.008,.04,.19),smoothstep(.38,1.,y));
		float r = distance(d,normalize(vec3(.33,.31,-1.)));
		c += vec3(1.,.67,.23)*(.06/(r+.035)+3.*(1.-smoothstep(.116,.119,r)));
		float arc = abs(d.y-.46*d.x-.24*d.z-.5);
		c += vec3(.42,.32,.49)*smoothstep(.0,.2,d.y)*(1.-smoothstep(.002,.005,arc));
		float cloud = sin(58.*y+sin(d.x*11.)*2.+sin(26.*d.z)+.5*sin(61.*d.x));
		COLOR = c + vec3(.42,.16,.12)*smoothstep(.25,.95,cloud)*(1.-smoothstep(0.,.45,abs(y)));
	}""")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8c4ff")
	env.ambient_light_energy = .48
	env.ssao_enabled = true
	env.ssao_radius = 1.35
	env.fog_enabled = true
	env.fog_density = .010
	env.fog_light_color = Color("c57981")
	env.tonemap_exposure = .78
	env.fog_sky_affect = .05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .55
	var air := WorldEnvironment.new()
	air.environment = env
	add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-37,145,0)
	sun.light_color = Color("ffda99")
	sun.light_energy = 1.36
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 58
	add_child(sun)

func span(p: Vector3, width: float, depth: float, light: Material) -> void:
	var count := roundi(depth*2)
	for i in count:
		var a := p+Vector3(0,-.13,depth*.5-.25-.5*i)
		stamp(box,plum if i%4 == 0 else wood,a,Vector3(width,.26,.478))
		for side in [-1,1]:
			stamp(box,gold,a+Vector3(side*(width*.5-.31),.136,0),Vector3(.34,.014,.46))
	for side in [-1,1]:
		var edge := p+Vector3(width*.49*side,0,0)
		stamp(box,light,edge,Vector3(.068,.07,depth))
		stamp(ball,bone,edge+Vector3.DOWN*.36,Vector3(.5,.61,depth+1.1))
		for end in [-1,1]:
			rod(edge+Vector3(0,-.24,end*depth*.42),p+Vector3(0,-2,0),.1,gold)

func island(i: int, side: int, origin: Vector3) -> void:
	var light: Material = leads[side]
	var p := origin+Vector3.RIGHT*Aerie.center(side)
	span(p,13.4,4,light)
	span(p+Vector3(0,0,-12),13.4,8,light)
	var bridge := origin+Vector3(Aerie.throat(i,side),0,-5)
	span(bridge,3.2 if side == 0 else 2.3,6,light)
	for j in 7:
		var a := bridge+Vector3(0,0,2.84-j*.95)
		var w := 1.6 if side == 0 else 1.14
		var h := 4.8 if side == 0 else 1.46
		for d in [-1,1]:
			var foot := a+Vector3(w*d,0,0)
			var joint := foot+Vector3.UP*(h-.18)
			rod(foot,joint,.135,bone)
			rod(joint,a+Vector3.UP*h,.135,gold)
			stamp(ball,light,joint,Vector3.ONE*.21)
			if side == 1:
				stamp(ball,plum,foot+Vector3.UP*.65,Vector3(.23,1.55,1.46))
				stamp(ball,plum,a+Vector3(.52*d,1.62,0),Vector3(1.42,.45,1.46))
		stamp(box,light,a+Vector3.UP*.02,Vector3(.41,.02,.12))
	# The launch cleft and three graduated harps.
	for d in [-1,1]:
		var foot := p+Vector3(1.92*d,0,-15.84)
		rod(foot,foot+Vector3(.44*d,3.5,0),.16,bone)
		stamp(ball,light,foot+Vector3(.44*d,3.5,0),Vector3(.23,.74,.23))
	for n in 3:
		var a := p+Vector3((n-1)*3.5,0,-13)
		stamp(ball,gold,a,Vector3(2.66,.13,2.66))
		stamp(ball,wood,a+Vector3.UP*.04,Vector3(2.5,.12,2.5))
		for j in n+1:
			var foot := a+Vector3((j-n*.5)*.26,0,-.98)
			rod(foot,foot+Vector3.UP*(1.1+.28*j),.06,light)
			stamp(ball,seed,foot+Vector3.UP*(1.1+.28*j),Vector3.ONE*.14)
	if i%3 == 0:
		var q := Aerie.nest(i,side)
		var base := Vector3(q.x,p.y,q.y)
		for j in 12:
			var t := TAU*j/12
			stamp(ball,gold,base+Vector3(.45*cos(t),.3,.45*sin(t)),Vector3(.18,.7,.18))
		stamp(ball,seed,base+Vector3.UP*.61,Vector3(.5,.74,.5))

func canopy(i: int, p: Vector3) -> void:
	for d in [-1,1]:
		var root := p+Vector3(20*d,-9,-11)
		stamp(ball,wood,root+Vector3.DOWN*22,Vector3(9,82,12))
		for j in 5:
			var start := root+Vector3(0,-7,3.6*j-7)
			var a := start
			for k in range(1,21):
				var t := k*PI/40
				var b := start+Vector3(d*(21*cos(t)-21),32*sin(t)-abs(j-2)*2,0)
				rod(a,b,1.4-.053*k,bone if j%2 == 0 else plum)
				if k == 13:
					rod(b,p+Vector3(12*d,0,-11),.056,gold)
				a = b
		for n in 7:
			var q := root+Vector3(0,3+n*2.28,0)
			lungs.append(part(self,ball,plum if n%2 else gold,q,Vector3(9,4,12)))
		for n in 15:
			var q := p+Vector3(d*rng.randf_range(32,92),rng.randf_range(-54,-19),rng.randf_range(-34,5))
			var h := rng.randf_range(54,132)
			stamp(ball,wood,q,Vector3(12,h,15))
			stamp(ball,plum,q+Vector3.UP*(h*.49),Vector3(17,7,20))
		for n in 54:
			var q := p+Vector3(rng.randf_range(-17,17),rng.randf_range(-9,18),rng.randf_range(-34,2))
			stamp(ball,seed,q,Vector3.ONE*rng.randf_range(.017,.077))

func build() -> void:
	rng.seed = 431
	ball.radial_segments = 12
	ball.rings = 6
	reed.height = 1
	reed.radial_segments = 7
	reed.rings = 0
	sunrise()
	var stream := PlaneMesh.new()
	stream.size = Vector2(3.8,20)
	stream.subdivide_depth = 48
	stream.subdivide_width = 12
	var breath := shader("""
	shader_type spatial;
	render_mode unshaded,cull_disabled,depth_draw_never;
	void vertex(){
		float t = (10.-VERTEX.z)/20.;
		VERTEX.y += 10.*smoothstep(0.,1.,t)-.08;
		VERTEX.x += .13*sin(9.*t+TIME*2.)*sin(3.14159*t);
	}
	void fragment(){
		float edge = pow(abs(2.*UV.x-1.),4.);
		float wake = pow(.5+.5*cos(45.*UV.y+TIME*6.+edge*2.),12.);
		float strand = pow(.5+.5*cos(UV.x*91.+sin(UV.y*13.+TIME)),6.);
		ALBEDO = mix(vec3(.06,.74,.86),vec3(1.8,1.5,.6),wake+edge*.5);
		ALPHA = .16+.34*strand+.37*edge+.25*wake;
	}""")
	var sail := PlaneMesh.new()
	sail.subdivide_width = 48
	sail.subdivide_depth = 12
	var silk := shader("""
	shader_type spatial;
	render_mode cull_disabled,unshaded;
	void vertex(){
		float s = abs(VERTEX.x);
		float phase = TIME*1.7+MODEL_MATRIX[3].x*.11;
		VERTEX.y += .44*s*sin(phase-s*2.)+.14*s*s;
		VERTEX.z = VERTEX.z*(1.-s*s)*.28+.52*s*s;
		VERTEX.x *= 1.6;
	}
	void fragment(){
		float s = abs(UV.x*2.-1.);
		float rays = pow(.5+.5*sin(s*84.+UV.y*4.),9.);
		vec3 ink = mix(vec3(.045,.018,.13),vec3(.95,.12,.18),s);
		ALBEDO = mix(ink,vec3(1.7,1.,.3),max(.62*rays,smoothstep(.75,.96,UV.y)));
		ALBEDO += vec3(.28,1.65,1.25)*(1.-smoothstep(.045,.063,length((vec2(s,UV.y)-vec2(.61,.48))*vec2(1.,.49))));
	}""")
	for i in 8:
		var origin := Vector3(0,i*Aerie.RISE,-i*Aerie.PITCH)
		canopy(i,origin)
		if i < 7:
			var lift := Node3D.new()
			add_child(lift)
			lifts.append(lift)
			for side in 2:
				island(i,side,origin)
				part(lift,stream,breath,origin+Vector3(Aerie.center(side),0,-26),Vector3.ONE).extra_cull_margin = 11
		else:
			span(origin+Vector3(0,0,-7),27.4,18,seed)
			for side in 2:
				var q := Aerie.perch(side)
				stamp(ball,leads[side],Vector3(q.x,origin.y,q.y),Vector3(2.8,.14,2.8))
		for j in 4:
			var kite := Node3D.new()
			add_child(kite)
			flock.append(kite)
			orbits.append(origin+Vector3(0,6+j*2,-19-j*3))
			kite.scale = Vector3.ONE*(2.6 if j == 0 else 1.15)
			part(kite,sail,silk,Vector3.ZERO,Vector3.ONE).extra_cull_margin = 4
			part(kite,ball,wood,Vector3.ZERO,Vector3(.31,.26,1.02))
			for d in [-1,1]:
				part(kite,ball,seed,Vector3(.11*d,.04,-.31),Vector3.ONE*.083)
				part(kite,ball,leads[j%2],Vector3(.08*d,0,.87),Vector3(.029,.03,1.48)).rotation.y = d*.055
		flush()
	_process(0)

func _process(delta: float) -> void:
	time += delta
	for j in lungs.size():
		var wave := sin(time*1.18-.48*(j%7))
		lungs[j].scale = Vector3(9+wave,4+.45*wave,12+wave)
	for j in flock.size():
		var t := time*(.24+.033*(j%4))+j*1.82
		var kite := flock[j]
		kite.position = orbits[j]+Vector3(14*sin(t),2.3*sin(t*2),7*cos(t))
		kite.rotation = Vector3(.21*cos(t*2),atan2(-14*cos(t),7*sin(t)),.39*sin(t))
