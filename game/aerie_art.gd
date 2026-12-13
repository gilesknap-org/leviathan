extends Node3D

const Patina = preload("res://patina.gd")
const Aerie = preload("res://aerie.gd")
const Body = preload("res://body.gd")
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
var deck := Node3D.new()
var sliders: Array[MeshInstance3D] = []
var lines: Array[MeshInstance3D] = []
var handles: Array[MeshInstance3D] = []
var quills: Array[Node3D] = []
var flight := 0.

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

func flush(parent: Node3D = self) -> void:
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
			parent.add_child(node)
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
		vec3 c = mix(vec3(.09,.032,.18),vec3(1.,.39,.24),smoothstep(-.52,.04,y));
		c = mix(c,vec3(.12,.08,.32),smoothstep(-.06,.35,y));
		c = mix(c,vec3(.008,.04,.19),smoothstep(.38,1.,y));
		float r = distance(d,normalize(vec3(.33,.31,-1.)));
		c += vec3(1.,.67,.23)*(.06/(r+.035)+3.*(1.-smoothstep(.116,.119,r)));
		float arc = abs(d.y-.46*d.x-.24*d.z-.5);
		c += vec3(.42,.32,.49)*smoothstep(.0,.2,d.y)*(1.-smoothstep(.002,.005,arc));
		float cloud = sin(58.*y+sin(d.x*11.)*2.+sin(26.*d.z)+.5*sin(61.*d.x));
		COLOR = c + vec3(.23,.12,.11)*smoothstep(.25,.95,cloud)*(1.-smoothstep(0.,.45,abs(y)));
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
	span(bridge,3.2 if side == 0 else 2.6,6,light)
	var w := 1.6 if side == 0 else 1.3
	var h := 4.6 if side == 0 else 1.52
	for d in [-1,1]:
		var edge: Vector3 = bridge+Vector3.RIGHT*w*d
		if side == 1:
			stamp(ball,plum,edge+Vector3.UP*.62,Vector3(.34,1.8,7.2))
			stamp(ball,plum,bridge+Vector3(.64*d,1.65,0),Vector3(1.68,.56,7.2))
		for j in 4:
			var a := edge+Vector3(0,0,2.82-j*1.88)
			var joint := a+Vector3(-d*.15,h*.73,0)
			var tip := a+Vector3(-d*w,h,0)
			var thick := .23 if j in [0,3] else .068
			rod(a,joint,thick,bone)
			rod(joint,tip,thick,gold)
			stamp(ball,light,joint,Vector3.ONE*thick*1.4)
			if j in [0,3]:
				stamp(ball,bone,a,Vector3(.55,1.42,.56))
				rod(joint,joint+Vector3(.54*d,h*.23,0),.15,bone)
			rod(a+Vector3(-.34*d,.03,.2),a+Vector3(-.6*d,.03,-.1),.07,light)
		rod(edge+Vector3(-.18*d,.55,2.81),edge+Vector3(-.18*d,.55,-2.81),.036,light)
	# Curved soundboards, stepped reeds and a sliding brass weight.
	for d in [-1,1]:
		var foot := p+Vector3(1.92*d,0,-15.84)
		rod(foot,foot+Vector3(.44*d,3.5,0),.16,bone)
		stamp(ball,light,foot+Vector3(.44*d,3.5,0),Vector3(.23,.74,.23))
	for n in 3:
		var a := p+Vector3((n-1)*3.5,0,-13)
		var peg := a+Vector3(0,.18,-1)
		var length := 1.12+.47*n
		stamp(ball,gold,peg+Vector3.DOWN*.09,Vector3(1.12,.36,.58))
		stamp(ball,wood,peg+Vector3.DOWN*.03,Vector3(.92,.29,.51))
		stamp(ball,gold,a,Vector3(2.66,.13,2.66))
		stamp(ball,wood,a+Vector3.UP*.04,Vector3(2.5,.12,2.5))
		for j in 16:
			var t := TAU*j/16
			stamp(ball,light,a+Vector3(1.16*cos(t),.08,1.16*sin(t)),Vector3(.06,.05,.06))
		for d in [-1,1]:
			var base := peg+Vector3(.36*d,0,0)
			var elbow := base+Vector3(.28*d,.46*length,-.16)
			rod(base,elbow,.16,bone)
			rod(elbow,peg+Vector3(.24*d,length,0),.09,gold)
			stamp(ball,gold,elbow,Vector3(.29,.32,.29))
			rod(peg+Vector3(.24*d,length,0),peg+Vector3.UP*length,.09,bone)
		for j in n+1:
			var pipe := peg+Vector3(.87+j*.135,-.18,-.09)
			var tip := pipe+Vector3.UP*(.52+.32*n-.13*j)
			rod(pipe,tip,.12,gold)
			stamp(ball,light,tip,Vector3(.1,.19,.1))
		var jam: bool = side == 1 and i in [1,2] and n == Aerie.JAMMED[i-1]
		var bend := peg+Vector3(.42 if jam else 0,length*.32,.16)
		rod(peg,bend,.055,light)
		rod(bend,peg+Vector3.UP*length,.055,light)
		stamp(ball,seed,peg+Vector3.UP*length,Vector3.ONE*.17)
		if jam:
			for d in [-1,1]:
				rod(peg+Vector3(-.29*d,.26,.3),peg+Vector3(.29*d,.84,.3),.1,bone)
		var slider := part(self,ball,gold,peg,Vector3(.39,.26,.36))
		sliders.append(slider)
		if i in [1,2]:
			var units: int = Aerie.LOADS[side][n]
			for j in units:
				stamp(ball,light,a+Vector3((j-(units-1)*.5)*.21,.1,.4),Vector3(.13,.065,.27))
	if i in Aerie.NESTS:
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
		var arches := 5 if i == 0 else (3 if i <= 2 and d == 1 else 0)
		for j in arches:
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
		for n in (15 if i < 3 else 4):
			var q := p+Vector3(d*rng.randf_range(32,92),rng.randf_range(-54,-19),rng.randf_range(-34,5))
			var h := rng.randf_range(54,132)
			stamp(ball,wood,q,Vector3(12,h,15))
			stamp(ball,plum,q+Vector3.UP*(h*.49),Vector3(17,7,20))
		for n in 54:
			var q := p+Vector3(rng.randf_range(-17,17),rng.randf_range(-9,18),rng.randf_range(-34,2))
			stamp(ball,seed,q,Vector3.ONE*rng.randf_range(.017,.077))

