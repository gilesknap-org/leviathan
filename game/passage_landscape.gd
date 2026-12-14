extends Node3D

const Journey = preload("res://passage_journey.gd")
const Lantern = preload("res://passage_lantern.gd")
const Atrium = preload("res://atrium.gd")
const Art = preload("res://passage_art.gd")
const Passage = preload("res://passage.gd")
const Body = preload("res://body.gd")
const UP := Vector3.UP
var frames: Array[Node3D] = []
var hands: Array[Node3D] = []
var releases: Array[Node3D] = []
var flowers: Array[Node3D] = []
var wings: Array[Node3D] = []
var craft := Node3D.new()
var signet := Lantern.new()
var school: Array[Lantern] = []
var time := 0.
var ticks := 0.
var first := true
var hall: Atrium
var road: Journey
var art := Art.new()

func build(atrium: Atrium, journey: Journey) -> void:
	hall = atrium
	road = journey
	add_child(art)
	art.bud.radial_segments = 12
	art.bud.rings = 6
	add_child(craft)
	add_child(signet)
	signet.build()
	hall.paving(12,10,-91,hall.amber)
	# A brass threshold covers the joint with the old gangway.
	hall.piece(hall.blocks,hall.brass,Vector3(0,.002,-86.5),Vector3(6,.026,1.01))
	hall.lamp(Vector3(0,4,-92),"ffc781",3.,12.)
	for i in 2:
		var side := 2*i-1
		var pos: Vector2 = Journey.CUTS[i]
		var base := Vector3(pos.x,0.,pos.y)
		var frame := Lantern.cut(art,self,i+1)
		frame.position = base+UP*1.48
		frames.append(frame)
		for k in 2:
			var radius := 1.3+.27*k
			art.hoop(art.brass,base+UP*.025,radius,.068,Basis.IDENTITY)
			art.hoop(art.light[k],base+UP*.062,radius,.026,Basis.IDENTITY)
			hands.append(art.cast(Vector3.ZERO))
		for k in 12:
			var spoke := Basis(UP,k*TAU/12.)
			art.stamp(art.bud,art.oxide,base+spoke.z*.54,Vector3(.3,.22,1.22),spoke)
			art.stamp(art.bud,art.ivory,base+spoke.z*.72+UP*.12,Vector3(.04,.04,.56),spoke)
		art.cast(Vector3.ZERO)
		track(side)
		reel(side)
		hall.lamp(Vector3(side*9,6,-106),"8de6ef",4.,12.)
	ship()
	recovery()
	orchard()
	hall.flush()

func bank_point(side: int, d: float) -> Vector3:
	return Vector3(side*Journey.path(d),Journey.height(d),-d)

# The walkable surface is a ruled strip with horizontal cross sections.
# Build each row from the very same curve as movement and the camera.
func track(side: int) -> void:
	for half in 2:
		var start := Journey.FORK if half == 0 else Journey.PERCH+1.5
		var end := Journey.PERCH+1.5 if half == 0 else Journey.JOIN
		var strip := SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 41:
			var d := lerpf(start,end,k/40.)
			var p := bank_point(side,d)
			for s: int in [-1,1]:
				strip.set_normal(UP)
				strip.set_uv(Vector2(s,d))
				strip.add_vertex(p+Vector3.RIGHT*s*2.15)
			if k:
				for n in [-2,0,-1,-1,0,1]:
					strip.add_index(2*k+n)
			if k%2:
				art.stamp(art.block,art.brass,p,Vector3(4.27,.024,.032))
				art.stamp(art.bud,art.hairline,p+UP*.024,Vector3(.19,.035,.08))
			if k < 40:
				var tip := bank_point(side,lerpf(start,end,(k+1)/40.))
				for s: int in [-1,1]:
					var offset := Vector3.RIGHT*s*2.04
					art.bar(art.ivory,p+offset-UP*.14,tip+offset-UP*.14,.22,.39)
					art.bar(art.light[half],p+offset+UP*.075,tip+offset+UP*.075,.066,.055)
					art.bar(art.oxide,p+offset*.9,tip+offset*.9,.16,.04)
		var node := art.cast(Vector3.ZERO)
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.mesh = strip.commit()
		floor_mesh.material_override = art.enamel
		node.add_child(floor_mesh)
		wings.append(node)
	# A lattice of curling roots under each half of the living bridge.
	for strand in 5:
		var spine := PackedVector3Array()
		for k in 41:
			var d := Journey.FORK+k*.5
			var u := strand*TAU/5.+k*.27
			spine.append(bank_point(side,d)+Vector3(1.4*cos(u),-.92+.38*sin(u),0))
		hall.tube(hall.fin,spine,[.47],.72)
		for k in spine.size():
			spine[k].y += .35
		hall.tube(hall.mint if strand == 0 else hall.brass,spine,[.043])

