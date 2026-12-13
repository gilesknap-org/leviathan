extends Node3D

const W = preload("res://whistle.gd")
const Patina = preload("res://patina.gd")
const FACE := Basis(Vector3.RIGHT,PI/2)
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var brass := pigment("d68448",0,.65)
var gold := pigment("ffd399",0,.46)
var bone := pigment("eed5ab")
var slate := pigment("254354")
var wine := pigment("873653")
var timber := pigment("422941")
var plum := pigment("251937")
var signs := [pigment("ff9c32",1.65),pigment("39f4d3",1.25)]
var milk := pigment("fff1c4",2.3)
var rose := pigment("ff6280",1.1)
var sky := pigment("8ecaff",1.9)
var box := BoxMesh.new()
var rod := CylinderMesh.new()
var egg := SphereMesh.new()
var hoop := TorusMesh.new()
var batches := {}
var rng := RandomNumberGenerator.new()
var handles: Array[Node3D] = []
var drums: Array[Node3D] = []
var sails: Array[Node3D] = []
var scores: Array[Node3D] = []
var feathers: Array[MeshInstance3D] = []
var birds: Array[Node3D] = []
var throats: Array[Node3D] = []
var lamps: Array[Node3D] = []
var words: Array[Label3D] = []
var plume := []
var time := 0.
var gathering := 0.
var ribbons: Array[Node3D] = []