func summit(origin: Vector3) -> void:
	add_child(deck)
	deck.position = origin
	span(Vector3(0,0,-7),27.4,18,seed)
	var hub := Vector3(0,.62,-9)
	stamp(ball,wood,hub,Vector3(1.1,1.42,1.1))
	for j in 5:
		stamp(reed,gold,hub+Vector3.UP*(j-2)*.21,Vector3(1.2,.07,1.2))
	for side in 2:
		var d := side*2-1
		var end := Vector3(Aerie.center(side),0,-10)
		var pivot := Vector3(.44*d,.26,-15)
		rod(hub+Vector3(0,-.58,0),pivot,.12,gold)
		stamp(ball,gold,pivot,Vector3(1.45,1.42,1.3))
		stamp(ball,wood,pivot+Vector3.BACK*.24,Vector3(1.15,1.23,1.1))
		stamp(ball,leads[side],pivot+Vector3.BACK*.65,Vector3(.61,.62,.42))
		for k in 9:
			var t := PI*k/8.
			stamp(ball,bone,pivot+Vector3(.58*cos(t),.58*sin(t),.45),Vector3.ONE*.105)
		rod(hub+Vector3(.4*d,-.58,0),end+Vector3.UP*.04,.08,leads[side])
		for j in 6:
			var p := hub.lerp(end,(j+1)*.14)
			p.y = .03
			for k in [-1,1]:
				rod(p,p+Vector3(-d*.32,0,.32*k),.09,gold)
		stamp(ball,gold,end,Vector3(1.86,.43,1.86))
		rod(end,end+Vector3.UP*.94,.34,bone)
		rod(end+Vector3(-.54,.83,0),end+Vector3(.54,.83,0),.22,leads[side])
		lines.append(part(deck,reed,leads[side],hub,Vector3.ONE))
		handles.append(part(deck,ball,gold,hub,Vector3(.23,.62,.24)))
		# Each half of the harp fans open as its line is drawn out.
		for j in 7:
			var quill := Node3D.new()
			deck.add_child(quill)
			quill.position = pivot
			quills.append(quill)
			var length := 8.6-j*.53
			part(quill,ball,plum,Vector3(0,length*.6,0),Vector3(.88,length*.85,.24))
			part(quill,reed,gold,Vector3(0,length*.5,.12),Vector3(.11,length,.11))
			part(quill,ball,leads[side],Vector3(0,length*.85,.15),Vector3(.52,1.25,.14))
			part(quill,ball,wood,Vector3(0,length*.85,.23),Vector3(.34,.76,.09))
			part(quill,ball,seed,Vector3(0,length*.85,.3),Vector3(.19,.32,.06))
	flush(deck)