func reel(side: int) -> void:
	var p := bank_point(side,Journey.PERCH)
	for i in 2:
		art.hoop(art.brass,UP*.06,1.5-i*.27,.081,Basis.IDENTITY)
		art.hoop(art.light[i],UP*.13,1.5-i*.27,.022,Basis.IDENTITY)
	for i in 20:
		var rot := Basis(UP,i*TAU/20)
		art.stamp(art.bud,art.ivory,rot.z*.8+UP*.08,Vector3(.14,.12,.86),rot)
	art.cast(p)
	var axle := Vector3(side*1.37,1.16,0)
	for i in 3:
		art.hoop(art.brass,axle,.81-i*.24,.059)
	for i in 12:
		var rot := Basis(Vector3.FORWARD,i*TAU/12)
		art.bar(art.light[i%2],axle+rot.y*.17,axle+rot.y*.78,.044,.05)
		art.stamp(art.bud,art.oxide,axle+rot.y*.88,Vector3(.16,.39,.13),rot)
	art.stamp(art.bud,art.pearl,axle,Vector3.ONE*.33)
	releases.append(art.cast(p))

func ship() -> void:
	var y := Journey.height(Journey.JOIN)
	art.stamp(art.block,art.enamel,Vector3.DOWN*.24,Vector3(6.8,.47,8.))
	for i in 21:
		var z := (i-10)*.38
		art.stamp(art.block,art.oxide,Vector3(0,-.025,z),Vector3(6.78,.05,.365))
		art.stamp(art.block,art.brass,Vector3(0,-.002,z),Vector3(.026,.018,.27))
	for side in [-1,1]:
		for k in 21:
			var t := k/20.
			var tip := Vector3(side*(3.38+.68*sin(t*PI)),.16+.54*pow(absf(2*t-1.),3.),4.-8.*t)
			var root := Vector3(side*2.92,-.83,tip.z)
			art.bar(art.brass,tip,root,.24,.28)
			art.stamp(art.bud,art.light[int(side>0)],tip,Vector3(.21,.32,.19))
		for k in 3:
			var rot := Basis(Vector3.FORWARD,side*(.46+.18*k))
			art.stamp(art.bud,art.oxide,Vector3(side*(2.48+.22*k),-1.17,0),Vector3(1.18,2.28,8.1),rot)
			if side < 0:
				art.hoop(art.brass,UP*.017,1.74+.23*k,.032,Basis.IDENTITY)
	art.hoop(art.pearl,UP*.019,2.07,.016,Basis.IDENTITY)
	art.cast(Vector3.ZERO,craft)
	art.stamp(art.block,art.oxide,Vector3.ZERO,Vector3(7.1,.33,2.))
	art.stamp(art.block,art.brass,UP*.17,Vector3(7.,.027,.16))
	art.cast(Vector3(0,y-.166,-117.))
	art.stamp(art.block,art.enamel,Vector3(0,-.26,0),Vector3(12,.52,10.))
	for i in 18:
		var rot := Basis(UP,i*TAU/18)
		art.stamp(art.bud,art.oxide,rot.z*3.,Vector3(1.25,.14,4.1),rot)
		art.stamp(art.bud,art.hairline,rot.z*3.+UP*.07,Vector3(.064,.028,3.9),rot)
	art.cast(Vector3(0,y,-175.))

