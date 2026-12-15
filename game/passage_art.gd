extends Node3D

# The same copper reeds run through the instruments, gills and bracing ribs.
const Passage = preload("res://passage.gd")
const Patina = preload("res://patina.gd")
const PALETTE := [Color("ffad53"),Color("44ffe9")]
const SIGN_HEIGHT := 4.61
const FACE := Basis(Vector3.RIGHT,PI/2)

var brass := finish(Color("dd9459"),.66)
var ivory := finish(Color("ffe1b0"))
var enamel := finish(Color("183441"))
var oxide := finish(Color("36716c"))
var hairline := finish(Color("ffd698"),.5,.28)
var pearl := finish(Color("fff4ca"),.2,1.5)
var light := [finish(PALETTE[0],.2,1.7),finish(PALETTE[1],.2,1.35)]
var tool := {}
var block := BoxMesh.new()
var bud := SphereMesh.new()
var keys: Array[Node3D] = []
var reeds: Array[PackedVector3Array] = []
var sparks: Array[Node3D] = []
var inlays: Array[Node3D] = []
var markers: Array[Node3D] = []
var fans: Array[Node3D] = []
var valves: Array[Node3D] = []
var doors: Array[Node3D] = []
var last := [-1,-1]
var travel := [-1.,-1.]
var canopy: Node3D
var wedges: Array[Node3D] = []
var pads: Array[StandardMaterial3D] = []
var bars: Array[Node3D] = []
var flowers: Array[Node3D] = []
var seam: Node3D
var time := 0.

