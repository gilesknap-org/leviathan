extends Node3D

const Body = preload("res://body.gd")
const Wing = preload("res://wing.gd")
const Patina = preload("res://patina.gd")
var rng := RandomNumberGenerator.new()
var ball := SphereMesh.new()
var pin := CylinderMesh.new()
var plank := BoxMesh.new()
var batch := {}
var wood := dye("322638",.06,Patina.WOOD)
var slate := dye("223948",.09,Patina.WOOD)
var ivory := dye("e1b387",.11,Patina.CERAMIC)
var bronze := dye("ce7339",.05,Patina.BRONZE)
var leaf := dye("a13d54",.28)
var coral := dye("ff7548",.68)
var dusk := dye("19233f",.06)
var pearl := dye("ffe5ab",2.)
var silk := [dye("ff9928",2.),dye("35ffd7",1.7)]
var sea := dye("2b959b",.26)
var wakes := {}
var lips := {}
var lines: Array[MeshInstance3D] = []
var bobbins: Array[Node3D] = []
var vents: Array[MeshInstance3D] = []
var farewell := 0.
var remaining := 0.
var brushed := 0.
var pegs: Array[MeshInstance3D] = []
var flock: Array[MeshInstance3D] = []
var tufts: Array[MeshInstance3D] = []
var bird := preload("res://wing_bird.gd").new()
var cloth := ShaderMaterial.new()
var imprint := ShaderMaterial.new()
var wing: MeshInstance3D
var shadow: MeshInstance3D
var time := 0.
var span := Vector2(-6,6)
var fill := 0.
var seen_stage := -1

