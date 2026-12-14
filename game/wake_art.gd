extends "res://horizon_view.gd"

# Keep Horizon's eye, four rotary shutters, bearings, shoal and entire closing
# performance. The new stage machinery lives outside that view's state.
const Body = preload("res://body.gd")
const Wake = preload("res://wake.gd")
const BONE := Color("d3d4bc")
const INK := Color("112338")
const COPPER := Color("dc9147")
const FOAM := Color("a3deff")
const UP := Vector3.UP
var disk := CylinderMesh.new()
var surf := ShaderMaterial.new()
var breakwaters: Array[Node3D] = []
var bridges: Array[Node3D] = []
var ports: Array[Node3D] = []
var fins: Array[Node3D] = []
var folds: Array[Node3D] = []
var shells: Array[Node3D] = []
var pipes: Array[MeshInstance3D] = []
var strands: Array[MeshInstance3D] = []
var whistles: Array[Node3D] = []
var doors: Array[Node3D] = []
var traces: Array[MeshInstance3D] = []
var droplets: Array[MeshInstance3D] = []
var tips: Array[MeshInstance3D] = []
var names: Array[Label3D] = []
var guide: Label3D
var hinge_pin: Node3D
var flood: MeshInstance3D
var bell: Node3D
var baffle: Node3D
var lock: Node3D
var span: Node3D
var eye: Node3D
var halo: OmniLight3D
var age := 0.
var run_ticks := 0.
var previous := -1

