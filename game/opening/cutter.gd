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
var trace: Array[MeshInstance3D] = []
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
	piece.material_override = paints[key]
	return piece

func rail(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color, glow := 0.) -> void:
	var line := part(parent,box,(a+b)*.5,Vector3(width,width,a.distance_to(b)),color,glow)
	line.look_at(b,Vector3.RIGHT if absf(a.direction_to(b).y)>.98 else Vector3.UP)

func _ready() -> void:
	add_child(hull)
	add_child(cabin)
	ring.inner_radius = .47
	ring.outer_radius = .5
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
		part(nacelle,orb,Vector3(0,0,1.71),Vector3(.78,.78,.28),JADE,4.)
		for i in 5:
			part(nacelle,ring,Vector3(0,0,1.66-i*.13),Vector3.ONE*(.89+i*.074),GOLD if i==0 else INK).rotation.x = PI/2
		for i in 7:
			part(nacelle,box,Vector3(.54*s,.1,i*.135-.51),Vector3(.14,.25,.064),INK)
		part(nacelle,box,Vector3(.565*s,0,-.14),Vector3(.04,.05,1.3),FIRE,3.)
		rail(hull,Vector3(0,.12,0),Vector3(s*3.7,-.6,1.04),.28,STEEL)
		rail(hull,Vector3(s*1.75,.05,-.78),Vector3(s*3.7,-.6,1.04),.13,IVORY)
		rail(hull,Vector3(s*1.64,.36,1.),Vector3(s*1.94,1.56,2.),.18,GOLD)
		part(hull,orb,Vector3(s*3.7,-.6,1.04),Vector3.ONE*.13,FIRE,5.)
	# The smaller surveyor stands on a raised station.
	for i in 2:
		var s := 2*i-1
		var actor = pilots[i]
		cabin.add_child(actor)
		actor.setup(i)
		actor.position = Vector3(s*.76,.44*i,0)
		part(cabin,box,Vector3(.76*s,.16*i-.07,0),Vector3(1.12,.55*i+.12,1.0),STEEL)
		var lamp := OmniLight3D.new()
		cabin.add_child(lamp)
		lamps.append(lamp)
		lamp.position = Vector3(s*1.33,1.22,-.76)
		lamp.light_color = FIRE if i == 0 else JADE
		lamp.omni_range = 2.9
		part(cabin,box,Vector3(s*1.92,1.43,1.02),Vector3(.68,3.2,3.2),INK)
		for n in 8:
			var z := 2.3-.34*n
			part(cabin,box,Vector3(s*1.55,1.3,z),Vector3(.1,2.6,.07),STEEL)
			part(cabin,box,Vector3(s*1.49,2.09,z),Vector3(.04,.55,.04),FIRE,2.)
		rail(cabin,Vector3(s*1.83,.58,-1.57),Vector3(s*1.31,2.66,-.84),.115,STEEL)
		rail(cabin,Vector3(s*1.7,.61,-1.59),Vector3(s*1.18,2.65,-.86),.022,JADE,1.4)
		rail(cabin,Vector3(s*.55,.49,-2.45),Vector3(s*.74,2.7,-1.5),.062,INK)
	part(cabin,box,Vector3(0,-.14,0),Vector3(4,.23,5),INK)
	part(cabin,box,Vector3(0,2.69,.43),Vector3(4,.14,4.3),STEEL)
	part(cabin,box,Vector3(0,1.28,2.55),Vector3(4,3,.2),INK,.25)
	for n in 3:
		part(cabin,ring,Vector3(0,1.36,2.38),Vector3.ONE*(1.86+n*.29),[GOLD,JADE,STEEL][n],1.6 if n==1 else 0.).rotation.x = PI/2
	for s in [-1.,1.]:
		for i in 9:
			part(cabin,box,Vector3(s*(.19+i*.18),2.55,.51),Vector3(.076,.09,3.15),FIRE if i==5 else INK,1.8 if i==5 else 0.)
	# Navigational receiver facing the crew.
	part(cabin,box,Vector3(0,.56,-1.19),Vector3(3.6,.95,.64),INK)
	part(cabin,box,Vector3(0,1.07,-1.26),Vector3(3.62,.08,.48),GOLD)
	part(cabin,box,Vector3(0,1.14,-1.29),Vector3(1.22,.47,.08),INK)
	for i in 61:
		trace.append(part(cabin,box,Vector3((i-30)*.018,1.15,-1.24),Vector3(.011,.04,.012),JADE,1.25))
	for i in 42:
		part(cabin,box,Vector3((i-20.5)*.077,1.056,-.935),Vector3(.052,.037,.085),FIRE if i%4==0 else JADE,1.6 if i%3==0 else .21)

func animate(t: float, delta: float, speaker: String) -> void:
	for i in 2:
		var actor = pilots[i]
		var talking: bool = speaker == ["H","R"][i]
		var turn := sin(t*.68+i*.24)*.5+.5
		var yaw := (2*i-1)*(.11+.36*turn)*(1.-smoothstep(113.,119.,t))
		if talking and t < 120. and fmod(t,4.) < delta:
			actor.acknowledge(Vector3(0,1.15,-1.24))
		var nod := sin(t*8.)*.065 if talking else 0.
		actor.rotation.y = yaw
		actor.pose(delta,Vector3.ZERO,Vector2(yaw,nod-.12),pilots[1-i].global_position+Vector3.UP*1.45,null,Vector3.INF)
		lamps[i].light_energy = .32+(.12 if talking else .0)
	for i in trace.size():
		var a := .058+.218*(1.-smoothstep(1.8,3.3,absf(t-49.)))
		trace[i].scale.y = .014+a*absf(sin(i*.37-t*3.)*sin(i*.144+t*2.1))
