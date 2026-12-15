extends Node3D

const Companion = preload("res://companion.gd")
const INK := Color("102630")
const STEEL := Color("30515a")
const IVORY := Color("dbcba0")
const GOLD := Color("c37638")
const JADE := Color("58ffe2")
const FIRE := Color("ffad54")
var cabin := Node3D.new()
var hull := Node3D.new()
var pilots := [Companion.new(),Companion.new()]
var scope := ShaderMaterial.new()
var grain: Texture2D
var turbine: Array[Node3D] = []
var enamel := {}
var lamps: Array[OmniLight3D] = []
var paints := {}
var box := BoxMesh.new()
var orb := SphereMesh.new()
var ring := TorusMesh.new()

func part(root: Node3D, shape: Mesh, pos: Vector3, size: Vector3, color: Color, glow := 0.) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	root.add_child(piece)
	piece.mesh = shape
	piece.position = pos
	piece.scale = size
	var key := Vector4(color.r,color.g,color.b,glow)
	if not paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.metallic = .42
		paint.roughness = .38
		paint.emission_enabled = glow>0.
		paint.emission = color
		paint.emission_energy_multiplier = glow
		paints[key] = paint
	piece.material_override = finish(color,true) if shape == orb and glow == 0. else paints[key]
	return piece

func rail(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color, glow := 0.) -> void:
	var line := part(parent,box,(a+b)*.5,Vector3(width,width,a.distance_to(b)),color,glow)
	line.look_at(b,Vector3.RIGHT if absf(a.direction_to(b).y)>.98 else Vector3.UP)

func finish(color: Color, panel := false, pilot := false, lens := false) -> ShaderMaterial:
	var key := [color,panel,pilot,lens]
	if not enamel.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("enamel.gdshader")
		mat.set_shader_parameter("grain",grain)
		mat.set_shader_parameter("paint",Vector3(color.r,color.g,color.b))
		mat.set_shader_parameter("panel",panel)
		mat.set_shader_parameter("pilot",pilot)
		mat.set_shader_parameter("lens",lens)
		enamel[key] = mat
	return enamel[key]