# Each repaired nest sends up a different curl. The four streams are
# anchored at the actual wounds, visible behind both sides of the crossing.
func recovery() -> void:
	for i in 4:
		var nest: Vector2 = Passage.NESTS[i]
		var fish := Lantern.new()
		fish.build()
		fish.scale = Vector3.ONE*(.44+.06*i)
		school.append(fish)
		add_child(fish)
		for k in 12:
			var rot := Basis(UP,k*TAU/12)
			var lean := rot*Basis(Vector3.RIGHT,-.78)
			art.stamp(art.bud,art.oxide,lean.z*1.9,Vector3(.83,.46,4.1),lean)
			art.stamp(art.bud,art.light[i%2],lean.z*2.5+UP*.23,Vector3(.14,.13,2.61),lean)
		for k in 60:
			var t := k/60.
			var p := Vector3(2.4*sin(t*11.),1.6+8.*t,2.4*cos(t*11.))
			art.stamp(art.bud,art.pearl if k%4 else art.light[i%2],p,Vector3.ONE*(.11+.2*t))
		flowers.append(art.cast(Vector3(nest.x,0,nest.y)))

# Painted veins move with the curled canopy. Keep the darkest reds in
# the foreground and let the sky catch the thin outer edges.
func leaf(color: Color) -> ShaderMaterial:
	var mat := hall.paint("""
	render_mode cull_disabled;
	uniform vec3 dye : source_color;
	varying vec3 p;
	void vertex(){
		p=VERTEX;
		VERTEX.x+=.31*UV.y*UV.y*sin(TIME*.86+VERTEX.z*.3+VERTEX.x*.17);
	}
	void fragment(){
		float h=UV.y;
		float wave=sin(42.*h+UV.x*8.+sin(h*8.)+p.z);
		float vein=pow(max(0.,wave),12.);
		float fleck=sin(84.*p.y+13.*sin(5.*p.z))*sin(67.*p.x);
		vec3 c=dye*(.14+.87*h+.14*vein+.041*fleck);
		float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
		ALBEDO=c;
		EMISSION=c*(.05+.44*rim)+vec3(.8,.31,.08)*smoothstep(.82,.99,h);
		ROUGHNESS=.61;
	}""")
	mat.set_shader_parameter("dye",color)
	return mat

# Fan petals and long, bowed anthers shelter a single seed on the horizon.
func crown(grove: Node3D) -> void:
	var centre := Vector3(0,11.,-199.)
	for i in 24:
		var a := i*TAU/24.
		var d := Vector3(cos(a),sin(a),-.16)
		var side := Vector3(-d.y,d.x,0.)
		var root := centre+Vector3.FORWARD*2.
		var rim := root+d*4.+side*.95
		var end := centre+d*(8.+1.7*cos(5.*a))+Vector3.BACK*(1.+1.6*sin(a*7.))
		var tip := end+d*.62+side*.88+UP*.76
		grove.stem(grove.leaves[i%4],[root,rim*.6+root*.4,rim,end,tip],[.31,1.1,1.69,.62,.02],.32,9)
		grove.stem(grove.gold,[root,rim+Vector3.BACK*.65,end+Vector3.BACK*.24,tip],[.06,.05,.03,.01])
		for n in 4:
			grove.pearl(grove.milk,end.lerp(tip,n*.25),Vector3.ONE*.082)
		var peak := centre+d*4.+Vector3.BACK*(2.+sin(6.*a))
		grove.stem(grove.bark,[root,centre+d*2.8,peak-side,peak],[.09,.076,.052,.015])
		grove.pearl(grove.nectar,peak,Vector3(.31,.72,.31))
		var tail := centre+Vector3(d.x*6.,-21.,d.y*5.-4.)
		grove.stem(grove.moss,[root,root.lerp(tail,.45)+side*1.3,tail],[1.2,.39,.12])
		grove.pearl(grove.gold,tail+UP*3.,Vector3(.17,.58,.17))
	grove.pearl(grove.nectar,centre,Vector3(3.1,4.3,3.1))
	for i in 13:
		var a := TAU*i/13.
		var spine := PackedVector3Array()
		var widths := PackedFloat32Array()
		for j in 17:
			var t := j*PI/16.
			spine.append(centre+Vector3(1.72*sin(t)*cos(a+t*.41),-2.31*cos(t),1.72*sin(t)*sin(a+t*.41)))
			widths.append(.01+.13*sin(t))
		grove.stem(grove.milk if i%2 == 0 else grove.wine,spine,widths)
	hall.lamp(centre+UP*2.,"ffae44",8.,14.)