func dye(hex: String, glow: float, finish := -1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .48
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = glow
	if finish >= 0:
		m.metallic = .67 if finish == Patina.BRONZE else .08
		Patina.apply(m,finish)
	return m

func part(mesh: Mesh, mat: Material, p: Vector3, size := Vector3.ONE) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.position = p
	obj.scale = size
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	return obj

func put(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	if not batch.has(mesh):
		batch[mesh] = {}
	if not batch[mesh].has(mat):
		batch[mesh][mat] = []
	batch[mesh][mat].append(Transform3D(basis.scaled_local(size),p))

func rod(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	put(pin,mat,(a+b)*.5,Vector3(width,a.distance_to(b),width),Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func flush() -> void:
	for mesh: Mesh in batch:
		for material: Material in batch[mesh]:
			var group := MultiMesh.new()
			group.transform_format = MultiMesh.TRANSFORM_3D
			group.mesh = mesh
			var poses: Array = batch[mesh][material]
			group.instance_count = poses.size()
			for i in poses.size():
				group.set_instance_transform(i,poses[i])
			var obj := MultiMeshInstance3D.new()
			obj.multimesh = group
			obj.material_override = material
			if material in silk or material == pearl or material == dusk:
				obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			obj.visibility_range_end = 118
			add_child(obj)
	batch.clear()

func sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://twilight.gdshader")
	env.sky.sky_material = clouds
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("adc6ff")
	env.ambient_light_energy = .33
	env.tonemap_exposure = .81
	env.ssao_enabled = true
	env.ssao_radius = .7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color("545d87")
	env.fog_density = .011
	env.fog_sky_affect = .05
	env.glow_enabled = true
	env.glow_intensity = .51
	var air := WorldEnvironment.new()
	air.environment = env
	add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-23,-68,0)
	sun.light_color = Color("ffcc93")
	sun.light_energy = 1.47
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 62
	add_child(sun)
	# Cloud sea below the walking routes. A stationary texture keeps the
	# horizon stable as the two decks recede under the players' feet.
	var fog := PlaneMesh.new()
	fog.size = Vector2.ONE*520
	var mist := ShaderMaterial.new()
	mist.shader = Shader.new()
	mist.shader.code = """
	shader_type spatial;
	render_mode unshaded, fog_disabled;
	float noise(vec2 p){
		vec2 i=floor(p), f=fract(p);
		f=f*f*(3.-2.*f);
		vec4 k=dot(i,vec2(17.,93.))+vec4(0.,17.,93.,110.);
		vec4 r=fract(sin(k)*4375.3);
		return mix(mix(r.x,r.y,f.x),mix(r.z,r.w,f.x),f.y);
	}
	void fragment(){
		vec2 p=UV*42.;
		float a=noise(p)+.51*noise(p*2.6)+.19*noise(p*7.);
		ALBEDO=mix(vec3(.023,.051,.113),vec3(.86,.42,.24),smoothstep(.47,1.51,a));
	}"""
	part(fog,mist,Vector3(0,-11,-65))

# Forked sea fans, all swept in the same wind.
func fan(p: Vector3, axis: Vector3, depth: int) -> void:
	var q := p+axis
	rod(p,q,axis.length()*.16,wood if depth>1 else leaf)
	if depth:
		for signum: int in [-1,1]:
			var twig := axis.rotated(Vector3.FORWARD,rng.randf_range(.28,.76)*signum)
			twig.z += rng.randf_range(-.45,.45)
			fan(q,twig*.74,depth-1)
	else:
		for j in 4:
			var b := q+Vector3(.21*j-.45,rng.randf_range(-.13,.27),rng.randf_range(-.3,.3))
			put(ball,coral if j == 2 else leaf,b,Vector3(.19,rng.randf_range(.42,.95),.21),Basis(Vector3.FORWARD,.71+j*.2))

func crown(p: Vector3, i: int) -> void:
	for s: int in [-1,1]:
		# Slender ribs grow up out of the cloud layer, opening at the summit.
		var a := p+Vector3(19*s,-19,-6)
		for k in 25:
			var t := float(k)/24
			var b := p+Vector3(s*(16.+5.*sin(t*3.)-17.*pow(t,4)), -14.+37.*sin(1.37*t),-8.-11.*t)
			if i == 3:
				b.x += s*15.*t
			rod(a,b,2.55-2.18*t,ivory)
			rod(a-Vector3.RIGHT*s,b-Vector3.RIGHT*s,.14,bronze)
			if k%4 == 2:
				rod(a,a.lerp(b,.35),2.83-2.18*t,bronze)
				var foot := p+Vector3(s*14,-.5,-7-.29*k)
				rod(a,foot,.047,bronze)
				put(ball,pearl,a-Vector3.RIGHT*s,Vector3.ONE*.35)
			a = b
		var bent := -s*(.21+.71*sin(1.84*i+s))
		fan(p+Vector3(s*14.7,-1,-12),Vector3(bent,2.25+.63*cos(1.74*i+s),-.1),5)
		for j in 13:
			var base := p+Vector3(s*rng.randf_range(27,71),rng.randf_range(-45,-18),rng.randf_range(-40,12))
			var h := rng.randf_range(28,74)
			put(ball,dusk,base,Vector3(11,h,13))
			for k in 3:
				put(ball,dusk,base+Vector3(s*k*1.85,.4*h-k*2,-k),Vector3(5,17.-k,5),Basis(Vector3.FORWARD,s*.39))
		for j in 52:
			var base := p+Vector3(s*rng.randf_range(13.8,15.8),-.51,rng.randf_range(-16,2))
			var h := rng.randf_range(.7,2.42)
			put(ball,sea if j%3 else leaf,base,Vector3(.44,h*1.8,.61),Basis(Vector3.FORWARD,rng.randf_range(-.64,.64)))
			if j%4 == 0:
				rod(base,base+Vector3.UP*h,.043,bronze)
				put(ball,pearl,base+Vector3.UP*h,Vector3(.135,.28,.135))

func nest(p: Vector3, radius: float) -> void:
	for j in 37:
		var a := j*TAU/37
		var q := p+Vector3(cos(a)*radius,.13+sin(a*5)*.075,sin(a)*radius)
		put(ball,bronze if j%4 == 0 else wood,q,Vector3(.18,.235,radius*1.27),Basis(Vector3.UP,-a)*Basis(Vector3.RIGHT,.2))

func inlay(p: Vector3, i: int) -> void:
	# Recessed, swept feather pattern under each approach. Dots of shell
	# follow the barbs to a single (human) or double (robot) ferrule.
	for role in 2:
		var s := Wing.side(i,role)*2-1
		var a := p+Vector3(1.12*s,.018,1.9)
		for j in 25:
			var u := (j+1)/25.
			var x := 1.12+smoothstep(0,1,u)*(4.88 if i<3 else .88)
			var b := p+Vector3(s*x,.018,1.9-u*8.55)
			rod(a,b,.086,bronze)
			if j%2 == 1:
				var end := b+Vector3(s*(.58+2.*sin(u*PI)),0,.62)
				rod(b,end,.047,bronze)
				put(ball,silk[role] if j%4==1 else ivory,end,Vector3(.14,.046,.14))
			if j%3 == 0:
				put(ball,ivory,a,Vector3(.16,.051,.16))
			a = b
		for j in 40:
			var t := PI*j/39
			var bead := p+Vector3(s*(6.8+5.*cos(t)),.024,-11.4-1.64*sin(t))
			put(ball,bronze if j%5 else ivory,bead,Vector3(.22,.052,.11))

func quill(p: Vector3) -> void:
	# The dark shaft is open northwards. Each lip curves away from the
	# robot's eye to leave a clear sightline up to the far shadow.
	for j in 15:
		var x := (j-7)*.31
		var edge := p+Vector3(x,1.52+.14*pow(x/2.2,2),.57)
		var shell := bronze if j%6==1 else ivory
		put(ball,shell,edge,Vector3(.54,.354,2.35),Basis(Vector3.RIGHT,.12))
		var plume := edge+Vector3(-.41,.16,.31)
		put(ball,sea,plume,Vector3(.39,.19,1.98),Basis(Vector3.UP,.48))
		if j%7 == 0:
			rod(edge+Vector3(0,-.17,-.73),edge+Vector3(0,-.17,.82),.054,silk[1])
	for s: int in [-1,1]:
		var a := p+Vector3(s*2.31,0,1.47)
		for k in 10:
			var t := k*PI/18
			var b := p+Vector3(s*(2.31-.31*sin(t)),1.61*sin(t),1.47*cos(t))
			if k:
				rod(a,b,.22,bronze if k%4 else ivory)
			a = b
		put(ball,bronze,p+Vector3(s*2.15,.27,-1.43),Vector3(.38,.73,.51))
		rod(p+Vector3(s*2.15,.32,-1.43),a,.105,bronze)
		put(ball,pearl,p+Vector3(s*2.15,.51,-1.43),Vector3(.13,.19,.13))

func landing(i: int, p: Vector3) -> void:
	put(ball,wood,p+Vector3(0,-3.21,-7),Vector3(33,5.9,21))
	for j in 36:
		var q := p+Vector3(0,-.16,1.75-j*.5)
		put(plank,slate if j%5 else wood,q,Vector3(28,.32,.49))
		for s: int in [-1,1]:
			put(plank,bronze,q+Vector3(s*13.67,.16,0),Vector3(.45,.034,.49))
			put(ball,ivory,q+Vector3(s*13.6,.18,0),Vector3(.132,.051,.132))
	inlay(p,i)
	nest(p+Vector3(0,0,-12),.8)
	for j in 18:
		var a := j*TAU/18
		put(ball,sea,p+Vector3(cos(a)*.66,.18,sin(a)*.66),Vector3(.2,.48,.28),Basis(Vector3.FORWARD,.55*cos(a)))
	if i == 3:
		for role in 2:
			var q := p+Vector3(role*4-2,0,-10)
			put(ball,silk[role],q,Vector3(2.72,.12,2.72))
			put(ball,bronze,q+Vector3.UP*.038,Vector3(2.51,.11,2.51))
		return
	if i == 2:
		nest(p+Vector3(-11,0,-1),1.37)
		for j in 3:
			put(ball,ivory if j else pearl,p+Vector3(-11.55+j*.51,.35,-1+.31*(j%2)),Vector3(.55,.78,.51))
		# Lines trade sides above a split brass pulley.
		for s: int in [-1,1]:
			var q := p+Vector3(s*1.1,4.4,-7)
			rod(q,q+Vector3(s*15,11,-1),.068,bronze)
			put(pin,bronze,q,Vector3(.93,.34,.93),Basis(Vector3.RIGHT,PI/2))
			put(ball,pearl,q+Vector3.BACK*.18,Vector3.ONE*.21)
			put(pin,slate,q+Vector3.BACK*.13,Vector3(.71,.17,.71),Basis(Vector3.RIGHT,PI/2))
	for role in 2:
		var s := Wing.side(i,role)*2-1
		var q := p+Vector3(s*6,0,-Wing.RAIL)
		for z: float in [-1.27,1.27]:
			put(plank,bronze,q+Vector3(0,.025,z),Vector3(10.65,.05,.12))
		put(plank,silk[role],q+Vector3(0,.03,0),Vector3(10.65,.032,.064))
		for x: float in Wing.NOTCH:
			var a := p+Vector3(s*x,0,-Wing.RAIL)
			put(ball,bronze,a,Vector3(1.95,.13,1.95))
			put(ball,wood,a+Vector3.UP*.024,Vector3(1.72,.122,1.72))
			if role == 1:
				for j in 7:
					var vent := a+Vector3((j-3)*.14,.08,-.6)
					rod(vent,vent+Vector3.FORWARD*.43,.066,bronze)
			for k in role+1:
				put(plank,silk[role],a+Vector3(.22*(k-role*.5),.09,0),Vector3(.095,.032,.93))
			var vane := a+Vector3(0,0,-1.41)
			rod(vane,vane+Vector3.UP*.55,.075,bronze)
			put(ball,silk[role],vane+Vector3.UP*.54,Vector3(.12,.26,.12))
		if role == 1:
			quill(q)
	for path: int in Wing.paths(i):
		var marks := [-10.,10.] if path == Wing.OUTSIDE else [Wing.SILL[path]]
		lips[path] = []
		for x: float in marks:
			var q := p+Vector3(x,0,-14.35)
			var width := 5. if path == Wing.OUTSIDE else 6.
			put(plank,bronze,q,Vector3(width,.18,.35))
			for s: int in [-1,1]:
				var a := q+Vector3(s*width*.5,0,0)
				rod(a,a+Vector3(s*.25,.68,0),.16,bronze)
				lips[path].append(part(ball,ivory,a+Vector3(s*.25,.74,0),Vector3(.23,.38,.23)))

func throat(i: int, p: Vector3) -> void:
	var gate := p+Vector3(0,5,-25)
	if i == 0:
		fan(gate+Vector3(-11.9,-3,0),Vector3(1.87,4,0),5)
	var bounds: Array = [[-11.,7.],[-7.,3.],[-4.,8.]][i]
	for side in 2:
		var s := side*2-1
		var q := gate+Vector3(bounds[side],0,0)
		if i == 2:
			s = -s
		for j in 5:
			var a := q+Vector3(s*(1.35+j*.4),-4.,-j*.58)
			put(ball,slate if j%2 else wood,a,Vector3(2.85,20.-j,3.6))
		var a := q+Vector3.DOWN*3
		for j in 14:
			var b := q+Vector3(s*.012*j*j,j*.79-2.6,0)
			rod(a+Vector3.BACK*1.47,b+Vector3.BACK*1.47,.27,ivory)
			if j%2 == 0:
				put(ball,pearl,a+Vector3.BACK*1.65,Vector3(.21,.35,.21))
			a = b
	if i == 2:
		put(ball,wood,gate+Vector3(2,-3,-1),Vector3(12,18,3))
	for x: float in [[-3.],[-10.,8.],[-6.,10.]][i]:
		for j in 15:
			var q := gate+Vector3(x+rng.randf_range(-1.4,1.4),-1,rng.randf_range(-1,1))
			rod(q,q+Vector3(.44,rng.randf_range(7,11),.2),.057,sea if j%4 else silk[1])
	for path: int in Wing.paths(i):
		wake(path,p)

func wake(path: int, p: Vector3) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for track in 2:
		for j in 65:
			var t := j/64.
			var x := Wing.lane(path,track,t)
			for s in 2:
				surface.set_uv(Vector2(s,t))
				surface.add_vertex(p+Vector3(x+(2*s-1)*1.74,Wing.RISE*smoothstep(0,1,t),-16-t*18))
			if j:
				var k := track*130+j*2
				for n: int in [k-2,k,k+1,k+1,k-1,k-2]:
					surface.add_index(n)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
	shader_type spatial;
	render_mode unshaded,cull_disabled;
	uniform float reach = 0.;
	void fragment() {
		float u = UV.x;
		float v = UV.y;
		if (v>reach) { discard; }
		float edge = pow(abs(2.*u-1.),14.);
		float thread = pow(.5+.5*cos(u*173.+sin(v*26.-TIME*1.8)),5.);
		float ripple = pow(.5+.5*cos(v*54.-TIME*5.+5.*abs(u-.5)),10.);
		ALBEDO = vec3(.011,.12,.19)+vec3(.08,.58,.56)*(.64*thread+.43*ripple)
			+vec3(1.54,.82,.28)*(edge+smoothstep(reach-.08,reach,v));
		ALPHA = .57+.32*thread+edge;
	}"""
	wakes[path] = part(surface.commit(),mat,Vector3.ZERO)

func build() -> void:
	rng.seed = 6821
	ball.radial_segments = 12
	ball.rings = 6
	pin.height = 1
	pin.radial_segments = 8
	pin.rings = 0
	sky()
	for i in 4:
		var p := Vector3(0,i*Wing.RISE,-i*Wing.PITCH)
		crown(p,i)
		landing(i,p)
		if i < 3:
			throat(i,p)
		flush()
	var skin := PlaneMesh.new()
	skin.subdivide_width = 216
	skin.subdivide_depth = 16
	cloth.shader = preload("res://wing_silk.gdshader")
	imprint.shader = cloth.shader
	imprint.set_shader_parameter("shadow",true)
	wing = part(skin,cloth,Vector3.ZERO)
	shadow = part(skin,imprint,Vector3.ZERO)
	wing.extra_cull_margin = 4
	shadow.extra_cull_margin = 4
	add_child(bird)
	bird.build()
	for j in 21:
		vents.append(part(ball,pearl,Vector3.ZERO,Vector3(.022,.109,.034)))
	for role in 2:
		var spool := Node3D.new()
		add_child(spool)
		bobbins.append(spool)
		for j in 5:
			var item := part(pin,[bronze,ivory,slate,silk[role],bronze][j],Vector3.UP*(j-2)*.084,Vector3(.39 if j%2 else .46,.079,.39 if j%2 else .46))
			item.reparent(spool,false)
		for j in 3:
			lines.append(part(pin,silk[role],Vector3.ZERO))
		pegs.append(part(pin,bronze,Vector3.ZERO))
	for j in 56:
		tufts.append(part(ball,pearl,Vector3.ZERO,Vector3(.044,.21,.054)))
	var small := PlaneMesh.new()
	small.subdivide_width = 26
	small.subdivide_depth = 4
	var plumage := ShaderMaterial.new()
	plumage.shader = cloth.shader
	plumage.set_shader_parameter("beating",1.34)
	for j in 24:
		var obj := part(small,plumage,Vector3.ZERO,Vector3(1.21,.34,.44))
		obj.extra_cull_margin = 3
		flock.append(obj)

func thread_line(n: int, a: Vector3, b: Vector3) -> void:
	lines[n].transform = Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))).scaled_local(Vector3(.041,a.distance_to(b),.041)),(a+b)*.5)

func animate(w: Wing, players: PackedVector2Array, dt: float) -> void:
	time += dt
	var i := w.stage
	var p := Vector3(0,i*Wing.RISE,-i*Wing.PITCH)
	farewell = minf(1.,farewell+dt*.22) if w.victory else 0.
	remaining = Body.countdown(remaining,w.remaining,dt)
	brushed = Body.countdown(brushed,w.brushed,dt)
	var flight := 1.-remaining/Wing.FLIGHT if w.remaining else 0.
	if i < 3:
		var tips := w.ends(i)
		if i != seen_stage or not dt:
			span = tips
			fill = 0.
			seen_stage = i
		else:
			span = span.lerp(tips,1.-exp(-dt*8.))
	var lift := smoothstep(0,.17,flight)*(1.-smoothstep(.77,1.,flight))
	var travel := smoothstep(.14,.91,flight)
	var start := p+Vector3(0,.93,-12)
	var mid := (span.x+span.y)*.5
	var climb := Wing.RISE*smoothstep(.23,.69,flight)
	# The outside thermals loft the keel above the stone while the two
	# streams peel away around it. The cleft keeps the little bird low.
	if i < 3 and w.route[i] in [Wing.OUTSIDE,Wing.CROWN]:
		climb += 7.3*smoothstep(.17,.39,flight)*(1.-smoothstep(.49,.72,flight))
	bird.position = start+Vector3(mid*lift,2.1*lift+climb,-36*travel)
	bird.position += Vector3(-1.65*sin(PI*farewell),6.*farewell,-9.*farewell*farewell)
	bird.rotation.y = PI*(smoothstep(0,.19,flight)+smoothstep(.72,.98,flight))
	var visitor := Vector3(players[1].x,w.height(players[1])+Body.EYES[1],players[1].y)-bird.position
	var hug := i == 2 and visitor.length()<2.45 and visitor.x < -.4 and not w.remaining
	var focus := visitor
	if not hug:
		var human := Vector3(players[0].x,w.height(players[0])+Body.EYES[0],players[0].y)-bird.position
		if human.length() < visitor.length():
			focus = human
		if focus.length() > 2.5:
			focus = Vector3(1.37*sin(time*.72),0,3)
	bird.pose(time,dt,focus,hug,maxf(lift,float(w.victory)))
	trails(w,travel)
	sails(p,i)
	wing.visible = i < 3
	shadow.visible = i < 3 and not w.remaining
	for obj in lines+pegs+tufts+vents+bobbins:
		obj.visible = shadow.visible
	if i == 3:
		return
	membrane(w,p,lift,climb,travel,dt)
	cords(w,p,players)
	down(w,p,players)

func trails(w: Wing, travel: float) -> void:
	var i := w.stage
	for path: int in wakes:
		var idx := w.route.find(path)
		wakes[path].visible = idx >= 0
		if idx >= 0:
			wakes[path].material_override.set_shader_parameter("reach",minf(1.,travel*1.65) if idx == i else 1.)
		for marker: MeshInstance3D in lips[path]:
			var lit := idx >= 0 or (i < 3 and path in Wing.paths(i) and Wing.fits(path,w.ends(i)))
			marker.material_override = pearl if lit else bronze
			marker.scale.y = .38+.06*sin(time*3.) if lit else .34
			marker.position.y = Wing.RISE*floorf(-marker.position.z/Wing.PITCH)+(.72 if lit else .74)

func sails(p: Vector3, i: int) -> void:
	for j in flock.size():
		var a := j*2.4+time*(.18+.011*(j%3))
		var home := Vector3(0,36,-123) if i == 3 or j%3 == 0 else p+Vector3(0,11,-27)
		var orbit := Vector3(16*sin(a),4*cos(2*a)+j%5,6*cos(a))
		var star := Vector3((j%2*2-1)*(1+j/2)*1.44,1.+sin(j*.24)*4.,3)
		flock[j].position = home+orbit.lerp(star,smoothstep(0,1,farewell))
		flock[j].rotation.z = .31*cos(a)

func membrane(w: Wing, p: Vector3, lift: float, climb: float, travel: float, dt: float) -> void:
	var i := w.stage
	var tips := w.ends(i)
	var clear := false
	for path: int in Wing.paths(i):
		clear = clear or Wing.fits(path,tips)
	fill = move_toward(fill,float(clear),dt*1.7) if dt else float(clear)
	var recoil := sin(PI*brushed/64.)
	var mid := (span.x+span.y)*.5
	wing.position = p+Vector3(mid,2.57+lift+climb,-15.-32*travel+recoil)
	wing.scale = Vector3((span.y-span.x)*.5,1,1)*(1.-.985*smoothstep(.79,1.,travel))
	shadow.position = p+Vector3(mid,8.43,-23.)
	shadow.scale = wing.scale
	shadow.scale.y *= 1.12
	cloth.set_shader_parameter("fill",fill)
	cloth.set_shader_parameter("recoil",recoil)
	cloth.set_shader_parameter("beating",lift)
	imprint.set_shader_parameter("fill",fill)

func cords(w: Wing, p: Vector3, players: PackedVector2Array) -> void:
	var i := w.stage
	for role in 2:
		var s := Wing.side(i,role)
		var x := span[s]
		var taken := w.caught & (1<<role)
		if taken and w.groove(role,players[role]):
			x = players[role].x
		var peg := p+Vector3(x,.46 if role else .76,-9.57)
		bobbins[role].position = peg-Vector3.UP*(.08 if taken else 0.)
		pegs[role].position = peg-Vector3.UP*.23
		pegs[role].scale = Vector3(.24,.57 if role else 1.,.24)
		pegs[role].material_override = bronze
		var tip := wing.position+Vector3((2*s-1)*wing.scale.x,1.09,.73)
		var bend := peg.lerp(tip,.33)-Vector3.UP*(.09 if taken else .49)
		thread_line(role*3,peg,bend)
		thread_line(role*3+1,bend,tip)
		lines[role*3+2].visible = i == 2 and not w.remaining
		if i == 2:
			thread_line(role*3+2,peg,p+Vector3((role*2-1)*1.1,4.4,-7))

func down(w: Wing, p: Vector3, players: PackedVector2Array) -> void:
	var i := w.stage
	var mid := (span.x+span.y)*.5
	var recoil := sin(PI*brushed/64.)
	# Feathers in the low vents rise only in viable updrafts. The player
	# brushing past stirs the dormant vents without changing their direction.
	for j in vents.size():
		var notch := j%3
		var x: float = Wing.NOTCH[notch]*(Wing.side(i,1)*2-1)
		var loop := fposmod(time*.93+j*.37,1.)
		var rises := Wing.updraft(i,notch)
		var flutter := 1. if absf(players[1].x-x)<1.6 and w.groove(1,players[1]) else .5
		var y := .52+loop*1.25*flutter if rises else .25+flutter*.08*sin(time*4.+j)
		vents[j].position = p+Vector3(x+.47*sin(j+.63*loop),y,-9.7-.28*cos(j))
		vents[j].rotation.z = .42*sin(time*3.+j) if rises else PI/2
	for j in tufts.size():
		var loop := fposmod(time*.34+j*.173,1.)
		var x: float = [[-3.,-3.],[-10.,8.],[-6.,10.]][i][j%2]
		tufts[j].position = p+Vector3(x+1.22*sin(j*3.7+loop*6),2.+11*loop,-25.+cos(j*3.5))
		if w.brushed and j%3 == 0:
			tufts[j].position = wing.position+Vector3(span[j%2]-mid+recoil*sin(j)*2,1.-recoil*2+cos(j),recoil*3)
		tufts[j].rotation.z = .74*sin(j+time*2.)