func respond(state: Aerie, players: PackedVector2Array, delta: float) -> void:
	for i in lifts.size():
		lifts[i].visible = i < state.shelf
		for side in 2:
			for n in 3:
				var active := i == state.shelf and state.selected[side] == n
				var slider := sliders[i*6+side*3+n]
				slider.position.y = i*Aerie.RISE+.2+((.58+.24*n) if active else 0.)
				slider.material_override = seed if active else gold
	flight = float(state.ascent)/Aerie.FLIGHT
	deck.position.y = lerpf(deck.position.y,state.height(Aerie.perch(0)),Body.motion_blend(delta))
	for side in 2:
		var d := side*2-1
		var p := players[side]
		var caught := state.released & (1<<side) and -p.y >= Aerie.SUMMIT*Aerie.PITCH-2
		var draw := Aerie.draw(side,p)/Aerie.DRAW if caught else 0.
		var grip := Vector3(d*1.35,.78,-9)
		if caught:
			grip = Vector3(p.x,.94 if side == 0 else .52,p.y-deck.position.z-.52)
		if flight > 0:
			draw = 1.
			grip = Vector3(Aerie.center(side),.83,-10)
		var start := Vector3(.4*d,.68,-9)
		var line := lines[side]
		line.position = (start+grip)*.5
		line.basis = Basis(Quaternion(Vector3.UP,start.direction_to(grip))).scaled_local(Vector3(.065,start.distance_to(grip),.065))
		handles[side].position = grip
		for j in 7:
			var quill := quills[side*7+j]
			quill.rotation.z = -d*(.06+j*(.066+.142*draw))
			quill.rotation.x = -.07*j
			var wave := sin(PI*flight)*sin(9*PI*flight-j*.55)
			quill.scale.y = 1.+.08*wave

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
	for i in Aerie.SUMMIT+1:
		var origin := Vector3(0,i*Aerie.RISE,-i*Aerie.PITCH)
		canopy(i,origin)
		if i < Aerie.SUMMIT:
			var lift := Node3D.new()
			add_child(lift)
			lifts.append(lift)
			for side in 2:
				island(i,side,origin)
				part(lift,stream,breath,origin+Vector3(Aerie.center(side),0,-26),Vector3.ONE).extra_cull_margin = 11
		else:
			flush()
			summit(origin)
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
		if j >= Aerie.SUMMIT*4 and flight > 0:
			var height := deck.position.y+3.6+(j%4)*1.5+1.3*sin(t*2)
			kite.position.y = lerpf(kite.position.y,height,smoothstep(0.,.45,flight))
		kite.rotation = Vector3(.21*cos(t*2),atan2(-14*cos(t),7*sin(t)),.39*sin(t))