func _ready() -> void:
	add_child(hull)
	add_child(cabin)
	ring.inner_radius = .47
	ring.outer_radius = .5
	orb.radial_segments = 48
	orb.rings = 24
	# Twin turbine housings, radiator vanes and inset navigation strips.
	part(hull,orb,Vector3.ZERO,Vector3(2.5,1.56,5.4),IVORY)
	part(hull,orb,Vector3(0,.36,-1.25),Vector3(1.81,1.19,2.82),INK)
	part(hull,orb,Vector3(0,.39,-1.31),Vector3(1.78,1.16,2.79),STEEL,.36)
	for s in [-1.,1.]:
		var nacelle := Node3D.new()
		hull.add_child(nacelle)
		nacelle.position = Vector3(1.63*s,0,.52)
		part(nacelle,orb,Vector3.ZERO,Vector3(1.16,1.26,3.95),STEEL)
		part(nacelle,orb,Vector3(0,.09,-.37),Vector3(1.2,1.28,3.13),IVORY)
		part(nacelle,orb,Vector3(0,0,1.71),Vector3(.78,.78,.28),JADE,1.5)
		_engine(nacelle)
		_fin(s)
		for i in 5:
			part(nacelle,ring,Vector3(0,0,1.66-i*.13),Vector3.ONE*(.89+i*.074),GOLD if i==0 else INK).rotation.x = PI/2
		for i in 7:
			part(nacelle,box,Vector3(.54*s,.1,i*.135-.51),Vector3(.14,.25,.064),INK)
		part(nacelle,box,Vector3(.565*s,0,-.14),Vector3(.04,.05,1.3),FIRE,3.)
		rail(hull,Vector3(0,.12,0),Vector3(s*3.7,-.47,1.29),.28,STEEL)
		rail(hull,Vector3(s*1.75,.05,-.78),Vector3(s*3.7,-.47,1.29),.13,IVORY)
		rail(hull,Vector3(s*1.64,.36,1.),Vector3(s*1.94,1.56,2.),.18,GOLD)
		part(hull,orb,Vector3(s*3.7,-.47,1.29),Vector3.ONE*.13,FIRE,5.)
	# The smaller surveyor stands on a raised station.
	for i in 2:
		var s := 2*i-1
		var actor = pilots[i]
		cabin.add_child(actor)
		actor.setup(i)
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			var glass: bool = mesh.material_override is StandardMaterial3D
			mesh.material_override = finish(Color("13324b"),false,not glass,glass)
		# The crew are already at their stations when the camera cuts inside.
		actor.pose(.016,Vector3.ZERO,Vector2.ZERO,Vector3.FORWARD,null,Vector3.INF)
		actor.pose(2.3,Vector3.ZERO,Vector2.ZERO,Vector3.FORWARD,null,Vector3.INF)
		actor.position = Vector3(s*.76,.44*i,0)
		part(cabin,box,Vector3(.76*s,.16*i-.07,0),Vector3(1.12,.55*i+.12,1.0),STEEL)
		var lamp := OmniLight3D.new()
		cabin.add_child(lamp)
		lamps.append(lamp)
		lamp.position = Vector3(s*1.23,1.67,-.94)
		lamp.light_color = FIRE if i == 0 else JADE
		lamp.omni_range = 2.9
		part(cabin,box,Vector3(s*1.92,1.43,1.02),Vector3(.68,3.2,3.2),INK)
		for n in 8:
			var z := 2.3-.34*n
			part(cabin,box,Vector3(s*1.55,1.3,z),Vector3(.1,2.6,.07),STEEL)
			part(cabin,box,Vector3(s*1.49,2.09,z),Vector3(.023,.32,.032),FIRE,.57)
		rail(cabin,Vector3(s*1.83,.58,-1.57),Vector3(s*1.31,2.66,-.84),.115,STEEL)
		rail(cabin,Vector3(s*1.7,.61,-1.59),Vector3(s*1.18,2.65,-.86),.022,JADE,1.4)
		rail(cabin,Vector3(s*.55,.49,-2.45),Vector3(s*.74,2.7,-1.5),.062,INK)
	part(cabin,box,Vector3(0,-.14,0),Vector3(4,.23,5),INK)
	part(cabin,box,Vector3(0,2.69,.43),Vector3(4,.14,4.3),STEEL)
	_bulkhead()
	part(cabin,box,Vector3(0,1.28,2.55),Vector3(4,3,.2),INK,.25)
	for n in 3:
		part(cabin,ring,Vector3(0,1.36,2.38),Vector3.ONE*(1.86+n*.29),[GOLD,JADE,STEEL][n],.52 if n==1 else 0.).rotation.x = PI/2
	for s in [-1.,1.]:
		for i in 9:
			part(cabin,box,Vector3(s*(.19+i*.18),2.55,.51),Vector3(.076,.09,3.15),FIRE if i==5 else INK,.45 if i==5 else 0.)
	# Navigational receiver facing the crew.
	part(cabin,box,Vector3(0,.56,-1.19),Vector3(3.6,.95,.64),INK)
	part(cabin,box,Vector3(0,1.07,-1.26),Vector3(3.62,.08,.48),GOLD)
	part(cabin,box,Vector3(0,1.34,-1.29),Vector3(1.22,.47,.08),INK)
	var screen := part(cabin,QuadMesh.new(),Vector3(0,1.34,-1.245),Vector3(1.16,.427,1),INK)
	scope.shader = preload("receiver.gdshader")
	screen.material_override = scope
	for s in [-1.,1.]:
		part(cabin,box,Vector3(s*.604,1.34,-1.235),Vector3(.027,.49,.03),GOLD)
		part(cabin,box,Vector3(0,1.34+s*.232,-1.235),Vector3(1.18,.019,.03),STEEL)
		for i in 3:
			var x: float = s*(.73+i*.161)
			part(cabin,box,Vector3(x,1.18,-1.28),Vector3(.156,.24,.12),STEEL)
			part(cabin,ring,Vector3(x,1.19,-1.20),Vector3.ONE*.136,GOLD).rotation.x = PI/2
			part(cabin,orb,Vector3(x,1.19,-1.20),Vector3(.13,.13,.031),INK)
			part(cabin,box,Vector3(x,1.2,-1.172),Vector3(.007,.074,.01),FIRE,.8).rotation.z = s*(i-.7)
	for i in 42:
		var x := (i-20.5)*.077
		part(cabin,box,Vector3(x,1.056,-.935),Vector3(.052,.037,.085),STEEL)
		part(cabin,box,Vector3(x,1.077,-.92),Vector3(.034,.003,.013),FIRE if i%4==0 else JADE,.72 if i%3==0 else .06)

func _engine(parent: Node3D) -> void:
	var hub := Node3D.new()
	parent.add_child(hub)
	hub.position.z = 1.88
	turbine.append(hub)
	for i in 14:
		var a := TAU*i/14.
		part(hub,box,Vector3(.28*cos(a),.28*sin(a),0),Vector3(.19,.028,.057),STEEL).rotation.z = a+.36
	part(hub,orb,Vector3.ZERO,Vector3.ONE*.36,INK)
	part(hub,ring,Vector3(0,0,.12),Vector3.ONE*.33,FIRE,1.6).rotation.x = PI/2
	part(hub,orb,Vector3(0,0,.16),Vector3.ONE*.18,JADE,2.6)

