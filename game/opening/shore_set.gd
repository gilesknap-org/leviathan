extends Node3D

const Loom = preload("res://labs/vista/loom.gd")
const Anatomy = preload("res://labs/vista/anatomy.gd")
const Cutter = preload("cutter.gd")
const MOUTH := Vector2(-1.8,-8.4)
const DECK := .27
const DOOR := 6.31
const TOE := 4.94
const X := -1.8
var doors: Array[Node3D] = []
var lining := ShaderMaterial.new()
var glow := OmniLight3D.new()
var craft: Cutter

static func ground(p: Vector2) -> float:
	return Anatomy.ground(p.x,p.y)+.018

static func height(p: Vector2) -> float:
	if p.y <= TOE:
		return ground(p)
	return lerpf(ground(Vector2(p.x,TOE)),DECK,clampf((p.y-TOE)/(DOOR-TOE),0.,1.))

func build(ship: Cutter, shore: Node3D) -> void:
	craft = ship
	airlock()
	shore.finish.set_shader_parameter("vent",Vector3(MOUTH.x,MOUTH.y,.91))
	shore.sea.set_shader_parameter("vent",Vector3(MOUTH.x,MOUTH.y,1.3))
	throat(shore)
	var trail := Loom.new()
	for i in 28:
		var z := 4.5-i*.4
		var p := Vector2(X+.36*sin(z*1.14),z)
		for side in [-1.,1.]:
			var point := p + Vector2(side*(.21+.09*sin(1.6*z)),0)
			var at := Vector3(point.x,ground(point),z)
			trail.bead(at,Vector3(.034,.022,.077),Anatomy.JADE,6)
			trail.bead(at+Vector3(side*.089,0,.04),Vector3(.013,.02,.029),Anatomy.HONEY,6)
	trail.mount(self,shore.finish)

func panel(parent: Node3D, pos: Vector3, size: Vector3, paint: Color, light := 0.) -> MeshInstance3D:
	return craft.part(parent,craft.box,pos,size,paint,light)

func airlock() -> void:
	var bay := Node3D.new()
	add_child(bay)
	bay.position = Vector3(X,DECK,DOOR)
	panel(bay,Vector3(0,.38,.85),Vector3(.94,.88,.12),Cutter.STEEL)
	var end := Vector3(0,ground(Vector2(X,TOE))-DECK,TOE-DOOR)
	var ramp := Node3D.new()
	bay.add_child(ramp)
	ramp.rotation.x = -atan2(-end.y,-end.z)
	panel(ramp,Vector3(0,-.034,-end.length()*.5),Vector3(.91,.068,end.length()),Cutter.INK)
	for n in 14:
		panel(ramp,Vector3(0,.002,-.055-n*.103),Vector3(.76,.006,.057),Cutter.STEEL)
	for s in [-1.,1.]:
		panel(bay,Vector3(0,.38+s*.41,.4),Vector3(.96,.06,.84),Cutter.INK)
		panel(bay,Vector3(.46*s,.38,.4),Vector3(.06,.82,.84),Cutter.STEEL)
		panel(ramp,Vector3(.43*s,.01,-end.length()*.5),Vector3(.043,.046,end.length()),Cutter.GOLD)
		panel(ramp,Vector3(.39*s,.009,-end.length()*.5),Vector3(.012,.01,end.length()),Cutter.JADE,1.6)
		for j in 4:
			var z := .08+j*.22
			panel(bay,Vector3(.415*s,.38,z),Vector3(.035,.79,.05),Cutter.GOLD)
			panel(bay,Vector3(.393*s,.39,z),Vector3(.01,.52,.018),Cutter.JADE,1.5)
			panel(bay,Vector3(0, .36+(s*.35),z),Vector3(.81,.022,.04),Cutter.STEEL)
		var door := Node3D.new()
		bay.add_child(door)
		doors.append(door)
		panel(door,Vector3(.217*s,.38,0),Vector3(.434,.76,.047),Cutter.INK)
		panel(door,Vector3(.22*s,.38,.03),Vector3(.38,.69,.018),Cutter.STEEL)
		panel(door,Vector3(.015*s,.38,.03),Vector3(.011,.75,.01),Cutter.FIRE,1.8)
		for j in 19:
			var a := (j-9)*.158
			var ray := Vector3(s*cos(a),sin(a),0)
			var at := Vector3(0,.39,.046)
			var rib := panel(door,at+ray*.24,Vector3(.026,.034,.015),Cutter.GOLD)
			rib.rotation.z = a*s
			panel(door,at+ray*.195,Vector3(.014,.014,.013),Cutter.JADE,1.5)
		for j in 3:
			craft.rail(door,Vector3(.035*s,.31+j*.074,.05),Vector3(.123*s,.38+j*.074,.05),.016,Cutter.FIRE,1.3)
		for z in [1.19,2.13]:
			craft.rail(bay,Vector3(s*.5,.23,z),Vector3(s*.64,-.49,z),.065,Cutter.STEEL)
			panel(bay,Vector3(s*.64,-.48,z),Vector3(.17,.06,.37),Cutter.GOLD)
	# Port and starboard running lights on the outside of the open doors.
	for side in [-1.,1.]:
		var wing := Vector3(1.48*side,.19,1.18)
		craft.rail(bay,Vector3(.35*side,.22,.87),wing,.035,Cutter.GOLD)
		craft.part(bay,craft.orb,wing,Vector3.ONE*.081,Cutter.FIRE if side < 0 else Cutter.JADE,2.5)
		var lamp_strip := panel(bay,Vector3(side*.464,.38,-.04),Vector3(.027,.76,.03),Cutter.JADE,1.6)
		lamp_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	bay.add_child(lamp)
	lamp.position = Vector3(0,.64,.43)
	lamp.omni_range = 1.25
	lamp.light_color = Cutter.FIRE
	lamp.light_energy = .48

