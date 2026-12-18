extends Node3D

const Loom = preload("res://labs/vista/loom.gd")
const Anatomy = preload("res://labs/vista/anatomy.gd")
const Cutter = preload("cutter.gd")
const MOUTH := Vector2(-1.8,-8.4)
var lining := ShaderMaterial.new()
var glow := OmniLight3D.new()
var craft: Cutter

static func ground(p: Vector2) -> float:
	return Anatomy.ground(p.x,p.y)+.018

func build(ship: Cutter, shore: Node3D) -> void:
	craft = ship
	shore.finish.set_shader_parameter("vent",Vector3(MOUTH.x,MOUTH.y,.91))
	shore.sea.set_shader_parameter("vent",Vector3(MOUTH.x,MOUTH.y,1.3))
	throat(shore)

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

func animate(t: float) -> void:
	lining.set_shader_parameter("pulse",t)
	glow.light_energy = .86+.49*sin(t*3.)