func finish(color: Color, metal := .24, glow := 0.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = .33
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	else:
		Patina.apply(mat,Patina.BRONZE if metal>.5 else Patina.CERAMIC)
	return mat

# Batch even the rivets into their moving part, with an unscaled pivot.
func stamp(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, frame := Basis.IDENTITY) -> void:
	if not tool.has(mat):
		tool[mat] = SurfaceTool.new()
	tool[mat].append_from(mesh,0,Transform3D(frame.scaled_local(size),p))

func cast(p: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	for mat: Material in tool:
		tool[mat].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	tool.clear()
	node.mesh = mesh
	node.position = p
	parent.add_child(node)
	return node

func hoop(mat: Material, p: Vector3, r: float, wire: float, frame := FACE) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = r-wire
	torus.outer_radius = r+wire
	torus.rings = 48
	torus.ring_segments = 8
	stamp(torus,mat,p,Vector3.ONE,frame)

func bar(mat: Material, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var dir := (b-a).normalized()
	var frame := Basis(Quaternion(Vector3.UP,dir))
	if absf(dir.y)<.35:
		var edge := dir.cross(Vector3.UP).normalized()
		frame = Basis(edge,dir,edge.cross(dir))
	stamp(block,mat,(a+b)*.5,Vector3(width,a.distance_to(b)+.002,depth),frame)

func build(data: Passage, shelter: Material, role: int) -> void:
	bud.radial_segments = 16
	bud.rings = 8
	for side in 2:
		var s := 2*side-1
		for i in 4:
			var p := data.key_position(side,i)
			instrument(side,i,Vector3(p.x,0,p.y))
		gills(side,s,role)
		stamp(bud,pearl,Vector3.ZERO,Vector3(.14,.085,.36))
		sparks.append(cast(Vector3.ZERO))
		sparks.back().hide()
	for z: float in Passage.DOORS:
		door(z)
	arch()
	crossing()
	refuge(shelter)

func instrument(side: int, i: int, p: Vector3) -> void:
	var s := 2*side-1
	var signal_mat: Material = light[side]
	var stem := CylinderMesh.new()
	stem.bottom_radius = .35
	stem.top_radius = .145
	stamp(stem,enamel,Vector3.UP*.44,Vector3(1,.4,1))
	for pair in [[.065,.38],[.14,.33],[.21,.312],[.69,.194],[.82,.21]]:
		hoop(brass,Vector3.UP*pair[0],pair[1],.028,Basis.IDENTITY)
	for radius in [.43,.56,.62]:
		hoop(hairline,Vector3.UP*.003,radius,.012,Basis.IDENTITY)
	for n in 12:
		var frame := Basis(Vector3.UP,n*PI/6)
		bar(brass,frame*Vector3(0,.14,.334),frame*Vector3(0,.77,.18),.029,.032)
		stamp(block,signal_mat if n%3==0 else brass,frame*Vector3(0,.012,.5),Vector3(.03,.018,.095),frame)
	var axle := Vector3.UP*1.31
	hoop(brass,axle,.454,.049)
	hoop(enamel,axle,.397,.026)
	hoop(signal_mat,axle,.395,.009)
	for n in 28:
		var frame := Basis(Vector3.FORWARD,n*TAU/28)
		stamp(block,hairline,axle+frame.y*.456,Vector3(.022,.051,.104),frame)
	for x in [-1,1]:
		stamp(bud,oxide,axle+Vector3.RIGHT*x*.445,Vector3(.17,.17,.2))
		stamp(bud,signal_mat,axle+Vector3.RIGHT*x*.445,Vector3(.09,.09,.22))
		bar(brass,Vector3(x*.14,.5,0),axle+Vector3.RIGHT*x*.49,.042,.06)
	var base := cast(p)
	base.rotation.y = -s*.87
	hoop(pearl,Vector3.ZERO,.326,.013)
	inlays.append(cast(axle,base))
	# A kernel, breaking wave, split wing and four-pointed star.
	match i:
		0:
			stamp(bud,signal_mat,Vector3.ZERO,Vector3(.32,.55,.26),Basis(Vector3.BACK,-.35))
			hoop(hairline,Vector3.ZERO,.22,.018,Basis(Vector3.FORWARD,.4)*FACE)
		1:
			for j in 3:
				for n in 9:
					var x := (n-4)*.066
					stamp(bud,signal_mat,Vector3(x,.064*sin(x*11)+(j-1)*.13,0),Vector3(.1,.068,.1))
		2:
			for x in [-1,1]:
				for n in 3:
					stamp(bud,signal_mat,Vector3(.145*x,.12-n*.113,0),Vector3(.104,.405-.076*n,.1),Basis(Vector3.BACK,-x*.75))
		3:
			for n in 4:
				stamp(bud,signal_mat,Vector3.ZERO,Vector3(.087,.67 if n%2==0 else .4,.092),Basis(Vector3.BACK,n*PI/4))
	stamp(bud,pearl,Vector3.ZERO,Vector3(.093,.093,.11))
	keys.append(cast(axle,base))
	# A separate curved floor channel for every key. The glint traverses
	# this exact curve, including the last turn into the door jamb.
	var path := PackedVector3Array()
	var end := Vector3(s*(2.54+.095*i),.012,Passage.DOORS[0]+.2)
	for k in 25:
		var t := k/24.
		var q := p.lerp(end,t)
		q.y = .012
		q.x = lerpf(p.x,end.x,1.-pow(1.-t,2.3))
		path.append(q)
		if k:
			bar(brass,path[k-1],q,.079,.024)
			bar(signal_mat,path[k-1]+Vector3.UP*.014,q+Vector3.UP*.014,.012,.012)
	cast(Vector3.ZERO)
	reeds.append(path)

func gills(side: int, s: int, role: int) -> void:
	var z: float = Passage.DOORS[0]
	# A sign suspended just beyond the edge of the walkable deck.
	var sign_pos := Vector3(s*6.42,SIGN_HEIGHT,z)
	stamp(block,enamel,sign_pos,Vector3(6.62,2.32,.28))
	for y in [-1.08,1.08]:
		stamp(block,brass,sign_pos+Vector3(0,y,.15),Vector3(6.64,.088,.093))
		stamp(block,hairline,sign_pos+Vector3(0,y*.89,.15),Vector3(6.58,.016,.028))
	for x in [-3.13,3.13]:
		stamp(block,brass,sign_pos+Vector3(x,12,0),Vector3(.073,26.24,.35))
		for n in 3:
			stamp(bud,hairline,sign_pos+Vector3(x,(n-1)*.49,.16),Vector3(.105,.105,.1))
	cast(Vector3.ZERO)
	if role != side:
		for i in 4:
			var socket := sign_pos+Vector3(s*(i-1.5)*1.28,0,.16)
			hoop(brass,socket,.41,.044)
			hoop(light[side],socket,.32,.013)
			cast(Vector3.ZERO)
			stamp(bud,pearl,Vector3.ZERO,Vector3(.39,.52,.19))
			markers.append(cast(socket))
	var panel := Node3D.new()
	panel.position = Vector3(2.9*s,0,z+.21)
	add_child(panel)
	fans.append(panel)
	for i in 4:
		var angle := s*(.88-.225*i)
		var blade := Basis(Vector3.BACK,angle)
		var direction := blade.y
		stamp(bud,ivory if i%2==0 else oxide,direction*1.72,Vector3(.87,3.72,.31),blade)
		stamp(bud,brass,direction*1.86+Vector3.BACK*.135,Vector3(.36,3.33,.119),blade)
		stamp(bud,light[side],direction*1.84+Vector3.BACK*.195,Vector3(.067,2.96,.046),blade)
		valves.append(cast(Vector3.BACK*i*.17,panel))
	for radius in [.35,.49,.61]:
		hoop(brass,Vector3.BACK*.84,radius,.043)
	stamp(bud,light[side],Vector3.BACK*.83,Vector3(.58,.58,.17))
	cast(Vector3.ZERO,panel)

func door(z: float) -> void:
	for side in 2:
		var x := (side*2-1)*2.94
		stamp(block,oxide,Vector3(x,2,z),Vector3(.36,4,.42))
		for y in [.26,3.74]:
			stamp(block,brass,Vector3(x,y,z),Vector3(.52,.41,.55))
		stamp(block,light[side],Vector3(x,2,z+.22),Vector3(.066,3.88,.045))
	stamp(block,brass,Vector3(0,4,z),Vector3(6.35,.24,.53))
	cast(Vector3.ZERO)
	stamp(block,enamel,Vector3.ZERO,Vector3(5.86,4,.22))
	for i in 16:
		stamp(block,oxide,Vector3((i-7.5)*.36,0,.107),Vector3(.31,3.93,.026))
	for r in [.51,.64,.82,1.14]:
		hoop(hairline if r<.8 else brass,Vector3.BACK*.15,r,.03)
	for i in 24:
		var frame := Basis(Vector3.FORWARD,i*PI/12)
		stamp(block,hairline,frame.y*.96+Vector3.BACK*.15,Vector3(.035,.32 if i%3==0 else .12,.049),frame)
	stamp(bud,pearl,Vector3.BACK*.18,Vector3(.26,.67,.13))
	doors.append(cast(Vector3(0,2,z)))

func plate(p: Vector2, radius: float, side: int) -> void:
	var signal_mat := finish(PALETTE[side],.15,1.2)
	pads.append(signal_mat)
	var cap := CylinderMesh.new()
	stamp(cap,enamel,Vector3.ZERO,Vector3(radius*2,.025,radius*2))
	for r in [.41,.56,.86,.96]:
		hoop(signal_mat if r==.86 or r==.41 else brass,Vector3.UP*.028,radius*r,.034,Basis.IDENTITY)
	for n in 36:
		var frame := Basis(Vector3.UP,n*TAU/36)
		stamp(block,signal_mat if n%3==0 else brass,frame*Vector3(0,.036,radius*.71),Vector3(.05,.024,.27 if n%3==0 else .116),frame)
	for n in side+1:
		stamp(block,signal_mat,Vector3((n-side*.5)*.31,.035,0),Vector3(.15,.023,.74))
	cast(Vector3(p.x,0,p.y))

func arch() -> void:
	var depth := Passage.ARCH_DEPTH
	var center := Vector3(0,Passage.CLEARANCE,Passage.ARCH_Z)
	stamp(block,enamel,Vector3(0,.66,0),Vector3(6.22,1.32,depth))
	for s: int in [-1,1]:
		for j in 9:
			var x := s*(.175+.34*j)
			var h := 1.19-.44*cos(x*2)
			stamp(bud,ivory,Vector3(x,.38+h*.49,0),Vector3(.43,h,depth+.67),Basis(Vector3.BACK,s*.15))
			stamp(block,brass,Vector3(x,.23,0),Vector3(.29,.39,depth+.14))
		stamp(block,light[1],Vector3(0,.096,s*(depth*.5+.083)),Vector3(6.16,.033,.036))
		stamp(block,light[1],Vector3(1.35+s*.54,0,0),Vector3(.026,.006,depth))
	for n in 8:
		stamp(block,brass,Vector3(0,.002,(n-3.5)*.497),Vector3(6.16,.013,.06))
	canopy = cast(center)
	for side in 2:
		var s := side*2-1
		plate(Passage.LIFTS[side],1.32,side)
		stamp(block,oxide,Vector3(s*3.17,2.7,0),Vector3(.36,5.46,depth+.42))
		for n in 7:
			var p := Vector3(s*3.,.62,(n-3)*.58)
			stamp(block,brass,p,Vector3(.09,1.24,.119))
			stamp(block,light[1],p,Vector3(.12,.57,.045))
		for n in 10:
			stamp(block,brass,Vector3(s*3.17,n*.54,0),Vector3(.47,.115,depth+.55))
		cast(Vector3(0,0,Passage.ARCH_Z))
		# Both sliding catches can be watched from either side.
		for end in [-1,1]:
			var p := Vector3(0,.69,end*(depth*.5+.35))
			stamp(bud,enamel,p,Vector3(1.11,1.11,.28))
			hoop(brass,p,.54,.05)
			hoop(light[side],p+Vector3.BACK*.095*end,.384,.021)
			for n in side+1:
				stamp(block,light[side],p+Vector3((n-side*.5)*.214,0,end*.15),Vector3(.093,.45,.055))
			bar(brass,p+Vector3(s*.54,0,0),p+Vector3(s*3,0,0),.14,.18)
		wedges.append(cast(Vector3(s*1.35,0,0),canopy))
	for j in 7:
		var p := Vector3(1.35,.018,-16.4-j*.86)
		for s: int in [-1,1]:
			bar(light[1],p,p+Vector3(.18*s,0,.18),.063,.034)
	cast(Vector3.ZERO)

func crossing() -> void:
	for side in 2:
		var s := 2*side-1
		stamp(block,light[side],Vector3(5*s,.018,-26),Vector3(9.62,.028,.076))
		for n in side+1:
			stamp(block,light[side],Vector3((n-side*.5)*.28+s*1.38,.019,-25.51),Vector3(.12,.025,.68))
	stamp(block,enamel,Vector3(0,.21,-34.5),Vector3(.26,.42,17))
	stamp(block,brass,Vector3(0,.43,-34.5),Vector3(.31,.055,17))
	seam = cast(Vector3.ZERO)
	for i in 4:
		var side := i%2
		var s := 1-2*side
		var p: Vector2 = Passage.PLATES[i]
		var z: float = Passage.CROSS[i]
		plate(p,1.5,side)
		var mark: Material = pads.back()
		var joint := Vector3(0,.49,p.y-1.)
		for end in [-1,1]:
			var tip := Vector3(s*end*7,.046,p.y-1.-end)
			var mid := Vector3(s*end*2,.046,p.y-1.-end*.36)
			for pair in [[tip,mid],[mid,joint]]:
				bar(brass,pair[0],pair[1],.19,.072)
				bar(mark,pair[0]+Vector3.UP*.036,pair[1]+Vector3.UP*.036,.059,.025)
		stamp(bud,mark,joint,Vector3(.41,.41,.41))
		cast(Vector3.ZERO,seam)
		# Open spaces between the curved teeth keep the partner in sight.
		for n in 17:
			var x := s*(.3+.584*n)
			var h := 1.9+.54*cos(n*PI/8)
			var rot := Basis(Vector3.BACK,s*.15)
			stamp(bud,ivory,Vector3(x,h*.47,0),Vector3(.31,h,.36),rot)
			stamp(bud,brass,Vector3(x,h*.47,.12),Vector3(.166,h*.91,.18),rot)
			stamp(bud,mark,Vector3(x,h*.47,.203),Vector3(.054,h*.75,.05),rot)
		stamp(block,oxide,Vector3(s*5,.29,0),Vector3(10,.58,.44))
		stamp(block,mark,Vector3(s*5,.54,.23),Vector3(10,.037,.034))
		var hub := Vector3(1.8*s,1.39,.31)
		stamp(bud,enamel,hub,Vector3(1.24,1.24,.22))
		hoop(brass,hub,.61,.042)
		hoop(mark,hub+Vector3.BACK*.06,.52,.018)
		bars.append(cast(Vector3(0,0,z)))

func refuge(shelter: Material) -> void:
	# Petals spread back over each wound as the pair releases it.
	for p: Vector2 in Passage.NESTS:
		for n in 18:
			var frame := Basis(Vector3.UP,n*TAU/18)
			var petal := frame*Basis(Vector3.RIGHT,-.12)
			stamp(bud,oxide,frame*Vector3(0,.078,.94),Vector3(.33,.061,1.25),petal)
			stamp(bud,light[1],frame*Vector3(0,.123,.94),Vector3(.044,.036,1.12),petal)
			stamp(bud,pearl,frame*Vector3(0,.123,.29),Vector3(.063,.096,.29),frame)
		flowers.append(cast(Vector3(p.x,0,p.y)))
	for n in 20:
		var z := Passage.TERRACE-n-.5
		for s: int in [-1,1]:
			var a := Vector3(0,.006,z-.31)
			var b := Vector3(s*Passage.RIB_HALF_WIDTH,.006,z+.31)
			bar(oxide,a,b,.58,.022)
			bar(brass,a+Vector3.UP*.017,b+Vector3.UP*.017,.12,.018)
			if n%3==0:
				bar(shelter,a+Vector3.UP*.029,b+Vector3.UP*.029,.04,.018)
		stamp(bud,shelter,Vector3(0,.025,z-.31),Vector3(.16,.035,.16))
	cast(Vector3.ZERO)

func update(data: Passage, role: int, players: PackedVector2Array, delta: float) -> void:
	time += delta
	for i in 4:
		if markers.size() == 8:
			markers[i].visible = i<data.counts[0]
			markers[i+4].visible = i<data.counts[1]
		else:
			markers[i].visible = i<data.counts[1-role]
		var bloom := flowers[i]
		bloom.visible = i<data.defeated
		bloom.scale = Vector3.ONE*(move_toward(bloom.scale.x,1.,delta*1.36) if bloom.visible else .01)
	var open := data.stage>0
	for i in 3:
		doors[i].position.y = move_toward(doors[i].position.y,-2.2 if i<data.stage else 2.,delta*6.)
	for side in 2:
		var count := data.counts[side]
		if count != last[side]:
			travel[side] = 0. if last[side]>=0 and count>0 else -1.
			last[side] = count
		if travel[side]>=0:
			travel[side] += delta*2.
			if travel[side]>=1.:
				travel[side] = -1.
		sparks[side].visible = travel[side]>=0.
		if sparks[side].visible:
			var path := reeds[side*4+Passage.KEYS[side][count-1]]
			var t: float = travel[side]*(path.size()-1)
			sparks[side].position = path[int(t)].lerp(path[int(t)+1],t-int(t))+Vector3.UP*.065
		var s := side*2-1
		fans[side].position.x = move_toward(fans[side].position.x,s*(6.55 if open else 2.9),delta*6.)
		fans[side].position.z = move_toward(fans[side].position.z,Passage.DOORS[0]+(-1.2 if open else .21),delta*2.4)
		for i in 4:
			var valve := valves[side*4+i]
			var hit := i==count-1 and sparks[side].visible
			var lit := i<count and not hit
			valve.rotation.z = move_toward(valve.rotation.z,-s*.18 if lit else 0.,delta*.85)
			valve.position.y = move_toward(valve.position.y,.44 if lit else 0.,delta*2.)
			var index: int = side*4+Passage.KEYS[side][i]
			inlays[index].visible = i<count
			var key := keys[index]
			key.rotation.y = .25*sin(time*1.2+i)+ (TAU*travel[side] if hit else 0.)
			key.position.y = 1.31+.021*sin(time*2+i)
			key.scale = Vector3.ONE*(.7 if i<count else 1.)
		var held := data.lifted or players[side].distance_to(Passage.LIFTS[side])<1.32
		wedges[side].position.x = move_toward(wedges[side].position.x,s*(.58 if held else 1.35),delta*2.)
		pads[side].emission_energy_multiplier = .28 if data.lifted else (2.4 if held else .85)
	canopy.position.y = move_toward(canopy.position.y,4.3 if data.lifted else Passage.CLEARANCE,delta*4.5)
	seam.visible = data.stage<2
	for i in 4:
		bars[i].position.y = move_toward(bars[i].position.y,-2.6 if i<data.opened else 0.,delta*5.)
		pads[i+2].emission_energy_multiplier = 1.38+.77*sin(time*2.8) if i==data.opened else .23