func throat(shore: Node3D) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(MOUTH.x,ground(MOUTH),MOUTH.y)
	var wall := Loom.new()
	for j in 145:
		var d := j*.1
		for i in 81:
			var a := TAU*i/80.
			var out := Vector2(cos(a),sin(a))
			var radius := .945+.094*sin(a*7.+d)*smoothstep(0.,1.,d)+.07*sin(d*9.)
			var y := lerpf(ground(MOUTH+out*.94)-ground(MOUTH),0.,smoothstep(0.,.8,d))
			wall.put(Vector3(out.x*radius,y-d,out.y*radius),Color.WHITE,Vector2(i/80.,d))
	wall.stitch(81,true)
	lining.shader = preload("vent.gdshader")
	lining.set_shader_parameter("grain",craft.grain)
	wall.mount(root,lining)
	craft.part(root,craft.orb,Vector3.DOWN*14.,Vector3(3.,1.,3.),Cutter.JADE,5.)
	var lips := Loom.new()
	for i in 48:
		var angle := i*TAU/48.
		var path := PackedVector3Array()
		for j in 8:
			var u := j/7.
			var a := angle+.18*u
			var p := MOUTH+Vector2(cos(a),sin(a))*lerpf(1.42,.83,u)
			path.append(Vector3(p.x,ground(p)+.09*sin(u*PI)-.09*u*u,p.y))
		lips.tendon(path,[.006,.028,.051,.074,.08,.073,.06,.024],Anatomy.TEAL,Anatomy.BONE,9)
		lips.bead(path[5]+Vector3.UP*.06,Vector3.ONE*(.052 if i%4==0 else .027),Anatomy.JADE,8)
	lips.mount(self,shore.finish)
	root.add_child(glow)
	glow.position = Vector3.UP*.22
	glow.light_color = Cutter.JADE
	glow.omni_range = 2.3

func animate(t: float, open: float) -> void:
	for i in 2:
		doors[i].position.x = (2*i-1)*.44*open
	lining.set_shader_parameter("pulse",t)
	glow.light_energy = .86+.49*sin(t*3.)
