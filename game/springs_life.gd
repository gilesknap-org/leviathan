extends Node3D

# Geometry for the muscle, arterioles and their inhabitants. Tube UVs run
# from root to tip, so even a twisting branch carries its pulse outwards.
const UP := Vector3.UP
const FRONT := Basis(Vector3.RIGHT,PI/2)
const Patina = preload("res://patina.gd")
var rng := RandomNumberGenerator.new()
var amber := finish("ff993d",2.)
var jade := finish("53ffe5",1.65)
var pearl := finish("fff2c4",1.9)
var coral := finish("ff5143",1.1)
var brass := finish("bb7239",0.,.62)
var rim := finish("ffcf80",0.,.44)
var ink := finish("162239")
var bone := finish("eed6ba")
var stone := finish("30505b")
var sphere := SphereMesh.new()
var insect_wing: ShaderMaterial
var drum := CylinderMesh.new()
var batches := {}
var trees := SurfaceTool.new()
var forest: ShaderMaterial
var organs: Array[Node3D] = []
var skins: Array[ShaderMaterial] = []
var wings: Array[Node3D] = []

func finish(hex: String, glow := 0., metal := .08) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = .38
	if glow:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	else:
		Patina.apply(m,Patina.BRONZE if metal > .3 else Patina.CERAMIC)
	return m

func shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m

func group(parent: Node3D, p := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = p
	return n

func part(parent: Node3D, m: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY, mesh: Mesh = sphere) -> void:
	var key := [parent,m,mesh]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(rot.scaled_local(size),p))

