extends Node3D

const Grove = preload("res://grove.gd")
const Art = preload("res://grove_art.gd")
const UP := Vector3.UP
const LENS := Vector2(-31.68,-5.3)
const SHORE := Vector2(-28.8,-5.3)

var glass := MeshInstance3D.new()
var ground: Grove
var petals: Array[Node3D] = []
var family: Array[MeshInstance3D] = []
var lamp := OmniLight3D.new()
var hearth := Node3D.new()
var opening := 0.
var time := 0.

func build(art: Art, sunling: Mesh, plumage: ShaderMaterial) -> void:
	ground = art.data
	trail(art)
	hearth.position = art.center(Grove.COVE)+Vector3(0,.21,-9.68)
	add_child(hearth)
	# The outer scales hinge just below the raft. Each has its own pivot
	# but shares the same swept mesh, including the curled inner rim.
	var shell := Node3D.new()
	var tip := Vector3(.02,4.02,.2)
	art.spline(art.petals[0],[Vector3.ZERO,Vector3(.04,.8,1.43),Vector3(.36,2.34,1.82),Vector3(.6,3.6,.85),tip],
		[.45,1.23,1.31,.74,.04],.19,16)
	art.spline(art.nectar,[Vector3(0,0,.16),Vector3(.04,.8,1.67),Vector3(.36,2.34,2.06),Vector3(.6,3.6,.99),tip],
		[.016,.038,.023,.012,.005],1,6)
	art.flush(false,shell)
	for i in 10:
		var socket := Node3D.new()
		hearth.add_child(socket)
		socket.rotation.y = TAU*i/10.
		var leaf := shell if not i else shell.duplicate() as Node3D
		socket.add_child(leaf)
		leaf.position.z = .41
		petals.append(leaf)
	camp(art)
	for i in 6:
		var fish := art.model(hearth,sunling,plumage,Vector3.ZERO)
		fish.set_instance_shader_parameter("tint",Color("61ffea"))
		fish.extra_cull_margin = 1.
		fish.visible = false
		family.append(fish)
	lamp.light_color = Color("ff9235")
	lamp.omni_range = 6.4
	lamp.light_energy = 0.
	lamp.position = Vector3(.2,1.89,1.32)
	hearth.add_child(lamp)

func trail(art: Art) -> void:
	# At the midpoint of the path the centre of the lens is between
	# the two eye lines. Nothing tests role or changes a player's view.
	var p := art.at(LENS)
	p.y = art.at(SHORE,1.29).y
	glass.mesh = QuadMesh.new()
	glass.scale = Vector3.ONE*1.29
	glass.position = p
	glass.rotation.y = .95
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://grove_locket.gdshader")
	glass.material_override = enamel
	add_child(glass)
	var post := Node3D.new()
	post.transform = glass.transform.orthonormalized()
	add_child(post)
	art.spline(art.bark,[Vector3(1,-8,0),Vector3(-.28,-2.1,0),Vector3(0,-.67,0)],[.94,.18,.086])
	art.arc(art.brass,Vector3.ZERO,.72,.105,PI/2.)
	art.arc(art.milk,Vector3.BACK*.073,.673,.012,PI/2.)
	for i in 25:
		var d := Vector3(cos(TAU*i/25),sin(TAU*i/25),0)
		art.pearl(art.brass,d*.834,Vector3.ONE*(.18 if i%5 == 0 else .087))
	art.flush(false,post)
	for side: int in [-1,1]:
		var finish := art.gold if side < 0 else art.ice
		for j in 23:
			var t := j/22.
			var q := Vector2(-28,0).lerp(Grove.CENTERS[Grove.COVE],t)
			q.x += side*(1.32+.18*sin(t*TAU))
			art.pearl(finish,art.at(q,.046),Vector3(.049,.056,.12))
	art.flush(false)

func camp(art: Art) -> void:
	var peak := UP*2.77
	var front := Vector3.BACK*.78
	art.pearl(art.bark,UP*.53,Vector3(4.76,.65,4.57))
	art.arc(art.brass,UP*.63,2.24,.073)
	art.spline(art.sunwood,[Vector3(0,-24,2),Vector3(-.91,-4,.4),Vector3(0,.55,0)],[2.3,1.18,1.74])
	art.spline(art.petals[4],[UP*.84-front,UP*1.67-front,peak-front],[1.27,.62,.012],.056,12)
	for side: float in [-1.,1.]:
		var eave := Vector3(side*1.32,.86,0)
		var edge := peak.lerp(eave,.55)-UP*.19
		# The two halves of the tent bow under tension. Their constant
		# cross-section runs along the ridge, from front to back.
		art.spline(art.petals[2],[peak,edge,eave],[.77,.82,.93],.066,12)
		for z: float in [-1.,1.]:
			art.spline(art.brass,[peak+front*z,edge+front*z*1.04,eave+front*z*1.18],[.047,.039,.046])
			art.stem(art.milk,[peak+front*z,(eave+front*z)*1.31-UP*.41],[.012])
		art.pearl(art.hull,Vector3(side*.42,.96,.33),Vector3(.65,.27,1.26))
		art.pearl(art.brass,Vector3(side*.62,1.,1.27),Vector3(.22,.41,.23))
		art.pearl(art.brass,Vector3(side*.62,.84,1.38),Vector3(.22,.16,.39))
	art.stem(art.brass,[peak-front,peak+front*1.2],[.034])
	art.stem(art.brass,[peak+front,peak+front-UP*.68],[.013])
	art.pearl(art.milk,peak+front-UP*.76,Vector3(.29,.39,.29))
	for j in 29:
		var a := art.radial(j*2.4)
		var b := a*2.1+UP*.67
		art.stem(art.fronds[j%3],[b,b+a*.32+UP*.26,b+a*.68+UP*(.42+.36*cos(j))],[.03,.22,.015],.21)
		if j%3 == 1:
			art.pearl(art.nectar,b+UP*.21,Vector3(.3,.36,.3))
	art.flush(false,hearth)

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	var camera := get_viewport().get_camera_3d()
	if camera:
		# Compensate for the steep bank as the viewer climbs to the glass.
		var p := camera.global_position
		glass.material_override.set_shader_parameter("ground",ground.height(Vector2(p.x,p.z)))
	var end: Vector2 = Grove.CENTERS[Grove.COVE]
	var farthest := maxf(players[0].distance_to(end),players[1].distance_to(end))
	# Both replicas converge from the positions alone, even on rejoin.
	var target := 1.-smoothstep(5.4,6.2,farthest)
	if target == 0. and opening == 0.:
		return
	opening = move_toward(opening,target,delta*.39 if delta else 1.)
	var lift := smoothstep(0.,1.,opening)
	lamp.light_energy = lift*3.
	for i in petals.size():
		petals[i].rotation.x = lift*(1.32+.12*cos(i*2.31))
	for i in family.size():
		var fish := family[i]
		var a := time*.54+i*TAU/6.
		var radius := 1.+lift*2.31
		fish.visible = lift > 0.
		fish.position = Vector3(radius*cos(a),1.63+lift*(1.22+.88*sin(a*2.+i)),radius*sin(a))
		fish.rotation = Vector3(.29*cos(a*2.+i),PI-a,.31)
		fish.scale = Vector3.ONE*maxf(.001,lift*(.56+.33*cos(i*2.4)))
		fish.set_instance_shader_parameter("phase",time*5.+i)