func orchard() -> void:
	var grove := preload("res://grove_art.gd").new()
	add_child(grove)
	grove.rng.seed = 1206
	grove.sphere.radial_segments = 10
	grove.sphere.rings = 5
	grove.petal_materials()
	for i in 4:
		grove.leaves[i] = leaf(grove.leaves[i].albedo_color)
	for i in 24:
		var side := 2*(i%2)-1
		var p := Vector3(side*(22.+2.8*sin(i*3.82)), -6.,-134.-i*3.)
		grove.tree(p,15.+7.*cos(i*2.1),2.+.47*sin(i*4.2),i%3 == 0)
		if i%3 == 0:
			grove.tree(p+Vector3(side*24,3,-20),34.+7.*sin(i),3.7,false)
	# A backlit crown and a curl of ribs bracket the last pool.
	grove.tree(Vector3(-12,-6,-218),27.,3.1,true)
	crown(grove)
	for side in [-1,1]:
		for i in 4:
			var path := PackedVector3Array()
			var line := PackedVector3Array()
			var widths := PackedFloat32Array()
			for k in 35:
				var t := k/34.
				var a := lerpf(-1.1,1.51,t)
				var p := Vector3(side*((11.+i)*cos(a)+2.6),6.+(12.+1.52*i)*sin(a),-125.-4.8*i-t*7.)
				path.append(p)
				var w := 1.63*(1.-t)+.16
				widths.append(w)
				line.append(p+Vector3(-side*cos(a),-sin(a),.14)*w)
			hall.tube(hall.ivory,path,widths,1.39,12)
			hall.tube(hall.amber,line,[.06])
		for j in 11:
			var p := Vector3(side*(6.+.66*sin(j*3.)),5.1,-170.-j)
			grove.pearl(grove.moss,p,Vector3(3.,3.,3.))
			for k in 14:
				var d := Vector3(side*(1.38+.8*sin(k*3.7)),2.+1.13*cos(k*2.3),sin(k*8.))
				grove.stem(grove.leaves[(k+j)%4],[p,p+d*.67+UP*.5,p+d],[.03,.34,.005],.32)
				if k%3 == 0:
					grove.pearl(grove.milk,p+d,Vector3(.1,.26,.1))
	# A rolling swarm of gold pollen traces the current against the blue.
	var dust := hall.paint("""
	render_mode unshaded;
	void vertex(){
		float f=float(INSTANCE_ID);
		VERTEX+=vec3(8.*cos(TIME*.64+f),19.*sin(f+TIME*.74),14.*sin(f+TIME*.44));
	}
	void fragment(){ALBEDO=vec3(3.,1.62,.5);}""")
	for i in 860:
		var pos := Vector3(grove.rng.randf_range(-23,23),grove.rng.randf_range(-3,25),grove.rng.randf_range(-196,-121))
		grove.pearl(dust,pos,Vector3.ONE*grove.rng.randf_range(.021,.079))
	grove.flush()
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = """
	shader_type sky;
	void sky(){
		vec3 d=EYEDIR;
		float h=smoothstep(-.06,.44,d.y);
		vec3 c=mix(vec3(.91,.45,.21),vec3(.035,.29,.5),h);
		float sun=distance(d,normalize(vec3(.36,.225,-1.)));
		float veil=sin(23.*d.y+sin(6.*d.x)+.4*sin(31.*d.x));
		c+=vec3(.16,.1,.1)*smoothstep(.62,1.,veil);
		COLOR=c+vec3(1.,.73,.32)*(.12/(.08+9.*sun*sun)+3.*(1.-smoothstep(.061,.066,sun)));
	}"""
	hall.env.sky = Sky.new()
	hall.env.sky.sky_material = sky
	hall.env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	hall.env.background_mode = Environment.BG_SKY
	hall.env.fog_sky_affect = .06