func flush() -> void:
	sphere.radial_segments = 16
	sphere.rings = 9
	drum.radial_segments = 12
	drum.height = 1.
	for key: Array in batches:
		var instances: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[2]
		mm.instance_count = instances.size()
		for i in instances.size():
			mm.set_instance_transform(i,instances[i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = key[1]
		if key[1] not in [brass,bone,ink,stone]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		key[0].add_child(n)
	batches.clear()

func rod(parent: Node3D, m: Material, a: Vector3, b: Vector3, d: float) -> void:
	part(parent,m,(a+b)/2,Vector3(d,a.distance_to(b),d),Basis(Quaternion(UP,a.direction_to(b))),drum)

func lamp(parent: Node3D, p: Vector3, tint: Color, radius: float, power: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = p
	light.light_color = tint
	light.light_energy = power
	light.omni_range = radius
	return light

func surface(parent: Node3D, st: SurfaceTool, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

func stitch(st: SurfaceTool, i: int, stride: int) -> void:
	for k: int in [i,i+stride,i+1,i+1,i+stride,i+stride+1]:
		st.add_index(k)

func tube(st: SurfaceTool, path: PackedVector3Array, r: float, end: float, tint := Color.WHITE, sides := 6) -> void:
	var offset: int = st.get_meta("count",0)
	st.set_meta("count",offset+path.size()*(sides+1))
	var axis := Vector3.RIGHT
	var distance := 0.
	for j in path.size():
		var normal := (path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]).normalized()
		if absf(normal.dot(axis)) > .99:
			axis = UP if absf(normal.y)<.99 else Vector3.FORWARD
		axis = axis.slide(normal).normalized()
		var radius := lerpf(r,end,float(j)/(path.size()-1))
		if j:
			distance += path[j].distance_to(path[j-1])
		for k in sides+1:
			var a := float(k)/sides
			var v := axis.rotated(normal,a*TAU)
			st.set_normal(v)
			st.set_color(tint)
			st.set_uv(Vector2(a,distance))
			st.add_vertex(path[j]+v*radius)
			if j and k:
				stitch(st,offset+(j-1)*(sides+1)+k-1,sides+1)

func branch(p: Vector3, v: Vector3, width: float, depth: int, heat: float) -> void:
	var points := PackedVector3Array()
	var bend := Vector3(rng.randf_range(-1.,1.),0,rng.randf_range(-1.,1.))*v.length()*.23
	for j in 6:
		var t := j*.2
		points.append(p+v*t+bend*sin(PI*t))
	tube(trees,points,width,width*.49,Color(heat,.23+depth*.17,.2),8 if depth > 1 else 5)
	if not depth:
		part(self,coral if heat > .55 else stone,p+v,Vector3(1.,2.2,1.)*width*2.7)
		return
	for side in [-1,1]:
		var drift := Vector3(side*rng.randf_range(.3,.85),.32,rng.randf_range(-.75,.75))
		var next := (v.normalized()+drift).normalized()*v.length()*rng.randf_range(.55,.83)
		branch(points[5 if side > 0 else 4],next,width*.59,depth-1,heat)

func canopy() -> void:
	rng.seed = 170714
	trees.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for i in 33:
			var z := rng.randf_range(-52.,16.)
			var x := rng.randf_range(8.,25.)+(6. if side == 1 and z > -24 and z < -2 else 0.)
			var p := Vector3(side*x,-7,z)
			var v := Vector3(-side*rng.randf_range(0.,3.),rng.randf_range(5.,13.),rng.randf_range(-2.,2.))
			branch(p,v,rng.randf_range(.25,.86),3,rng.randf_range(.11,.84))
			# A high, uneven vault of returning vessels.
			var path := PackedVector3Array()
			for k in 17:
				var a := k*.195
				path.append(Vector3((18+x*.4)*cos(a),-5+(20+x*.3)*sin(a),z+2.8*sin(a*2.)))
			tube(trees,path,1.25,.35,Color(.18,.78,.4),9)
		for i in 80:
			var z := rng.randf_range(-42.,11.)
			var p := Vector3(side*rng.randf_range(5.6,7.6),-2.,z)
			if side == 1 and absf(z+12)<3.:
				continue
			branch(p,Vector3(side*.44,rng.randf_range(1.2,2.8),.3),.14,2,rng.randf_range(.16,.68))
	forest = shader("""shader_type spatial;
	render_mode cull_disabled;
	uniform float beat;
	void vertex(){
		float flutter = (1.-COLOR.g)*smoothstep(-1.,4.,VERTEX.y);
		VERTEX.x += flutter*.16*sin(beat*1.9+VERTEX.z*.3+VERTEX.y*.44);
	}
	void fragment(){
		float vein = pow(.5+.5*cos(UV.x*31.416+sin(UV.y*1.8)),9.);
		float edge = pow(1.-abs(dot(NORMAL,VIEW)),2.);
		float heat = COLOR.r*COLOR.r;
		float wave = pow(.5+.5*cos(UV.y*1.2-beat*6.283),7.);
		ALBEDO = mix(vec3(.009,.015,.047),vec3(.35,.023,.052),heat);
		ROUGHNESS = .41;
		EMISSION = vec3(1.,.19,.043)*heat*(.08+vein*.76+wave*.73+edge*.21)
			+vec3(.013,.026,.081)*edge*(1.-heat);
	}""")
	surface(self,trees,forest)

# Pear-shaped ventricle, folded at the crown. Trace smaller vessels on the
# same parametric surface so they stay attached during a contraction.
func skin(a: float, t: float) -> Vector3:
	var r := sin(t*PI)*(.66+.64*t)*(1.+.048*cos(a*5.+t*4.))
	return Vector3(r*cos(a)+.42*(t-.5),2.65*(t-.5)-.18*cos(2*a)*t*t,r*sin(a))

func heart(p: Vector3, size: float) -> void:
	var root := group(self,p)
	organs.append(root)
	root.rotation.z = -.24 if organs.size()==1 else .3
	var body := group(root)
	body.scale = Vector3.ONE*size
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 49:
		for i in 81:
			var u := i/80.
			var t := j/48.
			var a := u*TAU
			var da := skin(a+.01,t)-skin(a-.01,t)
			var dt := skin(a,t+.01)-skin(a,t-.01)
			st.set_normal(dt.cross(da).normalized())
			st.set_uv(Vector2(u,t))
			st.add_vertex(skin(a,t))
			if i and j:
				var ix := (j-1)*81+i-1
				for index: int in [ix,ix+1,ix+81,ix+1,ix+82,ix+81]:
					st.add_index(index)
	var m := shader("""shader_type spatial;
	render_mode cull_disabled;
	uniform float warmth;
	uniform float beat;
	void fragment(){
		vec2 p = UV*vec2(6.283,7.);
		float fold = p.x+sin(p.y*1.8+sin(p.x*4.))*.17+p.y*.33;
		float silk = .5+.5*sin(fold*38.+sin(19.*p.y)+sin(80.*fold)*.38);
		float hot = (.5+.5*cos(fold*6.))*(.6+.4*silk);
		float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.);
		ALBEDO = mix(vec3(.095,.024,.061),vec3(.54,.022,.048),warmth);
		ROUGHNESS = .32+.13*silk;
		EMISSION = vec3(1.,.089,.043)*(.055+hot*.61+beat*.37)*warmth
			+vec3(1.,.46,.17)*rim*(.17+warmth*.61);
	}""")
	skins.append(m)
	surface(body,st,m)
	var veins := SurfaceTool.new()
	veins.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 12:
		var a := k*TAU/12
		var main := PackedVector3Array()
		for j in 23:
			var t := .94-j*.039
			var angle := a+.54*t+.14*sin(11*t+k)
			main.append(skin(angle,t)*1.024)
			if j%3 == 1 and j < 18:
				var fork := PackedVector3Array()
				for i in 7:
					fork.append(skin(angle+(.042 if j%2 else -.042)*i,t-.026*i)*1.018)
				tube(veins,fork,.014,.002)
		tube(veins,main,.034,.004)
	surface(body,veins,amber)
	lamp(root,Vector3(0,-1,0),Color("ff5841"),size*3.,1.9)

# A duskling has two pleated fins on each side and a fan tail. The smaller
# fin lags the first as the animal folds up in cold tissue.
func duskling(parent: Node3D) -> Node3D:
	var animal := group(parent)
	part(animal,stone,Vector3.ZERO,Vector3(.55,.47,.96))
	part(animal,bone,Vector3(0,-.085,.19),Vector3(.5,.33,.67))
	var filaments := SurfaceTool.new()
	filaments.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		var eye := Vector3(side*.173,.057,.366)
		part(animal,ink,eye,Vector3.ONE*.19)
		part(animal,pearl,eye+Vector3(.015,.046,.078),Vector3.ONE*.051)
		for i in 2:
			var fin := group(animal,Vector3(side*.16,0,.14-.42*i))
			wings.append(fin)
			var fan := SurfaceTool.new()
			fan.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in 19:
				var a := j/18.
				for k in 7:
					var t := k/6.
					var r := (.85-.27*i)*t*(.64+.36*sin(a*PI))
					var v := Vector3(side*r*(1.-.43*a),.27*r+.05*sin(a*PI*6)*t,
						r*(.26-1.12*a)-i*r*.55)
					fan.set_uv(Vector2(a,t))
					fan.set_normal(UP)
					fan.add_vertex(v)
					if k and j:
						stitch(fan,(j-1)*7+k-1,7)
			if not insect_wing:
				insect_wing = shader("""shader_type spatial;
			render_mode cull_disabled;
			void fragment(){
				float rib = pow(.5+.5*cos(37.7*UV.x),15.);
				float lace = smoothstep(.78,.9,UV.y+.07*sin(UV.x*37.7));
				ALBEDO = vec3(.036,.15,.23);
				EMISSION = mix(vec3(.02,.52,.56),vec3(.31,.065,.39),UV.y)
					+vec3(.73,1.,.81)*(rib*.5+lace*.78);
			}""")
			surface(fin,fan,insect_wing)
		for j in 4:
			var path := PackedVector3Array()
			for k in 10:
				var t := k/9.
				path.append(Vector3(side*(.12+.07*j*t),.06*sin(5*t+j),-.3-t*(1.2-.19*j)))
			tube(filaments,path,.038,.005)
		var tip := Vector3(side*.36,.47,.21)
		tube(filaments,[eye,Vector3(side*.18,.36,.38),tip],.017,.008)
		part(animal,jade,tip,Vector3.ONE*.073)
	surface(animal,filaments,jade)
	return animal