func pigment(hex: String, glow := 0., metal := .1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = .46
	if glow > 0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	else:
		Patina.apply(m,Patina.BRONZE if metal > .3 else (Patina.WOOD if hex=="422941" else Patina.CERAMIC))
	return m

func shader(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	return mat

func pivot(p: Vector3, parent: Node3D = self) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = p
	return node

func stamp(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(parent):
		batches[parent] = {}
	var key := [mesh,mat]
	if not batches[parent].has(key):
		batches[parent][key] = []
	batches[parent][key].append(Transform3D(rot.scaled_local(size),p))

func batch() -> void:
	for parent: Node3D in batches:
		for key: Array in batches[parent]:
			var list: Array = batches[parent][key]
			var mm := MultiMesh.new()
			mm.mesh = key[0]
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i,list[i])
			var part := MultiMeshInstance3D.new()
			parent.add_child(part)
			part.multimesh = mm
			part.material_override = key[1]
			if key[1] not in [brass,bone,plum,timber,slate]:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()

func wire(parent: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	stamp(parent,rod,mat,(a+b)*.5,Vector3(width,a.distance_to(b),width),Basis(Quaternion(UP,a.direction_to(b))))

func ring(parent: Node3D, p: Vector3, r: float, mat: Material, rot := Basis.IDENTITY) -> void:
	stamp(parent,hoop,mat,p,Vector3.ONE*r,rot)

func light(parent: Node3D, p: Vector3, mat: StandardMaterial3D, radius: float, power: float) -> void:
	var bulb := OmniLight3D.new()
	parent.add_child(bulb)
	bulb.light_color = mat.albedo_color
	bulb.light_energy = power
	bulb.omni_range = radius
	bulb.position = p

func label(parent: Node3D, p: Vector3, text: String, size: float) -> Label3D:
	var word := Label3D.new()
	parent.add_child(word)
	word.position = p
	word.text = text
	word.pixel_size = size
	word.font_size = 48
	word.outline_size = 10
	word.visibility_range_end = 21
	return word

func air() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var twilight := ShaderMaterial.new()
	twilight.shader = preload("res://twilight.gdshader")
	env.sky.sky_material = twilight
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bedcff")
	env.ambient_light_energy = .36
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.fog_enabled = true
	env.fog_density = .008
	env.fog_light_color = Color("987da6")
	env.fog_sky_affect = .035
	env.tonemap_exposure = .8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .85
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-29,150,0)
	sun.light_color = Color("ffe0aa")
	sun.light_specular = .28
	sun.light_energy = 1.34
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 56.
	add_child(sun)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400,400)
	plane.subdivide_depth = 156
	plane.subdivide_width = 156
	water.mesh = plane
	var sea := ShaderMaterial.new()
	sea.shader = preload("res://tidal_sea.gdshader")
	water.material_override = sea
	water.position.y = -29
	add_child(water)

# Asymmetric ribs, the harp's trailing strings and a glimpse of the ear.
func landscape() -> void:
	for side: int in [-1,1]:
		for j in 9:
			var z := 6.-j*8.6
			var reach := 8.+sin(j*3.7)*4.+side*3.
			var foot := Vector3(side*(13.+2.*cos(.83*j)), -10,z)
			var a := foot
			for k in range(1,20):
				var t := k/19.
				var b := foot+Vector3(-side*reach*t*t*t,30.*t-9.*pow(t,6)+4.*sin(j+side)*t,-6.*t*t)
				wire(self,a,b,.2+2.3*(1.-t),bone if j%3 else wine)
				if k in [6,8,14]:
					stamp(self,rod,brass,b,Vector3(1.,.24,1.)*(.32+2.4*(1.-t)),Basis(Quaternion(UP,a.direction_to(b))))
				if k == 17:
					for i in 5:
						wire(self,b+X*side*.23*i,Vector3(side*(10.9+i*.45),-2,z-5),.026,gold)
				a = b
			for i in 5:
				var p := Vector3(side*rng.randf_range(21,81),-27,z+rng.randf_range(-11,11))
				var size := Vector3(rng.randf_range(4,10),rng.randf_range(22,75),9)
				stamp(self,egg,slate if i%2 else plum,p,size,Basis(Z,side*.26))
	var a := Vector3(0,2,-83)
	for i in 160:
		var t := (i+1)*.093
		var b := Vector3(.88*t*cos(t),2+.88*t*sin(t),-83+.56*t)
		wire(self,a,b,.52+.075*t,bone)
		wire(self,a+Z*.78,b+Z*.78,.067,gold)
		if i%3 == 0:
			stamp(self,box,brass,b+Z*.54,Vector3(1.5,.31,.75),Basis(Z,t))
			stamp(self,egg,milk,b+Z,Vector3.ONE*.14)
		a = b

func floorboards(origin: Vector3, width: float, length: int) -> void:
	for j in length:
		var p := origin-Z*(j+.5)
		stamp(self,box,timber if j%4 != 0 else slate,p-UP*.16,Vector3(width,.316,.986))
		for side: int in [-1,1]:
			var rim := p+X*side*(width*.5-.26)
			stamp(self,box,brass,rim,Vector3(.39,.015,.98))
			stamp(self,box,gold,rim,Vector3(.047,.021,.97))
			stamp(self,egg,bone,rim-UP*.54,Vector3(1.2,1.03,2.3))
			for i in 3:
				var cut := p+X*side*rng.randf_range(.25,width*.46)
				stamp(self,box,brass,cut,Vector3(rng.randf_range(.16,.89),.004,.009),Basis(UP,-.12))

func instrument(b: int, role: int, lane: int) -> void:
	var start := W.track(b,role,lane,0)
	var side := role*2-1
	var glow: Material = signs[role]
	var p := Vector3(start.x+side*1.15,1.02 if role == 0 else .52,start.y)
	var base := pivot(p)
	var count := 5 if role == 0 else 8
	for end: float in [0.,-7.35]:
		var foot := Z*end
		wire(base,foot-UP*p.y,foot,.29,brass)
		stamp(base,rod,slate,foot,Vector3(.67,.32,.67),FACE)
		for z in [-.16,.16]:
			ring(base,foot+Z*z,.32,gold,FACE)
		for i in 9:
			var spot := Basis(Z,TAU*i/9)*UP*.248
			stamp(base,egg,bone if i else glow,foot+spot+Z*.17,Vector3.ONE*.064)
	var shaft := pivot(Vector3.ZERO,base)
	drums.append(shaft)
	wire(shaft,Z*.04,-Z*7.35,.28 if role == 0 else .56,brass if role == 0 else slate)
	for i in count:
		var slot := Z*(-7.35*i/(count-1))
		var mark := slot-UP*(p.y-.012)-X*side*.95
		stamp(base,box,gold,mark,Vector3(1.66,.018,.055))
		for j in role+1:
			stamp(base,box,glow,mark+Z*(.075+j*.1),Vector3(.44,.024,.045))
		ring(shaft,slot,.18 if role == 0 else .29,gold,FACE)
		if role == 1:
			var radial := Basis(Z,TAU*i/8)*UP
			stamp(shaft,egg,glow,slot+radial*.26,Vector3(.12,.12,.5))
	var handle := pivot(Vector3.ZERO,base)
	handles.append(handle)
	stamp(handle,rod,brass,Vector3.ZERO,Vector3(.72,.31,.72),FACE)
	for n in [-1,1]:
		ring(handle,Z*.12*n,.366,glow,FACE)
	wire(handle,Vector3.ZERO,-X*side*.6,.11,gold)
	stamp(handle,egg,glow,-X*side*.6,Vector3(.2,.25,.46))
	if role == 0:
		# The long reed slides through a pair of collars above the rail.
		wire(handle,UP*.24,UP*.24+Z*2.24,.14,gold)
		wire(handle,UP*.24,UP*.24-Z*2.24,.14,bone)
		for i in 4:
			ring(handle,UP*.24-Z*(.89+i*.25),.085,brass,FACE)
	var tab := pivot(Vector3(0,.01,.21),base)
	stamp(tab,rod,plum,Vector3.ZERO,Vector3(.435,.06,.435),FACE)
	label(tab,Z*.038,"ABC"[lane],.006)
	light(base,Vector3(-side*.4,.25,-3.7),glow,5.3,.68)

func hollow(z: float) -> void:
	var p := Vector3(5.8,0,z-3.2)
	# Tapered lip, paired repair pins and a wind-polished split collar.
	stamp(self,egg,slate,p+UP*1.79,Vector3(9.42,.84,1.14))
	for side: int in [-1,1]:
		var hinge := p+Vector3(side*1.54,1.62,.48)
		ring(self,hinge,.257,gold,FACE)
		stamp(self,rod,brass,hinge,Vector3(.47,.13,.47),FACE)
		stamp(self,egg,signs[1],hinge+Z*.082,Vector3(.128,.154,.084))
		for i in 12:
			var stud := hinge+Basis(Z,i*TAU/12)*UP*.177
			stamp(self,egg,bone,stud+Z*.07,Vector3.ONE*.042)
		for i in 2:
			wire(self,p+Vector3(side*1.88,1.47+.14*i,.48),p+Vector3(side*4.28,1.47+.14*i,.48),.033,gold)
	light(self,p+Vector3(0,1.91,1.),milk,3.65,.67)
	for side: int in [-1,1]:
		stamp(self,box,slate,p+Vector3(side*2.94,.69,0),Vector3(2.88,1.38,.75))
		for i in 7:
			var hub := p+Vector3(side*(1.63+.38*i),.64,.38)
			wire(self,hub-UP*.62,hub+UP*.62,.28,timber)
			ring(self,hub,.145,brass,FACE)
			stamp(self,egg,signs[1],hub+Z*.12,Vector3(.075,.35,.08))
		wire(self,p+X*side*1.47,p+X*side*1.47+UP*1.36,.19,gold)
	stamp(self,box,bone,p+UP*1.53,Vector3(9,.38,.92))
	for i in 2:
		wire(self,p+Vector3(-1.4,1.35,.27*i),p+Vector3(1.4,1.35,.27*i),.036,signs[1])
	light(self,p+UP*.96,signs[1],3.5,.8)
	for i in 6:
		var q := p-Z*(i*2.12)
		var a := q-X*4.37
		for j in range(1,19):
			var t := PI*j/18.
			var end := q+Vector3(-4.37*cos(t),2.25*sin(t)+1.-cos(t*2.),0)
			wire(self,a,end,.2 if i else .38,brass if i%2 else bone)
			a = end
		if i:
			wire(self,q-X*4.37+UP*.45,q-X*4.37+UP*.45+Z*2.12,.13,brass)
			wire(self,q-X*4.37+UP*.58,q-X*4.37+UP*.58+Z*2.12,.027,signs[1])

func build() -> void:
	rng.seed = 8102
	egg.rings = 7
	egg.radial_segments = 12
	rod.height = 1.
	rod.radial_segments = 12
	rod.rings = 0
	hoop.inner_radius = .954
	hoop.outer_radius = 1.046
	hoop.ring_segments = 6
	hoop.rings = 32
	air()
	landscape()
	for b in 2:
		var origin := -Z*W.SPAN*b
		floorboards(origin+Z*2,21,20)
		floorboards(origin-Z*18,4.8,7 if not b else 20)
		hollow(origin.z)
		for role in 2:
			for lane in 3:
				instrument(b,role,lane)
			var at := W.bellows(b,role)
			var p := Vector3(at.x,.015,at.y)
			ring(self,p,1.03,brass)
			ring(self,p,.87,signs[role])
			var lamp := pivot(p)
			lamps.append(lamp)
			ring(lamp,UP*.01,.74,milk)
			light(self,p+UP*.65,signs[role],3.,.8)
		theatre(origin)
		garden(origin)
	flying()
	batch()

func sheet(parent: Node3D, mat: Material, p: Vector3, width: float, depth: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.subdivide_width = 36
	mesh.subdivide_depth = 14
	mesh.size = Vector2(width,depth)
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.position = p
	obj.extra_cull_margin = 5.
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

# The tassels bend back toward the mouth on the returning breath.
func streamers(origin: Vector3) -> void:
	var cloth := shader("""
	shader_type spatial;
	render_mode unshaded,cull_disabled;
	void vertex(){
		float t = UV.y;
		float a = MODEL_MATRIX[3].x+TIME*4.-t*8.;
		VERTEX.z = t*2.5;
		VERTEX.x *= 1.-t*t;
		VERTEX.y = t*(.19*sin(a)-.25);
		VERTEX.x += t*.16*sin(a*.77);
	}
	void fragment(){
		float hem = smoothstep(.38,.46,abs(UV.x-.5));
		float weave = pow(.5+.5*sin(37.*UV.y),12.);
		ALBEDO = mix(vec3(.82,.075,.095),vec3(1.8,1.,.39),hem+weave*.51);
	}""")
	var stream := pivot(origin-Z*9.)
	ribbons.append(stream)
	for side: int in [-1,1]:
		for i in 6:
			var p := Vector3(side*10.34,1.37+.29*(i%3),-6.+2.6*i)
			wire(stream,p,p-UP*2.1,.063,brass)
			stamp(stream,egg,milk,p,Vector3.ONE*.117)
			sheet(stream,cloth,p,.22,1.)

func theatre(origin: Vector3) -> void:
	streamers(origin)
	var silk := shader("""
	shader_type spatial;
	render_mode cull_disabled;
	uniform bool outer;
	void vertex(){
		float x = UV.x, y = UV.y;
		VERTEX.z -= (1.65*sin(3.14159*x) + 1.7*x*x)*(1.-y);
		VERTEX.y += (.32*sin(28.*x+2.*y+sin(TIME*1.6+y*6.))+.13*sin(y*14.+TIME))*sin(3.14*x);
	}
	void fragment(){
		float x = UV.x, y = UV.y;
		float warp = x+.027*sin(y*9.+x*4.);
		float fold = .5+.5*sin(28.*x+2.*y+sin(TIME*1.6+y*6.));
		float stitch = pow(.5+.5*sin(warp*160.),18.);
		float edge = smoothstep(.961,.98,y)+1.-smoothstep(.013,.019,x);
		float mark = length((UV-vec2(.46,.61))*vec2(1.,1.52));
		float eye = 1.-smoothstep(.001,.007,abs(mark-.237));
		vec3 tint = mix(vec3(.014,.012,.046),vec3(.19,.009,.052),fold*x+.33*y);
		if(outer) tint = tint.brg*vec3(.46,.7,1.7);
		ALBEDO = tint;
		EMISSION = tint*.45+vec3(1.,.38,.13)*(edge+.32*eye+.12*stitch*y);
	}""")
	silk.set_shader_parameter("outer",origin.z < 0.)
	var mount := origin-Z*22.35
	for side: int in [-1,1]:
		var pole := mount+X*side*5.65
		wire(self,pole-UP*3,pole+UP*8,.26,brass)
		wire(self,pole+UP*8,origin+Vector3(side*10,-2,-12),.055,gold)
		stamp(self,egg,milk,pole+UP*8,Vector3(.23,.62,.23))
		var sail := pivot(pole)
		sails.append(sail)
		var panel := sheet(sail,silk,Vector3(-side*2.86,3.,0),5.72,8.)
		panel.rotation.x = PI/2
		panel.rotation.y = PI if side == -1 else 0.
		for j in 3:
			ring(self,pole+UP*(.75+.6*j),.24,bone)
	var staff := pivot(mount+Z*.84)
	scores.append(staff)
	if plume.is_empty():
		var quill := shader("""
		shader_type spatial;
		render_mode unshaded,cull_disabled;
		uniform vec3 dye : source_color;
		void vertex(){
			float v = UV.y;
			VERTEX.x *= .03+pow(max(0.,sin(v*3.14159)),.57);
			VERTEX.x += .24*v*v;
			VERTEX.z += .075*sin(v*6.+TIME*3.+MODEL_MATRIX[3].x);
		}
		void fragment(){
			float u = abs(UV.x-.5)*2.;
			float vane = UV.y*19.+u*2.7;
			float barb = .5+.5*sin(vane*6.283);
			if(u>.85 && barb<.23) discard;
			float shaft = 1.-smoothstep(.035,.089,u);
			float fleck = smoothstep(.72,.74,UV.y)*(1.-smoothstep(.79,.81,UV.y));
			ALBEDO = dye*(.18+.68*barb+1.17*fleck)+vec3(1.75,1.3,.83)*shaft;
		}""")
		for m: StandardMaterial3D in [signs[0],signs[1],sky,rose,milk]:
			var paint := quill.duplicate()
			paint.set_shader_parameter("dye",m.albedo_color*.84)
			plume.append(paint)
	wire(staff,Vector3(-4.25,.58,.02),Vector3(4.25,.58,.02),.067,gold)
	for i in 8:
		var x := (i-3.5)*1.08
		var pin := Vector3(x,.58,.02)
		ring(staff,pin,.2,brass,FACE)
		stamp(staff,rod,plum,pin,Vector3(.38,.074,.38),FACE)
		label(staff,pin+Z*.045,str(i+1),.0055)
		var feather := sheet(staff,plume[0],Vector3(x,1.45,0),.5,1.04)
		feathers.append(feather)
		feather.rotation.x = PI/2
		words.append(label(staff,Vector3(x,.98,.1),"",.0044))

func garden(origin: Vector3) -> void:
	for side: int in [-1,1]:
		for j in 32:
			var p := origin+Vector3(side*rng.randf_range(10.45,11.6),-.23,-rng.randf_range(-1,18))
			var h := rng.randf_range(.4,2.15)
			for k in 7:
				var frame := Basis(UP,rng.randf()*TAU)*Basis(Z,.24+.15*k)
				var size := h*rng.randf_range(.45,.94)
				stamp(self,egg,[wine,slate,brass][k%3],p+frame.y*size*.43,Vector3(.23,size,.08),frame)
			var end := p+Vector3(.64,h,-.42)
			wire(self,p,end,.029,gold)
			for k in 5:
				var f := Basis(UP,k*TAU/5)*Basis(Z,.6)
				stamp(self,egg,rose if side < 0 else sky,end+f.y*.12,Vector3(.065,.27,.09),f)
		for j in 8:
			var base := origin+Vector3(side*(10.75+.13*j),.03,-15.-j*.55)
			var h := 1.7+sin(j*.43)*3.
			wire(self,base,base+UP*h,.4,bone)
			ring(self,base+UP*h,.21,brass)
			stamp(self,rod,plum,base+UP*h,Vector3(.33,.012,.33))

func flying() -> void:
	var wing := shader("""
	shader_type spatial;
	render_mode unshaded,cull_disabled;
	void vertex(){
		float s = abs(VERTEX.x);
		float t = TIME*5.+MODEL_MATRIX[3].x*.34;
		VERTEX.y += .21*sin(s*3.14)+.55*s*sin(t-2.*s)+.09*s*VERTEX.z;
		VERTEX.z = VERTEX.z*(.19+.17*sin(s*3.14)-.18*s*s)+.41*s*s-.12*sin(5.*s);
		VERTEX.z += .09*fract(s*12.)*smoothstep(.15,.9,s)*UV.y;
	}
	void fragment(){
		float u = abs(2.*UV.x-1.);
		float line = pow(.5+.5*cos(75.4*u-UV.y*3.),9.);
		float edge = smoothstep(.87,.98,UV.y)+1.-smoothstep(.04,.1,UV.y);
		vec3 sea = mix(vec3(.006,.04,.092),vec3(.01,.85,1.2),u);
		ALBEDO = sea+vec3(.43,1.6,1.7)*line+vec3(2.7,1.28,.48)*edge;
	}""")
	for i in 42:
		var bird := pivot(Vector3.ZERO)
		birds.append(bird)
		sheet(bird,wing,Vector3.ZERO,2.,2.)
		stamp(bird,egg,plum,Vector3.ZERO,Vector3(.26,.26,.7))
		stamp(bird,egg,sky,Vector3(0,-.044,-.18),Vector3(.21,.22,.4))
		for side in [-1,1]:
			stamp(bird,egg,milk,Vector3(.097*side,.062,-.256),Vector3.ONE*.062)
			stamp(bird,egg,gold,Vector3(.112*side,0,.46),Vector3(.042,.028,.64),Basis(UP,side*.32))
		if i < 2:
			stamp(bird,egg,plum,Vector3(0,.078,-.22),Vector3(.27,.24,.32))
			for side in [-1,1]:
				stamp(bird,egg,brass,Vector3(.051*side,.22,-.17),Vector3(.044,.26,.041),Basis(X,.51))
				stamp(bird,egg,milk,Vector3(.113*side,.113,-.294),Vector3.ONE*.086)
				stamp(bird,egg,plum,Vector3(.124*side,.12,-.319),Vector3.ONE*.049)
			stamp(bird,egg,gold,Vector3(0,.052,-.398),Vector3(.106,.069,.23))
			var throat := pivot(Vector3(0,-.075,-.285),bird)
			throats.append(throat)
			stamp(throat,egg,rose,Vector3.ZERO,Vector3(.18,.176,.175))
		else:
			bird.scale = Vector3.ONE*(.42+.33*sin(i*4.5))

func animate(delta: float, data: W) -> void:
	time += delta
	var follow := 1. if not delta else 1.-exp(-delta*13.)
	var beat := data.beat_index()
	var bar := data.bar()
	var slot := beat%8
	var strike := 0.
	var choir := 1. if data.stage == 3 and data.playback else 0.
	gathering = move_toward(gathering,choir,delta*1.16) if delta else choir
	if beat >= 0:
		strike = 1.-float((data.playback-W.LEAD)%data.beat_ticks())/data.beat_ticks()
	for b in 2:
		var playing := data.playback > 0 and b == bar
		var open := data.stage > 2*b+1 or (data.stage == 2*b+1 and not playing)
		var spread := .045 if open else 1.
		var direction := PI if data.stage < 2 else 0.
		ribbons[b].rotation.y = lerpf(ribbons[b].rotation.y,direction,follow*.2) if delta else direction
		for role in 2:
			var sail := sails[2*b+role]
			sail.scale.x = lerpf(sail.scale.x,spread,follow*.35) if delta else spread
			lamps[2*b+role].visible = b == bar and (data.ready & (1<<role) or playing)
			for lane in 3:
				var j := 6*b+3*role+lane
				var n := data.value(b,role,lane)
				var target := W.track(b,role,lane,maxi(0,n)).y-W.track(b,role,lane,0).y
				handles[j].position.z = lerpf(handles[j].position.z,target,follow)
				drums[j].rotation.z = lerp_angle(drums[j].rotation.z,-maxi(0,n)*TAU/8.,follow)
				handles[j].position.y = .085 if data.held[role] == lane and b == bar else 0.
		var staff := scores[b]
		staff.position.y = lerpf(staff.position.y,5.2 if open else 0.,follow*.3) if delta else (5.2 if open else 0.)
		var showing := 0 if playing and data.stage == 3 and beat < 8 else b
		for i in 8:
			var j := 8*b+i
			var feather := feathers[j]
			var note := data.player_note(showing,i)
			var echo := data.answer_note(showing,i) if playing or showing == 1 else -1
			var hit := playing and slot == i and beat >= 0 and beat < (16 if data.stage == 3 else 8)
			var mark := data.mark(showing,i,playing)
			var tint := 0
			if mark == "×" or mark.begins_with("="):
				tint = 3
			elif mark.begins_with("Bird"):
				tint = 2
			elif mark == "–" or (mark.ends_with("?") and showing == 1):
				tint = 1
			words[j].text = mark
			words[j].modulate = Color("fff4d5") if not hit else Color("61ffec")
			var height := maxi(note,echo)
			feather.visible = height >= 0 or tint in [1,3] or hit
			feather.material_override = plume[4 if hit else tint]
			feather.position.y = 1.75+maxi(height,0)*.29+(.26*strike if hit else 0.)+.04*sin(time*3+i)
			var tilt := -.92 if height < 0 else .11*sin(time*2+i)
			feather.basis = Basis(Z,tilt)*FACE
			feather.scale.z = .47 if height < 0 else 1.
		var singer := birds[b]
		var shift := sin(time*1.3)*.49
		if playing and beat >= 0:
			shift = clampf((slot-3.5)*.82,-2.5,2.5)
		singer.position.x = lerpf(singer.position.x,shift,follow*.51)
		singer.position.y = 3.25+.09*sin(time*3.2)
		singer.position.z = -21.1-W.SPAN*b
		singer.rotation = Vector3(.15*strike if playing else 0.,PI+.35*sin(time),.12*cos(time*2))
		var singing := playing and slot >= 0 and (data.player_note(showing,slot)>=0 or data.answer_note(showing,slot)>=0)
		throats[b].scale = Vector3.ONE*(1.+strike*.75 if singing else 1.)
	for i in range(2,birds.size()):
		var band := i%4
		var t := time*(.32+.019*band)+band*1.8+.07*i
		var x := 12.+band*1.7
		var bird := birds[i]
		bird.position = Vector3(x*sin(t),5.3+2.4*sin(i*14.2)+1.3*cos(2*t),-11.-band*14.+7.*cos(t)+1.4*cos(i*3.8))
		bird.rotation = Vector3(.16*sin(t*2),atan2(-x*cos(t),7.*sin(t)),.46*sin(t))
		# The flock settles into two banks of four, then follows the
		# players' falling and rising notes out along the ear ridge.
		if i >= 10:
			continue
		var col := i-2
		var side := -1 if col < 4 else 1
		var nest := Vector3(side*4.67,1.16+(col%4)*.63,-48.18)
		nest.y += .12*sin(time*4.+i)+(.32*strike if col == slot else 0.)
		if data.stage == 3:
			var pitch := data.player_note(1,col)
			if pitch < 0:
				pitch = data.bird_note(col)
			bird.position = Vector3(side*(2.39+.23*sin(time+i)),1.31+pitch*.41+.27*cos(time*2.+i),-51.-1.82*col)
			bird.rotation = Vector3(.08*sin(time+i),PI+.65*side,.15*cos(time+i))
		bird.position = bird.position.lerp(nest,gathering)
		bird.rotation.y = lerp_angle(bird.rotation.y,PI+.35*side,gathering)
		bird.scale = Vector3.ONE*(.41+(.11*strike if col == slot and gathering > .8 else 0.))