func group(parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node

# Batch identical static parts per articulated piece.
func cast(parent: Node3D) -> void:
	var sets := {}
	for child in parent.get_children():
		if child is MeshInstance3D and child.mesh in [orb,box,disk]:
			var key := [child.mesh,child.material_override]
			if not sets.has(key):
				sets[key] = []
			sets[key].append(child)
	for key: Array in sets:
		var items: Array = sets[key]
		if items.size() < 3:
			continue
		var batch := MultiMesh.new()
		batch.mesh = key[0]
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.instance_count = items.size()
		for i in items.size():
			batch.set_instance_transform(i,items[i].transform)
			items[i].free()
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = key[1]
		if key[1].emission_enabled:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

func bar(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color, power := 0.) -> MeshInstance3D:
	var piece := shape(parent,box,(a+b)/2,Vector3(width,width,a.distance_to(b)),color,power)
	piece.quaternion = Quaternion(Vector3.BACK,a.direction_to(b))
	return piece

func lamp(parent: Node3D, pos: Vector3, color: Color, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = pos
	light.light_color = color
	light.omni_range = reach
	light.light_energy = 2.
	return light

func _sky() -> void:
	sunrise = ShaderMaterial.new()
	sunrise.shader = Shader.new()
	sunrise.shader.code = """shader_type sky;
	uniform float morning = 0.;
	void sky() {
		vec3 d = EYEDIR;
		float h = max(0.,d.y);
		vec2 q = d.xz/(h+.12);
		float mist = sin(q.x*2.+sin(q.y*5.))+.34*sin(q.y*10.+q.x*6.);
		vec3 sky = mix(vec3(.007,.01,.058),vec3(.04,.33,.64),morning);
		vec3 rim = mix(vec3(.48,.13,.17),vec3(1.,.45,.22),morning);
		sky = mix(sky,rim,exp(-9.*h));
		sky += vec3(.08,.34,.31)*exp(-abs(h-.4)*4.)*smoothstep(.0,1.55,mist)*(1.-morning);
		vec2 cell = q*136.;
		float star = fract(sin(dot(floor(cell),vec2(43.17,17.41)))*13716.);
		sky += vec3(.8,.9,1.)*smoothstep(.989,1.,star)*smoothstep(.1,.4,h)*(1.-morning);
		float r = distance(d,normalize(vec3(.38,mix(-.16,.32,morning),-1.)));
		sky += vec3(1.,.55,.27)*(1.6*exp(-5.*r)+2.*(1.-smoothstep(.113,.115,r)));
		COLOR = sky;
	}"""
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sunrise
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6c8fa")
	env.ambient_light_energy = .49
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_radius = .76
	env.fog_enabled = true
	env.fog_density = .003
	env.fog_light_color = Color("647898")
	env.fog_sky_affect = .05
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	beam = DirectionalLight3D.new()
	beam.light_color = Color("ffd5a9")
	beam.rotation_degrees = Vector3(-21,159,0)
	beam.shadow_enabled = true
	beam.directional_shadow_max_distance = 59
	add_child(beam)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(400,400)
	mesh.subdivide_width = 240
	mesh.subdivide_depth = 240
	var water := shape(self,mesh,Vector3.DOWN*1.38,Vector3.ONE,TEAL)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surf.shader = Shader.new()
	surf.shader.code = """shader_type spatial;
	render_mode unshaded;
	uniform float morning = 0.;
	varying vec3 w;
	void vertex(){
		VERTEX.y += .17*sin(.42*VERTEX.x+.68*VERTEX.z+TIME)+.09*sin(.86*VERTEX.z-1.8*TIME);
		w = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	}
	void fragment(){
		vec2 a = w.xz;
		float t = TIME;
		float f = 1.-smoothstep(.06,.37,length(dFdy(a)));
		float l = sin(a.y*3.4+sin(a.x*1.2+t)+t*2.);
		float b = sin(a.y*7.+sin(a.x*3.-t)-t*2.3);
		float c = sin(.42*a.x+.68*a.y+t);
		vec3 n = normalize(vec3(.08*c+.05*l*f,1.,.15*c+.1*l+.13*b*f));
		vec3 v = reflect(normalize(w-CAMERA_POSITION_WORLD),n);
		float glint = max(0.,dot(v,normalize(vec3(.38,mix(-.16,.32,morning),-1.))));
		float grain = sin(a.y*18.+sin(a.x*7.-t*3.)+sin(a.x*2.+a.y*5.)+t*3.);
		vec3 water = mix(vec3(.002,.008,.026),vec3(.012,.16,.21),.42+.23*c+.22*l+.15*grain*f);
		water *= .45+.55*morning;
		water += vec3(.04,.14,.15)*smoothstep(1.5,2.,grain+l)*f;
		water += vec3(.025,.11,.12)*smoothstep(1.21,2.,b+l)*f;
		water += vec3(.08,.12,.21)*exp(-abs(v.y)*5.);
		ALBEDO = water+vec3(1.,.52,.23)*(.2+.8*morning)*(pow(glint,27.)*.48+pow(glint,360.)*4.);
	}"""
	water.material_override = surf

func _basin() -> void:
	disk.height = 1.
	disk.radial_segments = 64
	var floor_node := group(self)
	shape(floor_node,disk,Vector3.DOWN,Vector3(26,2,26),DEEP)
	for r: float in [2.6,3.,7.2,7.4,12.55,12.88]:
		ring(floor_node,Vector3.ZERO,r,.075,COPPER)
	for i in 96:
		var a := TAU*i/96
		var ray := Vector3(sin(a),0,cos(a))
		shape(floor_node,box,ray*12.1,Vector3(.064,.034,.55 if i%4==0 else .22),PEARL,.8).rotation.y = a
		if i%6 == 0:
			bar(floor_node,ray*3,ray*12,.033,GOLD)
			shape(floor_node,orb,ray*7.3,Vector3(.25,.12,.25),PEARL,1.)
	for i in 24:
		var a := TAU*i/24.
		var root := Vector3(sin(a),0,cos(a))*(46+7*sin(5*a))
		if root.z < -14 and absf(root.x) < 27:
			continue
		for k in 4:
			var tip := root+Vector3(1.9*k,0,1.4*k)
			var h := 9.+7.*cos(3.*a)-k*1.6
			shape(floor_node,orb,tip-UP*4,Vector3(6,absf(h)*2+8,5),TEAL if k else INK).rotation.z = -.42*sin(a)
			var angle := -.42*sin(a)
			var cap := tip-UP*4+UP.rotated(Vector3.BACK,angle)*(absf(h)+3.74)
			shape(floor_node,orb,cap,Vector3(.39,1.7,.36),JADE,1.2).rotation.z = angle
	cast(floor_node)
	curtain = group(self)
	for s: int in [-1,1]:
		var fold := group(curtain)
		folds.append(fold)
		for i in 24:
			var x := (i+.5)*s*1.35
			var h := 26.+3.*sin(i*.3)
			var z := -37.+absf(x)*.09
			var cloth := shape(fold,box,Vector3(x,h*.5-3,z),Vector3(1.83,h,.14),INK if i%2 else DEEP)
			cloth.rotation.y = .65 if i%2 else -.65
			if i in [3,15]:
				bar(fold,Vector3(x,-2,z+1),Vector3(x,h-3,z+1),.13,JADE,2.4)
				ring(fold,Vector3(x,7,z+1),1.1,.1,COPPER).rotation.x = PI/2
		cast(fold)
		var tower := group(self,Vector3(29*s,0,-34))
		for i in 5:
			shape(tower,orb,Vector3(s*1.65*i,1,0),Vector3(4,54-6*i,5),BONE if i%2 else GOLD).rotation.z = -.19*s
		ring(tower,Vector3(3*s,20,3),4,.28,PEARL,1.6).rotation.x = PI/2
		cast(tower)

# Every strip has a rolled bronze edge and a narrow ceramic repair at the joint.
func deck(parent: Node3D, x: float, z: float, w: float, length: float, color := DEEP, rise := 0.) -> void:
	var root := group(parent,Vector3(x,rise*.5,z))
	root.rotation.x = atan2(rise,length)
	var depth := Vector2(length,rise).length()
	shape(root,box,Vector3.DOWN*.42,Vector3(w,.84,depth),color)
	for s: int in [-1,1]:
		var edge := Vector3(s*(w*.5-.18),.012,0)
		shape(root,box,edge,Vector3(.12,.04,depth),GOLD)
		shape(root,box,edge*.95,Vector3(.024,.035,depth),PEARL,.68)
		for i in int(depth):
			var p0 := edge+Vector3(0,.038,i+.5-depth*.5)
			shape(root,orb,p0,Vector3(.09,.045,.09),PEARL if i%4 else JADE,.65)
	cast(root)

func socket(parent: Node3D, point: Vector3, color: Color, height := .5) -> void:
	var base := group(parent,point)
	ring(base,UP*.026,1.28,.1,COPPER)
	ring(base,UP*.05,1.08,.046,color,1.9)
	for i in 18:
		var ray := Vector3.BACK.rotated(UP,TAU*i/18)
		shape(base,box,ray*1.18+UP*.06,Vector3(.072,.062,.17),PEARL).rotation.y = TAU*i/18
	for s: int in [-1,1]:
		var foot := Vector3(s*.92,0,0)
		shape(base,disk,foot+UP*height*.5,Vector3(.17,height,.17),GOLD)
		shape(base,orb,foot+UP*height,Vector3.ONE*.22,color,2.)
	cast(base)

func arch(parent: Node3D, x: float, width: float) -> void:
	var gate := group(parent,Vector3(x,0,-.55))
	for s: int in [-1,1]:
		for dz in 3:
			var p0 := Vector3(s*width,.1,dz*.82-.82)
			shape(gate,orb,p0,Vector3(.68,4.,.8),BONE).rotation.z = .18*s
			shape(gate,orb,p0+Vector3(-s*.32,.65,.2),Vector3(.16,.82,.14),JADE,1.4)
	shape(gate,box,UP*1.42,Vector3(2*width,.16,2.4),GOLD)
	for i in 7:
		shape(gate,box,Vector3(0,1.343,i*.34-1),Vector3(2*width,.012,.036),JADE,1.4)
	for i in 2:
		var mound := Vector3(maxf(width,21.35-x)+.64*i,1.4,-i-1.)
		shape(gate,orb,mound,Vector3(1.1,5.6-i,1.4),TEAL).rotation.z = -.27
	lamp(gate,Vector3(0,1,.4),JADE,3.2)
	cast(gate)

func wing(which: int) -> void:
	var root := group(self)
	breakwaters.append(root)
	root.scale.x = 1 if which == Wake.DAWN else -1
	var wood := group(root)
	var shelf := group(wood,UP*.009)
	deck(shelf,18.5,3,21,6)
	var fan := group(wood,Vector3(13,0,-19))
	shells.append(fan)
	deck(wood,16,-1.1,4,2.2)
	deck(wood,16,-4.1,10,3.8)
	deck(wood,16,-11.5,2.,3,TEAL)
	deck(wood,25,-4.5,7.,9.,TEAL,2.52*which)
	var balcony := group(wood,UP*2.52*which)
	deck(balcony,25,-11,7,4,TEAL)
	for i in 2:
		var x := 13.+6*i
		deck(wood,x,-12.5,4,13)
		socket(wood,Vector3(x,0,-17),COLORS[which])
		bar(wood,Vector3(x,.035,-16),Vector3(x,.035,-4),.075,COPPER,.5)
		ring(wood,Vector3(x,.035,-9),.65,.12,PEARL,.55)
		socket(balcony,at(Wake.BEDS[i],0),COLORS[1-which])
		# The two exposed pipe beds physically show straight and crossed.
		for k: int in [-1,1]:
			var bed_x: float = Wake.BEDS[i].x
			bar(balcony,Vector3(bed_x+k*.46,.18,-10.45),Vector3(bed_x+(1-2*i)*k*.46,.18,-11.55),.1,COPPER,1.)
		for k in 15:
			var a := (k-7)*.2
			var edge := Vector3(x+sin(a)*2.4,.12,-17-cos(a)*2.4)
			if i == 0:
				var h := .64+3.4*(1.-absf(a)*.59)
				edge -= fan.position
				var shell := shape(fan,orb,edge+UP*h*.35,Vector3(.69,h,.55),BONE)
				shell.rotation.z = -.45*a
				shape(fan,orb,edge+UP*h*.69,Vector3(.17,.35,.16),AMBER,2.)
			else:
				shape(wood,orb,edge,Vector3(.52,.36,.57),FOAM,.9)
		for k in 3:
			ring(wood,Vector3(19,.05,-17),.36+k*.25,.052,FOAM,1.)
	cast(fan)
	if which == Wake.DAWN:
		socket(wood,Vector3(16,0,-4),AMBER)
	else:
		for lane in 2:
			var whistle := group(root,Vector3(13+6*lane,.52,-17))
			whistles.append(whistle)
			for j in 3:
				var pipe := Vector3(j*.18-.18,0,0)
				shape(whistle,disk,pipe,Vector3(.15,.69-j*.14,.15),COPPER)
				ring(whistle,pipe+UP*(.33-j*.07),.12,.05,JADE,2.)
			ring(whistle,Vector3.ZERO,.56,.045,FOAM,1.2).rotation.x = PI/2
	for k: int in [-1,1]:
		var end := Vector3(25+2*k,2.52*which+.07,-9)
		var start := Vector3(25+k*.78,.07,0)
		bar(wood,start,end,.155,GOLD)
		bar(wood,start+UP*.08,end+UP*.08,.042,COLORS[1-which],1.1)
		for j in 8:
			var mid := start.lerp(end,(j+.5)/8.)
			shape(wood,box,mid,Vector3(.28,.21,.12),COPPER)
			shape(wood,orb,mid+UP*.12,Vector3.ONE*.08,PEARL,1.4)
	bar(wood,Vector3(13,.045,-4),Vector3(19,.045,-4),.085,COPPER,.55)
	arch(wood,25 if which == 0 else 16,3.65 if which == 0 else 2.18)
	if which == 1:
		socket(wood,at(Wake.PIVOT,1.13),AMBER,.78)
	# A curved row of storm teeth wraps the shared observation deck.
	for i in 13:
		var foot := Vector3(12+i*1.34,0,6.)
		var h := 1.7+1.7*pow(cos(i*PI/6.),4)
		shape(wood,orb,foot,Vector3(.92,h*2.,1.1),TEAL).rotation.x = .38
		shape(wood,orb,foot+Vector3(0,h*.81,h*.36),Vector3(.23,.48,.26),FOAM,1.4)
	for z in [1.54,5.45]:
		bar(wood,Vector3(11,.05,z),Vector3(28,.05,z),.05,FOAM,1.12)
	var door := group(root,Vector3(19.45,0,1.36))
	doors.append(door)
	for i in 31:
		var x := (i-15)*.55
		shape(door,orb,Vector3(x,.08,0),Vector3(.57,.84,.34),BONE)
		shape(door,orb,Vector3(x,.44,0),Vector3(.15,.17,.16),FOAM,2.)
	cast(door)
	cast(wood)

func prow(s: int) -> void:
	var root := group(self)
	bridges.append(root)
	root.position.y = .016
	deck(root,3.5*s,-13,7,7,BONE)
	for lane in 2:
		var loc := Wake.footprint(int(s>0),lane)
		var path := group(root)
		deck(path,loc.x,-20,3.3 if lane == 0 else 3.,7,TEAL)
		for reach in 2:
			var point := Wake.footprint(int(s>0),lane+2*reach)
			socket(path,at(point,0),JADE if s > 0 else AMBER,.86 if reach else 1.23)
			for notch in 2-reach:
				var a := Vector3(loc.x,.04,point.y+1.4+notch*.24)
				shape(path,orb,a,Vector3(1.67,.05,.15),PEARL,.65)
		cast(path)
	var port := group(self,Vector3(4.95*s,0,-26))
	ports.append(port)
	for i in 7:
		var foot := Vector3(i*.68*s,1,-i*.62)
		shape(port,orb,foot,Vector3(2.,19.-i*1.95,2.),BONE if i%2 else GOLD).rotation.z = -.12*s
		shape(port,orb,foot+Vector3(0,6-i*.67,1),Vector3(.23,.74,.23),FOAM,2.)
	cast(port)

func assemble() -> void:
	for i in 2:
		wing(i)
		prow(2*i-1)
	# A private travelling pin between my two rails reads the other
	# player's line. One band at the near stop, two at the far stop.
	hinge_pin = group(self)
	var dye: Color = COLORS[role]
	ring(hinge_pin,UP*1.12,.38,.094,COPPER).rotation.x = PI/2
	shape(hinge_pin,orb,UP*1.12,Vector3.ONE*.39,dye,2.)
	for side in [-1,1]:
		for j in 5:
			var vane := shape(hinge_pin,orb,Vector3(side*(.48+j*.23),1.12-j*.09,0),Vector3(.25,.74-j*.1,.13),dye,.55)
			vane.rotation.z = -.73*side
	cast(hinge_pin)
	span = group(self,UP*.029)
	deck(span,0,-24.5,9.9,16,TEAL)
	for i in 32:
		var x := (1 if i%2 else -1)*4.66
		shape(span,orb,Vector3(x,0,-17-(i>>1)),Vector3(.9,.62,1.4),BONE)
	cast(span)
	bell = group(self)
	for i in 8:
		ring(bell,UP*(.14+i*.07),.36-.14*sin(i*.29),.086,COPPER if i%3 else AMBER,1.)
	shape(bell,orb,Vector3.ZERO,Vector3.ONE*.23,AMBER,2.)
	ring(bell,UP*.76,.19,.052,GOLD).rotation.x = PI/2
	baffle = group(self)
	for i in 11:
		var angle := (i-5)*.22
		shape(baffle,orb,Vector3(sin(angle),.93,-.74*cos(angle)),Vector3(.31,1.8,.27),COPPER if i%2 else BONE)
		shape(baffle,orb,Vector3(sin(angle),1.76,-.74*cos(angle)),Vector3.ONE*.15,AMBER,2.)
	cast(baffle)
	lock = group(self)
	ring(lock,UP*.26,.97,.15,COPPER)
	for i in 8:
		var a := i*PI/4.
		shape(lock,orb,Vector3(sin(a),.3,cos(a))*.87,Vector3.ONE*.25,JADE,1.8)
	flood = shape(self,box,Vector3.ZERO,Vector3(2.1,.26,3.),TEAL,.9)
	for i in 8:
		traces.append(shape(self,box,Vector3.ZERO,Vector3.ONE,AMBER,2.))
	for i in 20:
		pipes.append(shape(self,orb,Vector3.ZERO,Vector3.ONE*.115,JADE,1.8))
	for i in 2:
		strands.append(shape(self,box,Vector3.ZERO,Vector3.ONE,COLORS[1-i],1.5))
	for i in 26:
		droplets.append(shape(self,orb,Vector3.ZERO,Vector3.ONE*.18,FOAM,2.4))
	for i in 2:
		tips.append(ring(self,Vector3.ZERO,1.51,.14,COLORS[i],2.6))
	for i in 4:
		var signpost := label(at(Wake.POINTS[i],1.8),PEARL)
		signpost.text = Wake.WINDS[i]
		signpost.no_depth_test = false
		signpost.visibility_range_begin = 3.5
		signpost.pixel_size = .008
		names.append(signpost)
	guide = label(Vector3.ZERO,PEARL)
	guide.no_depth_test = false
	guide.visibility_range_begin = 2.4
	guide.pixel_size = .009

func _sentinel() -> void:
	super._sentinel()
	eye = group(core)
	shape(eye,orb,Vector3(0,0,1.05),Vector3(1.44,2.,.32),INK)
	shape(eye,orb,Vector3(0,0,1.2),Vector3(.32,1.43,.19),PEARL,3.)
	halo = lamp(core,Vector3.BACK*2.,RED,14)
	for s: int in [-1,1]:
		var fin := group(core,Vector3(s*2.,0,-1.4))
		fins.append(fin)
		for j in 13:
			var t := j/12.
			var a := Vector3(s*(1.+2.3*sin(t*PI)),1.6-4*t,0)
			var b := Vector3(s*(11.-7.*t),4.-13.*t+2.6*sin(t*PI),-2.+4.*t)
			var vane := shape(fin,orb,(a+b)/2.,Vector3(1.46,a.distance_to(b),.79),TEAL if j%3 else INK)
			vane.quaternion = Quaternion(UP,a.direction_to(b))
			bar(fin,a+Vector3.BACK*.42,b+Vector3.BACK*.18,.096,COPPER)
			for k in 3:
				var p0 := a.lerp(b,.55+.19*k)+Vector3.BACK*.42
				shape(fin,orb,p0,Vector3.ONE*(.21-.037*k),JADE if k else PEARL,2.)
		cast(fin)

func route(w: Wake) -> PackedVector3Array:
	var path := PackedVector3Array()
	if w.stage >= Wake.PROW:
		return path
	var nodes := PackedVector2Array()
	if w.first < 0:
		# A loose bell runs into the quiet pool. At Dusk bubbles climb back
		# to the starting lip instead, even before anyone takes the whistle.
		nodes = PackedVector2Array([Wake.NODES[2],Vector2(19,-4),Wake.NODES[3],Wake.NODES[4]])
	else:
		var step := 1 if w.last >= w.first else -1
		for j in range(w.first,w.last+step,step):
			var loc: Vector2 = Wake.NODES[j]
			if j == Wake.FORK and nodes.size():
				nodes.append(Vector2(nodes[-1].x,-4))
			if nodes.size() and nodes[-1] == Wake.NODES[Wake.FORK]:
				nodes.append(Vector2(loc.x,-4))
			nodes.append(loc)
	if w.stage == Wake.DUSK:
		nodes.reverse()
	for point in nodes:
		path.append(at(Wake.side(w.stage,point),.15))
	if w.parked and w.outlet() >= 0 and nodes[-1] != Wake.NODES[w.outlet()]:
		path.append(at(Wake.side(w.stage,Vector2(16,-19.8)),1.1))
		path.append(at(Wake.side(w.stage,Wake.NODES[w.outlet()]),.15))
	return path

func sample(path: PackedVector3Array, phase: float) -> Vector3:
	var t := clampf(phase,0.,1.)*(path.size()-1)
	var i := floori(t)
	return path[i].lerp(path[mini(i+1,path.size()-1)],t-i)

func preview(w: Wake, players: PackedVector2Array, path: PackedVector3Array) -> void:
	var east := w.stage == Wake.DAWN
	flood.visible = w.flooded
	flood.position = at(w.side(w.stage,Vector2(16,-11.5)),.05)
	bell.visible = east
	bell.position = at(Wake.NODES[Wake.FORK],.54)
	if east and w.first >= 0:
		bell.position = at(Wake.NODES[w.last],.42) if w.parked else at(players[0],1.)+Vector3(.68,0,.14)
	bell.rotation.z = .19*sin(4.*clock)
	lock.visible = east and w.bed != Wake.LOOSE
	if lock.visible:
		lock.position = at(Wake.BEDS[w.bed],0)
	baffle.visible = w.stage == Wake.DUSK
	if baffle.visible:
		var grip := w.side(w.stage,Wake.PIVOT if w.bed == Wake.LOOSE else Wake.BEDS[w.bed])
		if w.hauling:
			# The curved slats sweep 1.1 m from the pivot as the panel turns.
			grip = players[0]+Vector2(-1.55,0)
		baffle.position = at(grip,Wake.height(grip))
		baffle.rotation.y = clampf((grip.x+25.)*.45,-1.,1.)
	# Follow the bubbles from either seat out to the actual outlet.
	for i in pipes.size():
		var bubble := pipes[i]
		bubble.visible = w.stage < Wake.PROW
		if not bubble.visible:
			continue
		var seat := i%2 if w.bed == Wake.LOOSE or w.hauling else w.bed
		var t := fposmod(clock*.42-i*.047,1.)
		var start := w.side(w.stage,Wake.BEDS[seat])
		var exit := w.outlet()
		if exit < 0:
			var from := w.side(w.stage,Vector2(25,0))
			var loc := from.lerp(start,t)
			bubble.position = at(loc,w.height(loc)+.27+.17*sin(PI*t))
		else:
			var end := w.side(w.stage,Wake.NODES[exit])
			bubble.position = at(start.lerp(end,t),lerpf(w.height(start),0.,t)+.36+sin(PI*t)*1.7)
	for i in 2:
		whistles[i].visible = w.stage == Wake.DUSK and (w.first < 0 or w.first == 4*i)
		whistles[i].position.y = .6+.12*sin(clock*2.8)
	for i in traces.size():
		var line := traces[i]
		line.visible = i+1 < path.size() and w.first >= 0
		if line.visible:
			line.position = path[i].lerp(path[i+1],.5)
			line.quaternion = Quaternion(Vector3.BACK,path[i].direction_to(path[i+1]))
			line.scale = Vector3(.075,.075,path[i].distance_to(path[i+1]))
	for i in droplets.size():
		var drop := droplets[i]
		drop.visible = path.size() > 1
		if drop.visible:
			var t := fposmod(clock*.28-i*.025,1.)
			drop.position = sample(path,t)+UP*(.12+.29*pow(sin(t*TAU*3),2))
			drop.scale = Vector3.ONE*(.28-i*.007)
	for i in 2:
		var tip := tips[i]
		tip.visible = false
		if w.stage == Wake.PROW and w.prints[i] != Wake.EMPTY:
			tip.visible = true
			tip.scale = Vector3.ONE
			tip.position = at(w.footprint(i,w.prints[i]),.14)
		elif w.stage < Wake.PROW:
			var index := w.outlet() if i == 0 else w.last
			if index >= 0:
				tip.visible = true
				tip.position = at(w.side(w.stage,Wake.NODES[index]),.19+.11*i)
				tip.scale = Vector3.ONE*(1.+.14*sin(clock*4.+i))

func guardian(w: Wake, path: PackedVector3Array, phase: float) -> void:
	hinge_pin.visible = w.stage == Wake.PROW and w.hinge(role) != Wake.EMPTY
	if hinge_pin.visible:
		var site := Wake.footprint(role,2*w.hinge(role))
		hinge_pin.position = Vector3((2*role-1)*3.75,.08*sin(clock*2),site.y)
	core.visible = w.stage < Wake.HOME
	thread.visible = w.stage < Wake.PROW
	for i in 2:
		strands[i].visible = w.stage == Wake.PROW and w.prints[1-i] != Wake.EMPTY
	if not core.visible:
		return
	var destination := Vector3(0,.12,-22)
	var perch := Vector3(0,8,-25)
	if w.stage < Wake.PROW:
		var t := fposmod(clock*.28,1.) if not w.run else smoothstep(.08,.82,phase)
		destination = sample(path,t)
		var sign_x := 1 if w.stage == Wake.DAWN else -1
		perch.x = sign_x*(11.+.26*absf(destination.x))
		perch = Vector3(0,7,-19).lerp(perch,smoothstep(1.,6.,age))
		if w.run:
			var leap := smoothstep(.0,.37,phase)
			perch = perch.lerp(destination+Vector3(0,6.,-4),leap)
			perch.y -= 5.*smoothstep(.7,1.,phase)
	else:
		if w.run:
			perch.z += (-10. if w.fits() else 2.)*smoothstep(.0,1.,phase)
			perch.y -= (14. if w.fits() else 3.)*smoothstep(.35,1.,phase)
	core.position = perch+UP*.43*sin(clock)
	core.rotation.z = sin(clock*.59)*.09
	eye.position = Vector3(clampf((destination.x-perch.x)*.082,-.38,.38),-.22,0)
	for i in 4:
		shutters[i].rotation.z = i*PI/2+clock*.16
		shutters[i].visible = i >= w.stage
		shutters[i].position.y = -13.*smoothstep(.78,1.,phase) if i == w.stage and w.fits() else 0.
	for i in 2:
		var angle := .18*sin(clock*1.46+i*.6)-.12
		var fold := w.stage == Wake.PROW and w.folded(i)
		if w.stage == Wake.PROW:
			angle = (-.75 if fold else .32)+.04*sin(clock)
			fins[i].position.z = [-1.4,-3.,.9][w.hinge(i)+1]
		fins[i].rotation.z = angle*(2*i-1)
		fins[i].rotation.y = (2*i-1)*(1.51 if fold else .22*sin(clock*.85)+.26*phase)
		if strands[i].visible:
			var source := core.transform*fins[i].transform*Vector3((2*i-1)*7.,0.,0.)
			var end := tips[1-i].position
			strands[i].position = source.lerp(end,.5)
			strands[i].quaternion = Quaternion(Vector3.BACK,source.direction_to(end))
			strands[i].scale = Vector3(.075,.075,source.distance_to(end))
	thread.position = core.position.lerp(destination,.5)
	thread.quaternion = Quaternion(Vector3.BACK,core.position.direction_to(destination))
	thread.scale = Vector3(.052,.052,core.position.distance_to(destination))

func perform(w: Wake, players: PackedVector2Array, delta: float) -> void:
	var changed := previous != w.stage
	if changed or not delta:
		age = 6. if not delta and (w.stage > 0 or w.run) else 0.
		previous = w.stage
	age += delta
	p.stage = 3
	p.song = w.song
	p.home = w.home
	p.victory = w.victory
	if changed and w.stage == Wake.HOME:
		stage = -1
	super.update(delta,players)
	var morning := smoothstep(0.,1150.,float(w.home))
	surf.set_shader_parameter("morning",morning)
	beam.light_energy = .87+morning
	for i in 3:
		shoal[i].visible = w.song == 6
		# Compensate for walking nineteen metres farther out to sea.
		shoal[i].position.z -= 19.
		shoal[i].position.y -= (1.-smoothstep(160.+i*259.,710.+i*259.,float(w.home)))*9.
	run_ticks = Body.countdown(run_ticks,w.run,delta)
	var phase := 1.-run_ticks/Wake.RUN if w.run else 0.
	var fall := smoothstep(.74,1.,phase) if w.fits() else 0.
	var path := route(w)
	preview(w,players,path)
	guardian(w,path,phase)
	for i in 2:
		breakwaters[i].visible = i <= w.stage
		var open := 1. if w.stage > 1-i else (fall if w.stage == 1-i else 0.)
		bridges[i].visible = open > 0
		bridges[i].position.y = .016-3.*(1.-open)
		folds[i].position.x = (2*i-1)*open*4.
		shells[i].rotation.x = -1.67*(1. if w.stage > i else (fall if w.stage == i else 0.))
		ports[i].visible = w.stage == Wake.PROW
		ports[i].position.y = -11.*fall if w.stage == Wake.PROW else 0.
		doors[i].position.y = -1.+smoothstep(.0,.14,phase) if w.stage == i else -1.
	var crossing := 1. if w.stage == Wake.HOME else (fall if w.stage == Wake.PROW else 0.)
	span.visible = crossing > 0
	span.position.y = .029-2.6*(1.-crossing)
	for i in 4:
		names[i].visible = w.stage < Wake.PROW
		names[i].modulate = PEARL if i != [1,3,0,0][w.stage] else AMBER
	guide.visible = w.stage < Wake.HOME and not w.run
	if w.stage < Wake.PROW:
		var point := w.side(w.stage,Vector2(16,0) if role == w.stage else Vector2(25,0))
		guide.position = at(point,2.36)
		guide.text = [["Bell","Drains"],["Baffle","Whistle"]][w.stage][role]
		if w.ready():
			guide.text = "Shelter"
			guide.position = at(w.side(w.stage,Vector2(20,4)),1.7)
	else:
		guide.position = at(Vector2(0,-14),1.47)
		guide.text = "Shelter" if w.ready() else "Prow"