func advance(delta: float, distance: float, leader: float) -> void:
	time += delta
	var choice := road.choice()
	var step := 1. if first else delta
	for i in 2:
		frames[i].visible = not choice
		frames[i].position.y = 1.48+.11*sin(2.*time+i)
		frames[i].rotation.y = .22*sin(time+i)
		for k in 2:
			hands[i*2+k].visible = road.picks[k] == i+1
			var bridge := wings[i*2+k]
			var shown := choice != 0 if k == 0 else road.joined()
			bridge.position.y = move_toward(bridge.position.y,0. if shown else -1.9,step*4.)
		var pulled := road.lines.has(2*i-1)
		var reel_node := releases[i]
		reel_node.position.y = move_toward(reel_node.position.y,Journey.height(Journey.PERCH)-(2.7 if pulled else 0.),step*5.)
	for i in 4:
		var bud := flowers[i]
		bud.rotation.y = time*(.24 if i%2 else -.24)
		bud.scale = Vector3.ONE*move_toward(bud.scale.x,1. if choice else .001,step*1.1)
	ticks = Body.countup(ticks,road.flight,0. if first else delta)
	first = false
	craft.position = Vector3(0,Journey.height(Journey.JOIN),-Journey.boat(ticks))
	var day := smoothstep(112.,143.,distance)
	hall.env.fog_light_color = Color("284975").lerp(Color("44849b"),day)
	hall.env.ambient_light_energy = .42-day*.11
	hall.env.fog_density = .009+day*.007
	hall.key.light_color = Color("a4e7ff").lerp(Color("ffda94"),day)
	hall.key.light_energy = .88+day*.65
	if choice and not signet.design:
		signet.carry(choice)
	var ahead := 94.
	if choice:
		ahead = clampf(leader+5.,94.,Journey.boat(ticks)+7.)
		if ticks > 0.:
			ahead = Journey.boat(ticks)+7.
		if ticks >= Journey.DURATION:
			ahead = maxf(ahead,leader+6.)
	# Fly around the muscle on the side the players chose. Both clients
	# use the same leader, even if one player stays behind to watch.
	var curve := smoothstep(94.,99.,ahead)*(1.-smoothstep(106.,116.,ahead))
	var x := (2*choice-3)*7.6*curve
	var leave := smoothstep(Journey.SHORE-1.,Journey.END,leader)
	var fly := Vector3(x+leave*8.,Journey.height(ahead)+2.92+leave*4.,-ahead-10.*leave)
	signet.rotation.y = -PI*leave
	signet.position = fly+Vector3(.68*sin(time*.79),.24*sin(time*1.71),0.)
	signet.swim(time)
	for i in 4:
		var fish := school[i]
		fish.visible = choice != 0
		if fish.visible:
			var origin := flowers[i].position+UP*6.
			var side := 2*(i%2)-1
			var join := smoothstep(110.+2.*i,130.+2.*i,leader)
			var end := Vector3(side*(3.6+i*.8+leave*8.),10.+1.2*sin(i*4.)+leave*3.,-ahead-i*.8-leave*11.)
			fish.position = origin.lerp(end,join)+Vector3(sin(time+i),.57*cos(1.35*time+i),0)
			fish.position.x += side*5.*sin(PI*join)
			fish.rotation.y = PI*(1.-join-side*leave)
			fish.swim(time+i*2.)