# Curved lifting surfaces, with a copper leading edge and raised spines.
func _fin(side: float) -> void:
	var skin := preload("res://labs/vista/loom.gd").new()
	var spar := preload("res://labs/vista/loom.gd").new()
	for j in 13:
		var v := j/12.
		var spine := PackedVector3Array()
		var radius := PackedFloat32Array()
		for i in 25:
			var u := i/24.
			var p := Vector3(side*(.76+3.45*u),.2-.85*sin(u*2.4)+.55*pow(u,6.)+.19*sin(PI*v),lerpf(-1.73+3.53*u,1.94+.27*sin(PI*u),v))
			skin.put(p,Color.WHITE,Vector2(u,v))
			if j == 12 and i>10 and i%2==0:
				part(hull,orb,p+Vector3.BACK*.025,Vector3(.12,.048,.095),FIRE,1.3)
			spine.append(p)
			radius.append(lerpf(.059,.019,u))
		if j in [0,4,8,12]:
			spar.tendon(spine,radius,GOLD,IVORY)
	skin.stitch(25)
	skin.mount(hull,finish(Color("25727b"),true))
	spar.mount(hull,finish(GOLD))

func _bulkhead() -> void:
	# Iris hatch with concentric copper inlays and locking dogs.
	var hatch := Vector3(0,1.36,2.43)
	part(cabin,orb,hatch,Vector3(1.89,1.89,.12),STEEL).material_override = finish(STEEL)
	for i in 32:
		var a := TAU*i/32.
		var ray := Vector3(cos(a),sin(a),0)
		var tick := part(cabin,box,hatch+ray*1.05-Vector3.BACK*.1,Vector3(.135,.033,.035),GOLD if i%4==0 else STEEL)
		tick.rotation.z = a
		if i%4==0:
			rail(cabin,hatch+ray*.36-Vector3.BACK*.07,hatch+ray.rotated(Vector3.BACK,.46)*.9-Vector3.BACK*.07,.032,INK)
	for i in 4:
		part(cabin,ring,hatch-Vector3.BACK*.09,Vector3.ONE*(.26+i*.11),[JADE,INK,GOLD,STEEL][i],.8 if i==0 else 0.).rotation.x = PI/2
	for s in [-1.,1.]:
		for j in 3:
			var z := .28+j*.69
			rail(cabin,Vector3(s*1.46,1.96,z),Vector3(s*1.02,2.55,z),.09,GOLD)
			rail(cabin,Vector3(s*1.46,.77,z),Vector3(s*.94,0,z),.085,STEEL)
		for i in 5:
			part(cabin,box,Vector3(1.46*s,.96+i*.085,1.13),Vector3(.027,.038,2.42),GOLD if i==2 else STEEL)
		for i in 3:
			var bulb := OmniLight3D.new()
			cabin.add_child(bulb)
			bulb.position = Vector3(1.16*s,1.86-.34*i,1.92)
			bulb.light_color = FIRE if i==0 else JADE
			bulb.omni_range = 1.55
			bulb.light_energy = .35

func animate(t: float, delta: float, speaker: String) -> void:
	for i in 2:
		var actor = pilots[i]
		var talking: bool = speaker == ["H","R"][i]
		var turn := .5+.5*sin(t*.68+i*.24)
		var listen := 1.-smoothstep(.4,1.8,absf(t-46.))
		var reply := smoothstep(29.,32.,t)-smoothstep(39.,42.,t)
		turn = lerpf(turn,1.,reply)*(1.-listen)
		var yaw := (2*i-1)*(.11+.36*turn)*(1.-smoothstep(113.,119.,t))
		if talking and t < 120. and fmod(t,4.) < delta:
			actor.acknowledge(Vector3(0,1.15,-1.24))
		var nod := sin(t*8.)*.065 if talking else 0.
		actor.rotation.y = yaw
		actor.pose(delta,Vector3.ZERO,Vector2(yaw,nod-.12-.19*listen),pilots[1-i].global_position+Vector3.UP*1.45,null,Vector3.INF)
		lamps[i].light_energy = .32+(.12 if talking else .0)
	scope.set_shader_parameter("clock",t)
	var level := 1.-smoothstep(1.8,3.3,absf(t-49.))
	level = maxf(level,smoothstep(114.7,116.1,t))
	scope.set_shader_parameter("signal_level",level)
