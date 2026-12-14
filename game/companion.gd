extends Node3D

var down := false
var kneel := 0.0

const IVORY := Color("f4dfb9")
const TRIM := Color("b8a786")
const PETROL := Color("18505b")
const DARK := Color("0c2834")
const GLASS := Color("071d2b")
const BRASS := Color("b96832")
const AMBER := Color("ff9c32")
const LIGHT := Color("ffcc66", 0.0)
const AQUA := Color("42ffea", 0.0)
const SIDE := Vector3(0, 0, PI / 2)
const FRONT := Vector3(PI / 2, 0, 0)

var _robot := false
var _eyes: Array[Node3D] = []
var _antenna: Node3D
var _hello := 0.0
var _was_visible := false
var _use := 0.
var _answer := 0.
var _focus := Vector3.INF
var _aim := Vector2.ZERO
var _hold := 0.
var _pitch := 0.
var _attention := 0.
var _sky := Vector2.ZERO
var _idle := 0.
var _direction := Vector3.FORWARD
var _elbows: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _fingers: Array[Node3D] = []
var _body: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _paint := ShaderMaterial.new()
var _ball := SphereMesh.new()
var _drum := CylinderMesh.new()
var _block := ArrayMesh.new()
var _parts: Dictionary[Node3D, SurfaceTool] = {}

func setup(role: int) -> void:
	_robot = role == 1
	scale = Vector3.ONE * preload("res://body.gd").SCALE[role]
	_ball.radial_segments = 20
	_ball.rings = 12
	_drum.radial_segments = 16
	_drum.rings = 1
	_block = _beveled_cube()
	# Vertex alpha selects luminous enamel without extra material passes.
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	void fragment() {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = mix(0.22, 0.53, smoothstep(0.0, 0.24, COLOR.r));
		METALLIC = 0.23;
		RIM = .55;
		RIM_TINT = .36;
		EMISSION = COLOR.rgb * (1.0 - COLOR.a) * 2.4;
	}
	"""
	_paint.shader = shader
	_body = _joint(self, Vector3(0, .9, 0))
	_head = _joint(_body, Vector3(0, .72, 0))
	if _robot:
		_surveyor()
	else:
		_diver()
	for side: float in [-1.0, 1.0]:
		_limbs(side)
	_contacts()
	for joint: Node3D in _parts:
		var instance := MeshInstance3D.new()
		_parts[joint].index()
		instance.mesh = _parts[joint].commit()
		instance.material_override = _paint
		if joint in _fingers or joint in _hands:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joint.add_child(instance)
	_parts.clear()

# Project a soft contact patch onto the surface under each boot. Its short
# depth makes it fade as the sole lifts, including on curved walkways.
func _contacts() -> void:
	var patch := GradientTexture2D.new()
	patch.width = 32
	patch.height = 32
	patch.fill = GradientTexture2D.FILL_RADIAL
	patch.fill_from = Vector2(.5,.5)
	patch.fill_to = Vector2(1.,.5)
	patch.gradient = Gradient.new()
	patch.gradient.colors = PackedColorArray([Color(0,0,0,.85),Color(0,0,0,0)])
	for foot in _feet:
		var contact := Decal.new()
		contact.texture_albedo = patch
		contact.size = Vector3(.52,.32,.72)
		contact.position = Vector3(0,-.1,-.046)
		foot.add_child(contact)

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = pos
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_parts[pivot] = surface
	return pivot

# Project a subdivided cube onto a smaller box with rounded edges.
func _beveled_cube() -> ArrayMesh:
	var cube := BoxMesh.new()
	cube.subdivide_width = 2
	cube.subdivide_depth = 2
	cube.subdivide_height = 2
	var arrays := cube.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var p := vertices[i]
		for axis in 3:
			if absf(p[axis]) < .4:
				p[axis] = signf(p[axis]) * .37
		var inner := p.clampf(-.37, .37)
		normals[i] = (p - inner).normalized()
		vertices[i] = inner + .13 * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _piece(joint: Node3D, shape: Mesh, color: Color, pos: Vector3, size: Vector3, angles := Vector3.ZERO) -> void:
	var arrays := shape.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var surface := _parts[joint]
	var basis := Basis.from_euler(angles)
	var tint := color.srgb_to_linear()
	# Godot's default cylinder has a height of two units.
	if shape == _drum:
		size.y *= .5
	for i in indices:
		surface.set_color(tint)
		surface.set_normal((basis * (normals[i] / size)).normalized())
		surface.add_vertex(pos + basis * (vertices[i] * size))

func _diver() -> void:
	_piece(_body, _ball, PETROL, Vector3(0,.21,0), Vector3(.47,.66,.34))
	_piece(_body, _block, IVORY, Vector3(0,.35,0), Vector3(.44,.245,.34))
	_piece(_body, _drum, DARK, Vector3(0,.055,0), Vector3(.46,.085,.36))
	_piece(_body, _block, BRASS, Vector3(0,.055,-.18), Vector3(.115,.07,.03))
	_piece(_body, _block, PETROL, Vector3(0,.343,-.18), Vector3(.17,.114,.045))
	_piece(_body, _block, LIGHT, Vector3(0,.355,-.205), Vector3(.105,.022,.01))
	_piece(_body, _block, DARK, Vector3(0,.26,.215), Vector3(.36,.49,.19))
	for s: float in [-1.0, 1.0]:
		var x := .118 * s
		_piece(_body, _block, BRASS, Vector3(x,.32,-.166), Vector3(.046,.335,.032), Vector3(0,0,-s*.14))
		_piece(_body, _ball, IVORY, Vector3(x,.274,.274), Vector3(.154,.49,.155))
		_piece(_body, _drum, IVORY, Vector3(x,.27,.274), Vector3(.155,.32,.155))
		for y: float in [.16,.38]:
			_piece(_body, _drum, PETROL, Vector3(x,y,.274), Vector3(.163,.048,.163))
		_piece(_body, _drum, AMBER, Vector3(x,.46,.274), Vector3(.115,.07,.115))
		_piece(_body, _block, TRIM, Vector3(.207*s,.055,.012), Vector3(.106,.135,.17))
		_piece(_head, _drum, BRASS, Vector3(.19*s,0,0), Vector3(.165,.054,.165), SIDE)
		_piece(_head, _drum, LIGHT, Vector3(.22*s,0,0), Vector3(.08,.009,.08), SIDE)
	_piece(_body, _drum, BRASS, Vector3(0,.49,0), Vector3(.405,.082,.39))
	_piece(_body, _drum, AMBER, Vector3(0,.53,0), Vector3(.43,.052,.415))
	_piece(_head, _ball, IVORY, Vector3.ZERO, Vector3(.412,.425,.422))
	_visor()
	# A recessed amber brow traces the top of the faceplate, even in shade.
	for i in range(-4,5):
		var a := i*.18
		_piece(_head, _block, LIGHT, Vector3(.202*sin(a),.085,-.233*cos(a)), Vector3(.039,.013,.014),Vector3(0,-a,0))
	_piece(_head, _block, PETROL, Vector3(0,.012,.203), Vector3(.145,.069,.025))
	_piece(_head, _block, LIGHT, Vector3(0,.01,.218), Vector3(.089,.019,.01))

# Fit a continuous lens and gasket to the helmet rather than intersecting shells.
func _visor() -> void:
	var lens := MeshInstance3D.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("23536a")
	glass.metallic = 0.68
	glass.roughness = 0.15
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.85
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 20:
		for col in 36:
			var frame := row in [0,19] or col in [0,35]
			var builder := _parts[_head] if frame else surface
			for corner: int in [0,1,2,2,1,3]:
				var a := ((col + (corner & 1))/18.0 - 1.0) * 1.05
				var b := ((row + (corner >> 1))/10.0 - 1.0) * 0.60
				var normal := Vector3(sin(a)*cos(b),sin(b),-cos(a)*cos(b))
				if frame:
					builder.set_color(BRASS.srgb_to_linear())
				builder.set_normal(normal)
				builder.add_vertex(normal*Vector3(.219,.228,.248))
	lens.mesh = surface.commit()
	lens.material_override = glass
	_head.add_child(lens)

func _surveyor() -> void:
	_piece(_body, _block, PETROL, Vector3.ZERO, Vector3(.34,.145,.235))
	_piece(_body, _drum, DARK, Vector3(0,.15,0), Vector3(.165,.29,.165))
	for y: float in [.095,.165,.235]:
		_piece(_body, _drum, AQUA, Vector3(0,y,0), Vector3(.174,.014,.174))
	_piece(_body, _block, PETROL, Vector3(0,.354,0), Vector3(.42,.29,.29))
	_piece(_body, _block, IVORY, Vector3(0,.405,0), Vector3(.495,.176,.324))
	for s: float in [-1.0, 1.0]:
		for layer in 3:
			var diameter: float = [.195,.151,.098][layer]
			var color: Color = [BRASS,DARK,AQUA][layer]
			_piece(_body, _drum, color, Vector3(0,.352,s*(.168+.019*layer)), Vector3(diameter,.025,diameter), FRONT)
	_piece(_body, _drum, DARK, Vector3(0,.55,0), Vector3(.122,.21,.122))
	_piece(_body, _drum, AQUA, Vector3(0,.54,0), Vector3(.13,.026,.13))
	_piece(_head, _block, IVORY, Vector3.ZERO, Vector3(.465,.27,.294))
	_piece(_head, _block, GLASS, Vector3(0,0,-.129), Vector3(.436,.225,.103))
	_piece(_head, _block, PETROL, Vector3(0,0,.146), Vector3(.306,.142,.035))
	for s: float in [-1.0, 1.0]:
		_piece(_head, _drum, PETROL, Vector3(.232*s,0,0), Vector3(.162,.058,.162), SIDE)
		_piece(_head, _drum, AQUA, Vector3(.263*s,0,0), Vector3(.093,.012,.093), SIDE)
		var eye := _joint(_head,Vector3(.095*s,0,-.182))
		_eyes.append(eye)
		_piece(eye, _block, AQUA, Vector3.ZERO, Vector3(.045,.103,.018))
		_piece(_head, _block, AQUA, Vector3(.055*s,0,.166), Vector3(.072,.021,.01))
	_antenna = _joint(_head, Vector3(.15,.112,.06))
	_piece(_antenna, _drum, DARK, Vector3(0,.095,0), Vector3(.018,.19,.018))
	_piece(_antenna, _ball, AQUA, Vector3(0,.19,0), Vector3.ONE*.051)

func _limbs(s: float) -> void:
	var arm := _joint(_body, Vector3(.294*s,.404,0))
	var elbow := _joint(arm, Vector3(0,-.313,0))
	var wrist := _joint(elbow, Vector3(0,-.245,0))
	var fingers := _joint(wrist, Vector3(0,-.081,0))
	_elbows.append(elbow)
	_hands.append(wrist)
	_fingers.append(fingers)
	var hip := _joint(self, Vector3(.115*s,.9,0))
	var knee := _joint(hip, Vector3(0,-.4,0))
	var foot := _joint(knee, Vector3(0,-.4,0))
	_arms.append(arm)
	_hips.append(hip)
	_knees.append(knee)
	_feet.append(foot)
	if _robot:
		for link: Node3D in [hip,knee,arm]:
			_piece(link, _drum, DARK, Vector3.ZERO, Vector3(.145,.14,.145), SIDE)
			_piece(link, _drum, AQUA, Vector3(.073*s,0,0), Vector3(.069,.012,.069), SIDE)
			_piece(link, _drum, TRIM, Vector3(0,-.17,0), Vector3(.073,.29 if link == arm else .4,.073))
			_piece(link, _block, PETROL, Vector3(0,-.181,0), Vector3(.115,.177,.121))
			_piece(link, _block, IVORY, Vector3(0,-.18,-.057), Vector3(.103,.15,.043))
		_piece(elbow, _drum, DARK, Vector3.ZERO, Vector3(.135,.134,.135), SIDE)
		_piece(elbow, _drum, AQUA, Vector3(.069*s,0,0), Vector3(.062,.022,.062), SIDE)
		_piece(elbow, _block, IVORY, Vector3(0,-.14,0), Vector3(.132,.206,.148))
		_piece(elbow, _drum, PETROL, Vector3(0,-.224,0), Vector3(.147,.046,.158))
		_piece(wrist, _block, DARK, Vector3(0,-.033,0), Vector3(.117,.116,.144))
		_piece(wrist, _block, AQUA, Vector3(.06*s,-.05,0), Vector3(.015,.025,.089))
		_piece(wrist, _block, TRIM, Vector3(-.052*s,-.106,0), Vector3(.04,.098,.064),Vector3(0,0,-s*.14))
		for z: float in [-.045,.045]:
			_piece(fingers, _block, IVORY, Vector3(.039*s,-.044,z), Vector3(.045,.117,.048))
			_piece(fingers, _block, DARK, Vector3(.02*s,-.103,z), Vector3(.067,.043,.048))
	else:
		_piece(arm, _ball, PETROL, Vector3(0,-.151,0), Vector3(.164,.463,.177))
		_piece(arm, _ball, IVORY, Vector3(0,-.032,0), Vector3(.19,.221,.209))
		_piece(arm, _drum, AMBER, Vector3(0,-.113,0), Vector3(.173,.051,.185))
		_piece(elbow, _ball, DARK, Vector3.ZERO, Vector3.ONE*.168)
		_piece(elbow, _block, IVORY, Vector3(0,-.125,0), Vector3(.157,.198,.169))
		_piece(elbow, _drum, BRASS, Vector3(0,-.214,0), Vector3(.17,.065,.174))
		_piece(elbow, _drum, LIGHT, Vector3(0,-.236,0), Vector3(.174,.012,.178))
		_piece(wrist, _ball, DARK, Vector3(0,-.032,0), Vector3(.125,.165,.166))
		_piece(wrist, _block, PETROL, Vector3(.048*s,-.046,0), Vector3(.04,.098,.124))
		_piece(wrist, _ball, TRIM, Vector3(-.054*s,-.072,-.064), Vector3(.071,.122,.067), Vector3(.38,0,0))
		for j in 4:
			var z := (j-1.5)*.039
			var knuckle := wrist if j == 0 else fingers
			var tip := Vector3(.015*s,-.13 if j == 0 else -.045,z)
			_piece(knuckle, _block, TRIM, tip, Vector3(.056,.119-j*.008,.037))
		_piece(hip, _ball, PETROL, Vector3(0,-.187,0), Vector3(.208,.565,.246))
		_piece(hip, _block, TRIM, Vector3(.084*s,-.208,.014), Vector3(.068,.158,.164))
		_piece(knee, _ball, DARK, Vector3(0,-.119,0), Vector3(.18,.443,.204))
		_piece(knee, _block, IVORY, Vector3(0,-.027,-.081), Vector3(.158,.157,.094))
		_piece(knee, _drum, AMBER, Vector3(0,-.176,0), Vector3(.184,.046,.207))
		_piece(knee, _block, PETROL, Vector3(0,-.292,0), Vector3(.17,.19,.192))
	_piece(foot, _block, DARK, Vector3(0,-.066,-.046), Vector3(.19,.068,.32))
	_piece(foot, _block, PETROL, Vector3(0,-.008,-.043), Vector3(.18,.121,.291))
	_piece(foot, _block, IVORY, Vector3(0,-.013,-.144), Vector3(.182,.095,.122))

# A successful interaction makes the actor reach and their companion glance over.
func acknowledge(target := Vector3.INF) -> void:
	_use = 1.05
	_focus = target

func listen() -> void:
	_answer = 1.6

func arrive() -> void:
	_was_visible = false
	_stride = 0.
	_hold = 0.
	_use = 0.
	_answer = 0.
	_idle = 0.
	_attention = 0.
	_focus = Vector3.INF
	_aim = Vector2.ZERO
	_sky = Vector2.ZERO

func pose(delta: float, motion: Vector3, look: Vector2, viewer: Vector3, ground: RefCounted, grip: Vector3, response := Vector3.ZERO) -> void:
	if not visible:
		arrive()
		return
	var joining := not _was_visible
	if joining:
		rotation.y = look.x
		kneel = float(down)
		_hello = 0. if down or grip.is_finite() else 2.2
		_pitch = look.y
		_was_visible = true
		_hold = float(grip.is_finite())
	var turn := angle_difference(rotation.y,look.x)
	_time += delta
	_hello = maxf(0,_hello-delta)
	_use = maxf(0,_use-delta)
	_answer = maxf(0,_answer-delta)
	_hold = move_toward(_hold,float(grip.is_finite()),delta*4.)
	kneel = move_toward(kneel,float(down),delta*2.)
	var local := basis.inverse()*Vector3(motion.x,0,motion.z)
	var distance := local.length()
	var speed := distance/maxf(delta,.001)
	_stride = move_toward(_stride,sqrt(clampf((speed-.04)/1.45,0.,1.)),delta*7.)
	if distance > .0001:
		_direction = _direction.lerp(local/distance,1.-exp(-24.*delta))
	_phase = fposmod(_phase+distance/(1.64*maxf(.25,_stride)),1.)
	_pitch = lerpf(_pitch,look.y,1.-exp(-20.*delta))
	if speed > .1 or absf(turn) > .06 or absf(_pitch-look.y) > .03 or _use > 0. or down:
		_idle = 0.
	else:
		_idle += delta
	_plant(ground)
	# A forward boot takes the opposite arm with it, also in reverse.
	var step := -sin(TAU*(_phase-.18))*_stride*_direction.z
	var rest := (1.-_stride)*(1.-kneel)
	var use := smoothstep(0,.38,_use)*smoothstep(0,.28,1.05-_use)*(1.-kneel)
	var work := maxf(use,_hold)*(1.-kneel)
	var wave := smoothstep(0,.48,_hello)*smoothstep(0,.5,2.2-_hello)*rest*(1.-work)
	var free := rest*(1.-work)*(1.-wave)
	var breath := sin(_time*2.3)*rest
	var wonder := response.length()*free*smoothstep(.3,1.,_idle)
	if wonder > 0.:
		var shoal := response.rotated(Vector3.UP,-rotation.y)
		var upward := _angles(shoal).clamp(Vector2(-.65,.28),Vector2(.65,.66))
		_sky = _sky.lerp(upward,1.-exp(-6.*delta))
	_body.position.y = _hips[0].position.y+.009*breath+.035*wonder
	var aim := Vector2(0,_pitch)
	var target := grip if grip.is_finite() else _focus
	if work > 0 and target.is_finite():
		var to := to_local(target)-Vector3.UP*1.33
		# Don't flip the reach from arm to arm as a grip passes behind us.
		to.z = minf(to.z,-.14)
		aim = _angles(to)
		aim.x = clampf(aim.x,-1.18,1.18)
	_aim = _aim.lerp(aim,1. if joining else 1.-exp(-16.*delta))
	_body.rotation.x = -.67*kneel-.09*_stride-.16*use
	_body.rotation.y = .105*step+.32*_aim.x*work
	_body.rotation.z = .035*step+.055*wave+.04*wonder
	_look(delta,viewer,turn,free,wave,wonder,work)
	for i in 2:
		_gesture(i,step,breath,wave,work,wonder)

func _angles(v: Vector3) -> Vector2:
	return Vector2(atan2(-v.x,-v.z),atan2(v.y,Vector2(v.x,v.z).length()))

func _look(delta: float, viewer: Vector3, turn: float, free: float, wave: float, wonder: float, work: float) -> void:
	var to := to_local(viewer)-Vector3.UP*1.62
	var other := _angles(to)
	# Keep deliberate looks readable. Glance over briefly when nearby and
	# resting, on greeting or when the viewer has just used something.
	var glance := fmod(_idle,9.7)
	var interest := smoothstep(2.7,3.3,glance)*(1.-smoothstep(4.6,5.2,glance))
	interest = maxf(wave,free*maxf(interest,smoothstep(0,.52,_answer)))
	interest *= (1.-smoothstep(4.,9.,to.length()*scale.y))*(1.-smoothstep(1.38,2.05,absf(other.x)))
	_attention = lerpf(_attention,interest,1.-exp(-7.*delta))
	var gaze := Vector2(clampf(turn,-.52,.52),_pitch).lerp(other,_attention)
	gaze = gaze.lerp(_sky,wonder*.8).lerp(_aim,work)
	gaze = gaze.clamp(Vector2(-1.,-.86),Vector2(1.,.86))
	var nod := .23*sin(PI*clampf(_use/.62,0.,1.))+.15*sin(PI*clampf(_answer/.66,0.,1.))
	_head.rotation.x = lerpf(gaze.y-_body.rotation.x-nod,-.5,kneel)
	_head.rotation.y = (gaze.x-_body.rotation.y)*(1.-kneel)
	_head.rotation.z = .16*wave-.19*_attention+.13*wonder+.03*sin(_time*1.36)*free
	if _robot:
		var cycle := fmod(_time,8.7)
		var blink := minf(absf(cycle-2.4),minf(absf(cycle-6.2),absf(cycle-6.5)))
		for i in 2:
			var eye := _eyes[i]
			eye.scale.y = lerpf(.1,1.,smoothstep(0,.096,blink))*(1.-.88*kneel)*(1.+.26*wonder)
			eye.position.x = .095*(2*i-1)-.043*gaze.x
			eye.position.y = .032*gaze.y
		_antenna.rotation.z = -.23+.075*sin(TAU*_phase)*_stride+.19*wave*sin(_time*10.)+.23*wonder
		_antenna.rotation.x = .1*sin(_time*2.3)-.35*kneel+.42*nod

func _gesture(i: int, step: float, breath: float, wave: float, work: float, wonder: float) -> void:
	var s := float(i*2-1)
	var hello := wave if i == 1 else 0.
	var right := 1.-smoothstep(.14,.47,_aim.x)
	var pointing := right if i == 1 else 1.-right
	var support := 1.-smoothstep(.35,.85,absf(_aim.x))
	var reach := work*lerpf(pointing,maxf(pointing,support),_hold)
	var flutter := sin(10.*_hello)
	var swing := -s*step*.54-.22*_stride+.04*breath
	var bend := .28+.55*_stride+.065*breath+.62*kneel
	var point := 1.41+clampf(_aim.y,-.74,.65)
	_arms[i].rotation = Vector3(lerpf(swing,point,reach)+.36*hello,
		clampf(.77*_aim.x+s*.26,-1.1,1.1)*reach,
		s*(.11+.027*breath+.19*wonder+1.32*hello))
	_elbows[i].rotation = Vector3(lerpf(bend,.44,reach)+.25*wonder,0,(1.24+.22*flutter)*hello)
	_hands[i].rotation = Vector3(.17*wonder,-s*(1.28*hello+.52*reach),.36*flutter*hello)
	var curl := .29+.16*breath+.32*_stride+.6*reach
	_fingers[i].rotation.z = -s*minf(.99,curl)*(1.-hello)*(.62 if _robot else 1.)

# Work in model space so the two skeletons share link lengths. The planted
# sole travels backwards exactly one metre per metre walked. Only the return
# stroke lifts the toe. Measure the floor relative to the smoothed root so a
# rising deck doesn't feed its unsmoothed network height into the legs.
func _plant(ground: RefCounted) -> void:
	var center := Vector2(position.x,position.z)
	var level: float = ground.height(center) if ground else 0.
	var pelvis := .885-.44*kneel
	var ankles: Array[Transform3D] = []
	for i in 2:
		var t := fposmod(_phase+i*.5,1.)
		var swing := clampf((t-.36)/.64,0.,1.)
		var travel := .18-minf(t,.36)+.36*smoothstep(0.,1.,swing)
		var lift := .16*sin(PI*swing)*_stride
		var foot := Vector3(_hips[i].position.x,0,0)+_direction*travel*1.64*_stride
		# Shorter lateral steps keep one boot from passing through the other.
		var s := 2*i-1
		foot.x = s*maxf(.11,s*foot.x)
		var sole := _sole(ground,center,level,foot)
		sole.origin.y += lift
		ankles.append(sole)
		var dx := sole.origin.x-_hips[i].position.x
		pelvis = minf(pelvis,sole.origin.y+sqrt(.626-dx*dx-sole.origin.z*sole.origin.z))
	for i in 2:
		var hip := _hips[i]
		hip.position.y = pelvis
		var offset := ankles[i].origin-hip.position
		var bend := acos(clampf(offset.length()/.8,0.,1.))
		hip.basis = Basis(Quaternion(Vector3.DOWN,offset.normalized()))*Basis(Vector3.RIGHT,bend)
		_knees[i].rotation.x = -2.*bend
		_feet[i].basis = (hip.basis*_knees[i].basis).inverse()*ankles[i].basis

func _sole(ground: RefCounted, center: Vector2, level: float, foot: Vector3) -> Transform3D:
	var sole := Transform3D(Basis.IDENTITY,foot)
	if ground:
		var p := center+Vector2(foot.x,foot.z).rotated(-rotation.y)*scale.y
		var dx := Vector2(.09,0).rotated(-rotation.y)*scale.y
		var dz := Vector2(0,.14).rotated(-rotation.y)*scale.y
		var h: float = (ground.height(p)-level)/scale.y
		var rise: float = (ground.height(p+dz)-ground.height(p-dz))/(.28*scale.y)
		var bank: float = (ground.height(p+dx)-ground.height(p-dx))/(.18*scale.y)
		# Beyond a platform edge the other surface may be a storey below.
		if absf(h) < .38 and absf(rise) <= 1.1 and absf(bank) <= 1.1:
			sole.origin.y = h
			sole.basis = Basis(Quaternion(Vector3.UP,Vector3(-bank,1,-rise).normalized()))
	sole.origin += sole.basis.y*.1
	return sole
